import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show Locale;

import '../../l10n/l10n.dart';
import 'musicbrainz_seeding.dart';
import 'musicbrainz_tagger_listener.dart';

bool get isMusicBrainzTaggerListenerSupported => true;

AppLocalizations _defaultMbOAuthL10n() =>
    lookupAppLocalizations(const Locale('en'));

MusicBrainzTaggerListener createPlatformMusicBrainzTaggerListener({
  AppLocalizations? l10n,
  AppLocalizations Function()? l10nProvider,
}) => _IoMusicBrainzTaggerListener(l10n: l10n, l10nProvider: l10nProvider);

String _buildOAuthResultHtml({
  required bool ok,
  String? errorMessage,
  AppLocalizations? l10n,
}) {
  final loc = l10n ?? _defaultMbOAuthL10n();
  final heading = ok
      ? loc.coreBMbOAuthReceivedTitle
      : loc.coreBMbOAuthFailedTitle;
  final detail = ok
      ? loc.coreBMbOAuthReceivedDetail
      : (errorMessage != null && errorMessage.isNotEmpty
            ? errorMessage
            : loc.coreBMbOAuthFailedDetail);
  final escapedHeading = heading
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  final escapedDetail = detail
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  final htmlLang = loc.localeName.replaceAll('_', '-');
  return '''<!DOCTYPE html>
<html lang="$htmlLang">
<head>
<meta charset="utf-8">
<title>$escapedHeading — Kikite</title>
<style>
  body { font-family: system-ui, -apple-system, sans-serif; background: #121216; color: #f2f2f7; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; }
  .card { max-width: 420px; padding: 28px 32px; border-radius: 14px; background: #1c1c24; border: 1px solid #2e2e3a; text-align: center; }
  h1 { font-size: 18px; margin: 0 0 10px; color: ${ok ? '#34d399' : '#f87171'}; }
  p { font-size: 14px; line-height: 1.5; margin: 0; color: #b8b8c8; }
</style>
</head>
<body>
  <div class="card">
    <h1>$escapedHeading</h1>
    <p>$escapedDetail</p>
  </div>
</body>
</html>''';
}

class _PendingSeedForm {
  const _PendingSeedForm({required this.html, required this.expiresAt});

  final String html;
  final DateTime expiresAt;
}

class _IoMusicBrainzTaggerListener implements MusicBrainzTaggerListener {
  _IoMusicBrainzTaggerListener({
    AppLocalizations? l10n,
    AppLocalizations Function()? l10nProvider,
  }) : _l10n = l10n, // ignore: prefer_initializing_formals
       // ignore: prefer_initializing_formals
       _l10nProvider = l10nProvider;

  final AppLocalizations? _l10n;
  final AppLocalizations Function()? _l10nProvider;

  AppLocalizations get _resolvedL10n =>
      _l10nProvider?.call() ?? _l10n ?? _defaultMbOAuthL10n();

  final StreamController<MusicBrainzTaggerEvent> _eventsController =
      StreamController<MusicBrainzTaggerEvent>.broadcast();
  final StreamController<MusicBrainzOAuthRedirect> _oauthRedirectsController =
      StreamController<MusicBrainzOAuthRedirect>.broadcast();
  final Map<String, _PendingSeedForm> _pendingSeeds =
      <String, _PendingSeedForm>{};
  final Random _rng = Random.secure();

  HttpServer? _server;
  bool _disposed = false;
  int _generation = 0;

  @override
  bool get isRunning => _server != null;

  @override
  int? get boundPort => _server?.port;

  @override
  Stream<MusicBrainzTaggerEvent> get events => _eventsController.stream;

  @override
  Stream<MusicBrainzOAuthRedirect> get oauthRedirects =>
      _oauthRedirectsController.stream;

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
    if (_server != null && _server!.port == port) {
      return _server!.port;
    }

