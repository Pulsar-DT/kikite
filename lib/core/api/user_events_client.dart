import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../logging/app_logger.dart';
import 'server_http_client.dart';
import 'subsonic_auth.dart';
import 'subsonic_models.dart';

/// Standard real-time per-user event types emitted by `GET /rest/onzoku/events`.
enum OnzokuUserEventType {
  starChanged('star.changed'),
  ratingChanged('rating.changed'),
  playlistUpdated('playlist.updated'),
  playlistDeleted('playlist.deleted'),
  preferencesUpdated('preferences.updated'),
  playQueueUpdated('playQueue.updated'),
  scanCompleted('scan.completed'),
  unknown('unknown');

  const OnzokuUserEventType(this.wireName);

  final String wireName;

  static OnzokuUserEventType fromWireName(String raw) {
    final trimmed = raw.trim();
    for (final value in values) {
      if (value != unknown && value.wireName == trimmed) {
        return value;
      }
    }
    return unknown;
  }
}

/// A typed real-time event received from `/rest/onzoku/events`.
class OnzokuUserEvent {
  const OnzokuUserEvent({
    required this.id,
    required this.type,
    required this.rawType,
    this.timestamp,
    this.payload = const {},
  });

  final String id;
  final OnzokuUserEventType type;
  final String rawType;
  final DateTime? timestamp;
  final Map<String, dynamic> payload;

  /// Parses an SSE frame (`id:`, `event:`, `data:`) into a typed
  /// [OnzokuUserEvent], returning `null` for empty or unparseable frames.
  static OnzokuUserEvent? parseSseFrame({
    String? id,
    String? event,
    required String data,
  }) {
    final trimmedData = data.trim();
    if (trimmedData.isEmpty) return null;

    Object? decoded;
    try {
      decoded = jsonDecode(trimmedData);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;

    final resolvedType = (event != null && event.trim().isNotEmpty)
        ? event.trim()
        : (decoded['type']?.toString().trim() ?? '');
    if (resolvedType.isEmpty) return null;

    final resolvedId = (id != null && id.trim().isNotEmpty)
        ? id.trim()
        : (decoded['id']?.toString().trim() ?? '');

    DateTime? timestamp;
    final rawTs = decoded['timestamp'];
    if (rawTs is num) {
      timestamp = DateTime.fromMillisecondsSinceEpoch(
        rawTs.toInt(),
        isUtc: true,
      );
    } else if (rawTs is String) {
      final parsedInt = int.tryParse(rawTs);
      timestamp = parsedInt != null
          ? DateTime.fromMillisecondsSinceEpoch(parsedInt, isUtc: true)
          : DateTime.tryParse(rawTs);
    }

    Map<String, dynamic> payload = const {};
    final rawPayload = decoded['payload'];
    if (rawPayload is Map<String, dynamic>) {
      payload = Map<String, dynamic>.unmodifiable(rawPayload);
    } else if (rawPayload is Map) {
      payload = Map<String, dynamic>.unmodifiable(
        Map<String, dynamic>.from(rawPayload),
      );
    }

    return OnzokuUserEvent(
      id: resolvedId,
      type: OnzokuUserEventType.fromWireName(resolvedType),
      rawType: resolvedType,
      timestamp: timestamp,
      payload: payload,
    );
  }
}

/// Parses a line-delimited SSE stream into typed [OnzokuUserEvent] instances.
Stream<OnzokuUserEvent> parseUserEventsLineStream(Stream<String> lines) async* {
  String? currentId;
  String? currentEvent;
  final dataLines = <String>[];

  OnzokuUserEvent? flush() {
    if (dataLines.isEmpty) {
      currentId = null;
      currentEvent = null;
      return null;
    }
    final parsed = OnzokuUserEvent.parseSseFrame(
      id: currentId,
      event: currentEvent,
      data: dataLines.join('\n'),
    );
    currentId = null;
    currentEvent = null;
    dataLines.clear();
    return parsed;
  }

  await for (final rawLine in lines) {
    final line = rawLine.endsWith('\r')
        ? rawLine.substring(0, rawLine.length - 1)
        : rawLine;
    if (line.isEmpty) {
      final ev = flush();
      if (ev != null) yield ev;
      continue;
    }
    if (line.startsWith(':')) {
      // SSE keepalive or comment frame.
      continue;
    }
    final colonIdx = line.indexOf(':');
    final String field;
    final String value;
    if (colonIdx < 0) {
      field = line;
      value = '';
    } else {
      field = line.substring(0, colonIdx);
      final rest = line.substring(colonIdx + 1);
      value = rest.startsWith(' ') ? rest.substring(1) : rest;
    }
    switch (field) {
      case 'id':
        currentId = value;
      case 'event':
        currentEvent = value;
      case 'data':
        dataLines.add(value);
      default:
        break;
    }
  }

  final trailing = flush();
  if (trailing != null) yield trailing;
}

/// Lightweight SSE client for `/rest/onzoku/events` with `Last-Event-ID`
/// replay on reconnect and exponential backoff.
class UserEventsClient {
  UserEventsClient(
    this.server, {
    http.Client? httpClient,
    this.initialBackoff = const Duration(seconds: 1),
    this.maxBackoff = const Duration(seconds: 30),
    this.backoffMultiplier = 2.0,
    this.maxReconnectAttempts,
    this.logger,
    String? initialLastEventId,
  }) : _http = httpClient != null
           ? wrapInjectedHttpClient(httpClient, server)
           : createServerHttpClient(server),
       _ownsHttpClient = httpClient == null,
       _lastEventId = initialLastEventId;

  final ServerConfig server;
  final http.Client _http;
  final bool _ownsHttpClient;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final double backoffMultiplier;
  final int? maxReconnectAttempts;
  final AppLogger? logger;

