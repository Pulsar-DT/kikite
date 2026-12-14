import 'dart:async';

import 'package:flutter/foundation.dart';

import '../persistence/app_database.dart';

enum AppLogLevel {
  info('info', 'INFO'),
  warn('warn', 'WARN'),
  error('error', 'ERROR');

  const AppLogLevel(this.id, this.label);
  final String id;
  final String label;
}

/// Client-side diagnostics logger backed by Drift's bounded `app_logs` table.
class AppLogger {
  AppLogger(this._db, [this._onChanged]);

  static const Duration flushDelay = Duration(milliseconds: 500);
  static const int flushBatchSize = 20;

  final AppDatabase _db;
  final void Function(List<AppLog>)? _onChanged;
  final Set<void Function(List<AppLog>)> _listeners = {};
  final Set<void Function(AppLog)> _entryListeners = {};
  final List<({String level, String message, DateTime createdAt})> _pending = [];
  Timer? _flushTimer;
  Future<void>? _activeFlush;
  bool _disposed = false;

  void addListener(void Function(List<AppLog>) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(List<AppLog>) listener) {
    _listeners.remove(listener);
  }

  void addEntryListener(void Function(AppLog) listener) {
    _entryListeners.add(listener);
  }

  void removeEntryListener(void Function(AppLog) listener) {
    _entryListeners.remove(listener);
  }

  bool get _hasFullListListeners => _onChanged != null || _listeners.isNotEmpty;

  void _notify(List<AppLog> entries) {
    _onChanged?.call(entries);
    for (final listener in List.of(_listeners)) {
      listener(entries);
    }
  }

  void _notifyEntry(AppLog entry) {
    for (final listener in List.of(_entryListeners)) {
      listener(entry);
    }
  }