    final gen = ++_generation;
    if (_server != null) {
      await _closeServer();
      if (_disposed) {
        throw StateError('MusicBrainzTaggerListener has been disposed');
      }
      if (gen != _generation) {
        throw StateError('MusicBrainzTaggerListener stopped during start');
      }
    }

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    if (_disposed || gen != _generation) {
      await server.close(force: true);
      if (_disposed) {
        throw StateError('MusicBrainzTaggerListener has been disposed');
      }
      throw StateError('MusicBrainzTaggerListener stopped during start');
    }
    final previous = _server;
    _server = server;
    if (previous != null) {
      unawaited(previous.close(force: true));
    }
    unawaited(_serve(server));
    return server.port;
  }

  void _closeResponse(HttpResponse response) =>
      unawaited(response.close().catchError((Object _) {}));

  Future<void> _serve(HttpServer server) async {
    try {
      await for (final request in server) {
        try {
          _handleRequest(request);
        } catch (_) {
          try {
            request.response.statusCode = HttpStatus.badRequest;
            await request.response.close();
          } catch (_) {}
        }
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
      _closeResponse(response);
      return;
    }

    if (request.method != 'GET') {
      response.statusCode = HttpStatus.methodNotAllowed;
      response.headers.contentType = ContentType.text;
      response.write('Method not allowed');
      _closeResponse(response);
      return;
    }

    final path = request.uri.path;
    if (path == '/' || path.isEmpty) {
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.text;
      response.write('Kikite MusicBrainz Tagger Listener');
      _closeResponse(response);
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
        _closeResponse(response);
        return;
      }
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.html;
      response.write(pending.html);
      _closeResponse(response);
      return;
    }

    if (path == '/auth' || path == '/auth/') {
      final loc = _resolvedL10n;
      final redirect = parseMusicBrainzOAuthRedirectUri(request.uri);
      if (redirect == null) {
        response.statusCode = HttpStatus.badRequest;
        response.headers.contentType = ContentType.html;
        response.write(
          _buildOAuthResultHtml(
            ok: false,
            errorMessage: loc.coreBMbOAuthMissingStateOrCode,
            l10n: loc,
          ),
        );
        _closeResponse(response);
        return;
      }
      if (!_disposed && !_oauthRedirectsController.isClosed) {
        _oauthRedirectsController.add(redirect);
      }
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType.html;
      response.write(
        _buildOAuthResultHtml(
          ok: redirect.hasCode && !redirect.hasError,
          errorMessage: redirect.errorDescription.isNotEmpty
              ? redirect.errorDescription
              : redirect.error,
          l10n: loc,
        ),
      );
      _closeResponse(response);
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
      _closeResponse(response);
      return;
    }

    if (path == '/openalbum' ||
        path == '/openrelease' ||
        path == '/opennat' ||
        path == '/openrecording') {
      response.statusCode = HttpStatus.badRequest;
      response.headers.contentType = ContentType.text;
      response.write('Invalid MusicBrainz ID');
      _closeResponse(response);
      return;
    }

    response.statusCode = HttpStatus.notFound;
    response.headers.contentType = ContentType.text;
    response.write('Not found');
    _closeResponse(response);
  }

  void _pruneExpiredSeeds() {
    final now = DateTime.now();
    _pendingSeeds.removeWhere((_, entry) => now.isAfter(entry.expiresAt));
  }

  @override
  Uri? registerOneShotSeedPost(
    Map<String, String> fields, {
    String path = '/release/add',
    int? taggerPort,
  }) {
    final port = _server?.port;
    if (port == null || _disposed) return null;
    _pruneExpiredSeeds();
    final tokenBytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    final token = tokenBytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    _pendingSeeds[token] = _PendingSeedForm(
      html: buildMusicBrainzSeedHtml(
        fields,
        path: path,
        taggerPort: taggerPort,
      ),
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

  Future<void> _closeServer() async {
    final server = _server;
    _server = null;
    _pendingSeeds.clear();
    if (server != null) {
      await server.close(force: true);
    }
  }

  @override
  Future<void> stop() async {
    _generation++;
    await _closeServer();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _generation++;
    await _closeServer();
    if (!_eventsController.isClosed) {
      await _eventsController.close();
    }
    if (!_oauthRedirectsController.isClosed) {
      await _oauthRedirectsController.close();
    }
  }
}

Future<bool> launchPlatformMusicBrainzSeedPost({
  required Map<String, String> fields,
  String path = '/release/add',
  int? taggerPort,
  MusicBrainzTaggerListener? activeListener,
  required Future<bool> Function(Uri uri) launchUri,
}) async {
  // 1. Prefer the active MusicBrainz browser integration listener when running.
  if (activeListener != null && activeListener.isRunning) {
    final uri = activeListener.registerOneShotSeedPost(
      fields,
      path: path,
      taggerPort: taggerPort,
    );
    if (uri != null) {
      return launchUri(uri);
    }
  }

  // 2. Otherwise spin up an ephemeral one-shot loopback server (`127.0.0.1:0`)
  // so MusicBrainz ALWAYS receives a proper HTTP POST request (never GET).
  HttpServer? server;
  Timer? ttlTimer;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final rng = Random.secure();
    final token = List<int>.generate(16, (_) => rng.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final html = buildMusicBrainzSeedHtml(
      fields,
      path: path,
      taggerPort: taggerPort,
    );
    var served = false;
    final boundServer = server;

    Future<void> closeServer() async {
      ttlTimer?.cancel();
      ttlTimer = null;
      try {
        await boundServer.close(force: true);
      } catch (_) {}
    }

    ttlTimer = Timer(const Duration(minutes: 2), () {
      unawaited(closeServer());
    });

    unawaited(() async {
      try {
        await for (final request in boundServer) {
          try {
            final response = request.response;
            response.headers.set('Cache-Control', 'no-store');
            if (request.method == 'GET' &&
                request.uri.path == '/seed' &&
                (request.uri.queryParameters['token'] ?? '').trim() == token &&
                !served) {
              served = true;
              try {
                response.statusCode = HttpStatus.ok;
                response.headers.contentType = ContentType.html;
                response.write(html);
                await response.close();
              } catch (_) {} finally {
                // Brief grace delay so the browser finishes reading the response
                // cleanly before the socket closes.
                Timer(const Duration(milliseconds: 500), () {
                  unawaited(closeServer());
                });
              }
            } else {
              response.statusCode = HttpStatus.notFound;
              response.headers.contentType = ContentType.text;
              response.write('Release seed expired or not found');
              try {
                await response.close();
              } catch (_) {}
            }
          } catch (_) {
            try {
              request.response.statusCode = HttpStatus.badRequest;
              await request.response.close();
            } catch (_) {}
          }
        }
      } catch (_) {
        // Server closed cleanly.
      }
    }());

    final uri = Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: boundServer.port,
      path: '/seed',
      queryParameters: {'token': token},
    );
    final opened = await launchUri(uri);
    if (!opened) {
      await closeServer();
    }
    return opened;
  } catch (_) {
    ttlTimer?.cancel();
    try {
      await server?.close(force: true);
    } catch (_) {}
    return false;
  }
}