  final StreamController<OnzokuUserEvent> _controller =
      StreamController<OnzokuUserEvent>.broadcast();

  String? _lastEventId;
  bool _running = false;
  bool _disposed = false;
  int _reconnectAttempts = 0;
  StreamSubscription<OnzokuUserEvent>? _activeSub;
  Completer<void>? _backoffWaiter;
  Timer? _backoffTimer;

  Stream<OnzokuUserEvent> get events => _controller.stream;
  String? get lastEventId => _lastEventId;
  bool get isRunning => _running;
  int get reconnectAttempts => _reconnectAttempts;

  bool get _useBearerApiKeyAuth =>
      server.authMode == AuthMode.apiKey && server.credential.trim().isNotEmpty;

  /// Builds the `/rest/onzoku/events` URI without leaking `apiKey` into the
  /// query string when Bearer header auth is active.
  Uri buildEventsUri() {
    final base = normalizeServerUrl(server.effectiveBaseUrl);
    final baseUri = Uri.parse(base);
    final params = buildAuthParams(server);
    if (_useBearerApiKeyAuth) {
      params.remove('apiKey');
    }
    return baseUri.replace(
      path: '${baseUri.path}/rest/onzoku/events',
      queryParameters: params,
    );
  }

  /// Builds request headers including `Authorization: Bearer` (for API keys)
  /// and `Last-Event-ID` when reconnecting.
  Map<String, String> buildRequestHeaders() {
    final headers = <String, String>{
      'Accept': 'text/event-stream',
      'Accept-Encoding': 'identity',
      'Cache-Control': 'no-cache',
    };
    if (_useBearerApiKeyAuth) {
      headers['Authorization'] = 'Bearer ${server.credential.trim()}';
    }
    final lastId = _lastEventId?.trim();
    if (lastId != null && lastId.isNotEmpty) {
      headers['Last-Event-ID'] = lastId;
    }
    return headers;
  }

  /// Computes the exponential backoff delay for a 1-indexed reconnect [attempt].
  Duration computeBackoff(int attempt) {
    if (attempt <= 1) return initialBackoff;
    final factor = math.pow(backoffMultiplier, attempt - 1).toDouble();
    final ms = (initialBackoff.inMilliseconds * factor).round();
    final clampedMs = ms.clamp(
      initialBackoff.inMilliseconds,
      maxBackoff.inMilliseconds,
    );
    return Duration(milliseconds: clampedMs);
  }

  /// Starts streaming `/rest/onzoku/events` with automatic reconnect.
  void start() {
    if (_disposed || _running) return;
    _running = true;
    unawaited(_runLoop());
  }

  /// Stops streaming and cancels any pending reconnect timer.
  Future<void> stop() async {
    _running = false;
    _backoffTimer?.cancel();
    _backoffTimer = null;
    final waiter = _backoffWaiter;
    _backoffWaiter = null;
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
    final sub = _activeSub;
    _activeSub = null;
    if (sub != null) {
      await sub.cancel();
    }
  }

  /// Stops streaming, closes the event broadcast stream, and closes the
  /// underlying HTTP client if owned by this instance.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    if (!_controller.isClosed) {
      await _controller.close();
    }
    if (_ownsHttpClient) {
      _http.close();
    }
  }

  Future<void> _runLoop() async {
    while (_running && !_disposed) {
      var authRejected = false;
      try {
        final uri = buildEventsUri();
        final req = http.Request('GET', uri)
          ..headers.addAll(buildRequestHeaders());
        final resp = await _http.send(req);
        if (!_running || _disposed) {
          unawaited(resp.stream.drain<void>().catchError((Object _) {}));
          break;
        }
        if (resp.statusCode == 401 || resp.statusCode == 403) {
          authRejected = true;
          logger?.error(
            '[events] Auth failure HTTP ${resp.statusCode} on ${AppLogger.redactUri(uri)}',
          );
          unawaited(resp.stream.drain<void>().catchError((Object _) {}));
        } else if (resp.statusCode != 200) {
          logger?.warn(
            '[events] Unexpected HTTP ${resp.statusCode} on ${AppLogger.redactUri(uri)}',
          );
          unawaited(resp.stream.drain<void>().catchError((Object _) {}));
        } else {
          _reconnectAttempts = 0;
          final done = Completer<void>();
          final lines = resp.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter());
          final sub = parseUserEventsLineStream(lines).listen(
            (event) {
              if (event.id.isNotEmpty) {
                _lastEventId = event.id;
              }
              if (!_controller.isClosed) {
                _controller.add(event);
              }
            },
            onError: (Object err) {
              logger?.warn('[events] Stream error: $err');
              if (!done.isCompleted) done.complete();
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
          _activeSub = sub;
          try {
            await done.future;
          } finally {
            if (identical(_activeSub, sub)) {
              _activeSub = null;
            }
            await sub.cancel();
          }
        }
      } catch (err) {
        if (!_running || _disposed) break;
        logger?.warn('[events] Connection error: $err');
      }

      if (!_running || _disposed || authRejected) {
        _running = false;
        break;
      }

      _reconnectAttempts++;
      if (maxReconnectAttempts != null &&
          _reconnectAttempts > maxReconnectAttempts!) {
        _running = false;
        break;
      }

      final delay = computeBackoff(_reconnectAttempts);
      final waiter = Completer<void>();
      _backoffWaiter = waiter;
      _backoffTimer = Timer(delay, () {
        if (!waiter.isCompleted) waiter.complete();
      });
      await waiter.future;
      _backoffTimer = null;
      _backoffWaiter = null;
    }
  }
}