  Future<List<AppLog>> refresh() async {
    await flush();
    final entries = await _db.loadAppLogs();
    _notify(entries);
    return entries;
  }

  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_activeFlush != null) {
      await _activeFlush;
      if (_pending.isEmpty) return;
    }
    if (_pending.isEmpty) return;
    final batch = List<({String level, String message, DateTime createdAt})>.of(
      _pending,
    );
    _pending.clear();

    final future = _flushBatch(batch);
    _activeFlush = future;
    try {
      await future;
    } finally {
      if (identical(_activeFlush, future)) {
        _activeFlush = null;
      }
      if (!_disposed && _pending.isNotEmpty) {
        _scheduleFlush();
      }
    }
  }

  Future<void> _flushBatch(
    List<({String level, String message, DateTime createdAt})> batch,
  ) async {
    try {
      final inserted = await _db.insertAppLogsBatch(batch);
      if (_entryListeners.isNotEmpty) {
        for (final entry in inserted) {
          _notifyEntry(entry);
        }
      }
      if (_hasFullListListeners) {
        final entries = await _db.loadAppLogs();
        _notify(entries);
      }
    } catch (_) {
      // Best-effort diagnostics persistence; ignore errors during DB shutdown.
    }
  }

  void _scheduleFlush() {
    if (_disposed || _flushTimer != null) return;
    _flushTimer = Timer(flushDelay, () {
      _flushTimer = null;
      unawaited(flush());
    });
  }

  Future<void> log(AppLogLevel level, String message) async {
    if (_disposed) return;
    _pending.add((
      level: level.id,
      message: redactText(message),
      createdAt: DateTime.now(),
    ));
    if (_pending.length >= flushBatchSize) {
      await flush();
    } else {
      _scheduleFlush();
    }
  }

  void info(String message) => unawaited(log(AppLogLevel.info, message));
  void warn(String message) => unawaited(log(AppLogLevel.warn, message));
  void error(String message) => unawaited(log(AppLogLevel.error, message));

  Future<void> clear() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    _pending.clear();
    await _db.clearAppLogs();
    await refresh();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_pending.isNotEmpty) {
      unawaited(flush());
    }
  }

  static const Set<String> _redactedQueryKeys = {
    'p',
    't',
    's',
    'apikey',
    'password',
    'pass',
    'token',
    'auth',
    'secret',
    'key',
    'session',
    'jwt',
  };

  static final RegExp _uriPattern = RegExp(
    r'''\b(?:https?|kikite(?:dev)?|onzoku(?:dev)?)://[^\s<>"'`)\]]+''',
    caseSensitive: false,
  );

  static final RegExp _fallbackQueryParamPattern = RegExp(
    r'([?&](?:p|t|s|pass|password|apikey|token|auth|secret|key|session|jwt)=)[^&\s]+',
    caseSensitive: false,
  );

  static final RegExp _fallbackUserInfoPattern = RegExp(r'://[^@\s/]+@');

  static final RegExp _fallbackAuthHeaderPattern = RegExp(
    r'(Authorization\s*:\s*(?:Bearer|Basic)\s+)[^\s,;]+',
    caseSensitive: false,
  );

  static const int _maxNestedRedactDepth = 3;

  static String _redactFallback(String text) {
    var result = text.replaceAllMapped(
      _fallbackAuthHeaderPattern,
      (m) => '${m.group(1)}REDACTED',
    );
    result = result.replaceAll(_fallbackUserInfoPattern, '://REDACTED@');
    result = result.replaceAllMapped(
      _fallbackQueryParamPattern,
      (m) => '${m.group(1)}REDACTED',
    );
    return result;
  }

  /// Finds any `http(s)://`, `kikite(dev)://`, or `onzoku(dev)://` URIs inside
  /// [message] and redacts their credentials, fragments, and sensitive query
  /// parameters, with regex fallbacks for malformed URIs, relative paths, and
  /// `Authorization` headers.
  static String redactText(String message) {
    if (message.isEmpty) return message;
    final uriRedacted = message.replaceAllMapped(_uriPattern, (match) {
      var raw = match.group(0)!;
      var trailing = '';
      while (raw.isNotEmpty) {
        final last = raw[raw.length - 1];
        if (last == '.' || last == ',' || last == ';' || last == ':') {
          trailing = '$last$trailing';
          raw = raw.substring(0, raw.length - 1);
        } else {
          break;
        }
      }
      final parsed = Uri.tryParse(raw);
      if (parsed == null) return '${_redactFallback(raw)}$trailing';
      return '${_redactUri(parsed, 0)}$trailing';
    });
    return _redactFallback(uriRedacted);
  }

  /// Returns [uri] as a string with sensitive credential parameters
  /// (`p`, `t`, `s`, `apiKey`, `password`, `pass`, `token`, `auth`, `secret`,
  /// `key`, `session`, `jwt`), nested URIs, fragments, and userInfo redacted.
  static String redactUri(Uri uri) => _redactUri(uri, 0);

  static String _redactUri(Uri uri, int depth) {
    final hasUserInfo = uri.userInfo.isNotEmpty;
    final hasFragment = uri.fragment.isNotEmpty;
    final params = uri.queryParametersAll;
    if (params.isEmpty) {
      if (!hasUserInfo && !hasFragment) return uri.toString();
      return uri
          .replace(
            userInfo: hasUserInfo ? 'REDACTED' : null,
            fragment: hasFragment ? 'REDACTED' : null,
          )
          .toString();
    }
    var changed = hasUserInfo || hasFragment;
    final sanitized = <String, List<String>>{};
    for (final entry in params.entries) {
      if (_redactedQueryKeys.contains(entry.key.toLowerCase())) {
        changed = true;
        sanitized[entry.key] = List<String>.filled(
          entry.value.length,
          'REDACTED',
        );
      } else if (depth < _maxNestedRedactDepth) {
        final nextValues = <String>[];
        for (final val in entry.value) {
          final redactedVal = _redactNestedParamValue(val, depth + 1);
          if (redactedVal != val) {
            changed = true;
          }
          nextValues.add(redactedVal);
        }
        sanitized[entry.key] = nextValues;
      } else {
        final nextValues = <String>[];
        for (final val in entry.value) {
          final redactedVal = _redactFallback(val);
          if (redactedVal != val) {
            changed = true;
          }
          nextValues.add(redactedVal);
        }
        sanitized[entry.key] = nextValues;
      }
    }
    if (!changed) return uri.toString();
    return uri
        .replace(
          userInfo: hasUserInfo ? 'REDACTED' : null,
          queryParameters: sanitized,
          fragment: hasFragment ? 'REDACTED' : null,
        )
        .toString();
  }

  static String _redactNestedParamValue(String value, int nextDepth) {
    if (value.isEmpty) return value;
    final looksLikeUri =
        value.contains('://') ||
        value.startsWith('/') ||
        value.contains('?') ||
        value.contains('#');
    if (!looksLikeUri) {
      return _redactFallback(value);
    }
    final nested = Uri.tryParse(value);
    if (nested == null) {
      return _redactFallback(value);
    }
    final redacted = _redactUri(nested, nextDepth);
    return _redactFallback(redacted);
  }

  static String formatExport(
    List<AppLog> entries, {
    String? serverSummary,
  }) {
    final buf = StringBuffer()
      ..writeln('Kikite Diagnostics Export')
      ..writeln('Platform: ${defaultTargetPlatform.name}')
      ..writeln('Generated: ${DateTime.now().toUtc().toIso8601String()}');
    if (serverSummary != null && serverSummary.isNotEmpty) {
      buf.writeln('Server: $serverSummary');
    }
    buf.writeln('---');
    for (final e in entries) {
      buf.writeln(
        '${e.createdAt.toIso8601String()} [${e.level.toUpperCase()}] ${e.message}',
      );
    }
    return buf.toString();
  }
}