class _IoEphemeralOAuthCallbackReceiver
    implements MusicBrainzOAuthCallbackReceiver {
  _IoEphemeralOAuthCallbackReceiver(
    this._server, {
    AppLocalizations? l10n,
    AppLocalizations Function()? l10nProvider,
  }) : _l10n = l10n, // ignore: prefer_initializing_formals
       // ignore: prefer_initializing_formals
       _l10nProvider = l10nProvider,
       redirectUri = Uri(
         scheme: 'http',
         host: '127.0.0.1',
         port: _server.port,
         path: '/auth',
       ) {
    unawaited(_serve());
  }

  final HttpServer _server;
  final AppLocalizations? _l10n;
  final AppLocalizations Function()? _l10nProvider;

  AppLocalizations get _resolvedL10n =>
      _l10nProvider?.call() ?? _l10n ?? _defaultMbOAuthL10n();

  @override
  final Uri redirectUri;

  final Completer<MusicBrainzOAuthRedirect> _completer =
      Completer<MusicBrainzOAuthRedirect>();
  bool _closed = false;

  Future<void> _serve() async {
    try {
      await for (final request in _server) {
        try {
          final response = request.response;
          response.headers.set('Cache-Control', 'no-store');
          if (request.method == 'GET' &&
              (request.uri.path == '/auth' || request.uri.path == '/auth/')) {
            final loc = _resolvedL10n;
            final parsed = parseMusicBrainzOAuthRedirectUri(request.uri);
            if (parsed == null) {
              response.statusCode = HttpStatus.badRequest;
              response.headers.contentType = ContentType.html;
              response.write(
                _buildOAuthResultHtml(
                  ok: false,
                  errorMessage: loc.coreBMbOAuthMissingStateOrCode,
                  l10n: loc,
                ),
              );
              try {
                await response.close();
              } catch (_) {}
              continue;
            }
            response.statusCode = HttpStatus.ok;
            response.headers.contentType = ContentType.html;
            response.write(
              _buildOAuthResultHtml(
                ok: parsed.hasCode && !parsed.hasError,
                errorMessage: parsed.errorDescription.isNotEmpty
                    ? parsed.errorDescription
                    : parsed.error,
                l10n: loc,
              ),
            );
            try {
              await response.close();
            } catch (_) {}
            if (!_completer.isCompleted) {
              _completer.complete(parsed);
            }
            Timer(const Duration(milliseconds: 500), () {
              unawaited(close());
            });
          } else {
            response.statusCode = HttpStatus.notFound;
            response.headers.contentType = ContentType.text;
            response.write('Not found');
            try {
              await response.close();
            } catch (_) {}
          }
        } catch (_) {
          try {
            request.response.statusCode = HttpStatus.badRequest;
            await request.response.close();
          } catch (_) {}
        }
      }
    } catch (_) {
      // Closed cleanly.
    }
  }

  @override
  Future<MusicBrainzOAuthRedirect> waitForRedirect({
    Duration timeout = const Duration(minutes: 3),
  }) async {
    try {
      return await _completer.future.timeout(timeout);
    } catch (_) {
      unawaited(close());
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (!_completer.isCompleted) {
      _completer.future.ignore();
      _completer.completeError(
        StateError(_resolvedL10n.coreBMbOAuthErrCancelled),
      );
    }
    try {
      await _server.close(force: true);
    } catch (_) {}
  }
}

/// Fixed loopback port range tried in order for OAuth2 `/auth` callbacks when
/// the browser integration listener is not already running. MetaBrainz's OAuth2
/// server requires exact string matches on registered `redirect_uris` (it does
/// not wildcard loopback ports), so mirroring Picard's fixed port list ensures
/// the bound URI always matches the registered app callbacks.
const List<int> _oauthLoopbackPorts = <int>[8000, 8001, 8002, 8003, 8004];

Future<MusicBrainzOAuthCallbackReceiver?>
startPlatformEphemeralMusicBrainzOAuthReceiver({
  AppLocalizations? l10n,
  AppLocalizations Function()? l10nProvider,
}) async {
  for (final port in _oauthLoopbackPorts) {
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
      return _IoEphemeralOAuthCallbackReceiver(
        server,
        l10n: l10n,
        l10nProvider: l10nProvider,
      );
    } on SocketException {
      // Port is already in use (e.g. Picard on 8000) — try next registered port.
    } catch (_) {
      break;
    }
  }
  try {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return _IoEphemeralOAuthCallbackReceiver(
      server,
      l10n: l10n,
      l10nProvider: l10nProvider,
    );
  } catch (_) {
    return null;
  }
}
