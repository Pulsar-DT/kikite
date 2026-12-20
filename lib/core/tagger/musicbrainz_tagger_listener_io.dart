import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'musicbrainz_seeding.dart';
import 'musicbrainz_tagger_listener.dart';

bool get isMusicBrainzTaggerListenerSupported => true;

MusicBrainzTaggerListener createPlatformMusicBrainzTaggerListener() =>
    _IoMusicBrainzTaggerListener();

class _PendingSeedForm {
  const _PendingSeedForm({required this.html, required this.expiresAt});

  final String html;
  final DateTime expiresAt;
}

class _IoMusicBrainzTaggerListener implements MusicBrainzTaggerListener {
  final StreamController<MusicBrainzTaggerEvent> _eventsController =
      StreamController<MusicBrainzTaggerEvent>.broadcast();
  final Map<String, _PendingSeedForm> _pendingSeeds =
      <String, _PendingSeedForm>{};
  final Random _rng = Random.secure();

  HttpServer? _server;
  bool _disposed = false;

  @override
  bool get isRunning => _server != null;

  @override
  int? get boundPort => _server?.port;

  @override
  Stream<MusicBrainzTaggerEvent> get events => _eventsController.stream;

  @override
  Future<int> start({int port = MusicBrainzTaggerListener.defaultPort}) async {
    if (_disposed) {
      throw StateError('MusicBrainzTaggerListener has been disposed');
    }
    if (port != 0 && (port < 1024 || port > 65535)) {
      throw ArgumentError.value(
        port,
        'port',
        'Port must be between 1024 and 65535',
      );
    }
    if (_server != null) {
      if (_server!.port == port) return _server!.port;
      await stop();
    }

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server = server;
    unawaited(_serve(server));
    return server.port;
  }

  Future<void> _serve(HttpServer server) async {
    try {
      await for (final request in server) {
        _handleRequest(request);
      }
    } catch (_) {
      // Server closed or socket error during shutdown.
    }
  }

  void _applyCorsHeaders(HttpResponse response) {
    response.headers.set('Access-Control-Allow-Origin', '*');
    response.headers.set('Access-Control-Allow-Methods', 'GET, OPTIONS');
    response.headers.set('Access-Control-Allow-Headers', 'Content-Type');
    response.headers.set('Cache-Control', 'no-store');
  }

  void _handleRequest(HttpRequest request) {
    final response = request.response;
    _applyCorsHeaders(response);

    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.noContent;
      unawaited(response.close());
      return;
    }

    if (request.method != 'GET') {
      response.statusCode = HttpStatus.methodNotAllowed;
      response.headers.contentType = ContentType.text;
      response.write('Method not allowed');
      unawaited(response.close());
      return;
    }

    final path = request.uri.path;
    if (path == '/' || path.isEmpty) {
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.text;
      response.write('Kikite MusicBrainz Tagger Listener');
      unawaited(response.close());
      return;
    }

    if (path == '/seed') {
      _pruneExpiredSeeds();
      final token = (request.uri.queryParameters['token'] ?? '').trim();
      final pending = _pendingSeeds.remove(token);
      if (pending == null || DateTime.now().isAfter(pending.expiresAt)) {
        response.statusCode = HttpStatus.notFound;
        response.headers.contentType = ContentType.text;
        response.write('Release seed expired or not found');
        unawaited(response.close());
        return;
      }
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.html;
      response.write(pending.html);
      unawaited(response.close());
      return;
    }

    final parsed = parseMusicBrainzTaggerCallbackUri(request.uri);
    if (parsed != null) {
      if (!_disposed && !_eventsController.isClosed) {
        _eventsController.add(
          MusicBrainzTaggerEvent(
            kind: parsed.kind,
            id: parsed.id,
            receivedAt: DateTime.now(),
          ),
        );
      }
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.text;
      response.write('Nothing to see here.');
      unawaited(response.close());
      return;
    }

    if (path == '/openalbum' ||
        path == '/openrelease' ||
        path == '/opennat' ||
        path == '/openrecording') {
      response.statusCode = HttpStatus.badRequest;
      response.headers.contentType = ContentType.text;
      response.write('Invalid MusicBrainz ID');
      unawaited(response.close());
      return;
    }

    response.statusCode = HttpStatus.notFound;
    response.headers.contentType = ContentType.text;
    response.write('Not found');
    unawaited(response.close());
  }

  void _pruneExpiredSeeds() {
    final now = DateTime.now();
    _pendingSeeds.removeWhere((_, entry) => now.isAfter(entry.expiresAt));
  }

  @override
  Uri? registerOneShotSeedPost(Map<String, String> fields) {
    final port = _server?.port;
    if (port == null || _disposed) return null;
    _pruneExpiredSeeds();
    final tokenBytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    final token = tokenBytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    _pendingSeeds[token] = _PendingSeedForm(
      html: buildMusicBrainzReleaseSeedHtml(fields),
      expiresAt: DateTime.now().add(const Duration(minutes: 2)),
    );
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: port,
      path: '/seed',
      queryParameters: {'token': token},
    );
  }

  @override
  Future<void> stop() async {
    final server = _server;
    _server = null;
    _pendingSeeds.clear();
    if (server != null) {
      await server.close(force: true);
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await stop();
    if (!_eventsController.isClosed) {
      await _eventsController.close();
    }
  }
}
