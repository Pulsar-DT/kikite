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

  final AppDatabase _db;
  final void Function(List<AppLog>)? _onChanged;

  Future<List<AppLog>> refresh() async {
    final entries = await _db.loadAppLogs();
    _onChanged?.call(entries);
    return entries;
  }

  Future<void> log(AppLogLevel level, String message) async {
    await _db.insertAppLog(level.id, message);
    await refresh();
  }

  void info(String message) => unawaited(log(AppLogLevel.info, message));
  void warn(String message) => unawaited(log(AppLogLevel.warn, message));
  void error(String message) => unawaited(log(AppLogLevel.error, message));

  Future<void> clear() async {
    await _db.clearAppLogs();
    await refresh();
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
