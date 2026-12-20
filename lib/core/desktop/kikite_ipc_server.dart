import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Loopback HTTP bridge so external integrations (e.g. the Denial compositor
/// plugin) can read playback state and drive Kikite without D-Bus.
///
/// Endpoints:
///   GET  /state            -> JSON snapshot of the current playback state
///   POST /control          -> {"action": "...", "value": ...} control command
///   GET  /lyrics?trackId=  -> structured lyrics via [lyricsResolver]
class KikiteIpcServer {
  /// Fixed loopback port so external consumers (Denial plugin) can discover
  /// the server without an out-of-band handshake.
  static const int port = 47823;

  KikiteIpcServer({
    required this.stateProvider,
    required this.controller,
    this.lyricsResolver,
  });

  final Map<String, dynamic> Function() stateProvider;
  final KikiteIpcController controller;
  final Future<List<Map<String, dynamic>>> Function(String trackId)?
      lyricsResolver;

  HttpServer? _server;
  int? _port;

  int? get port => _port;

  Future<int?> start() async {
    if (_server != null) return _port;
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
      _server = server;
      _port = server.port;
      unawaited(_serve(server));
      return _port;
    } on Object {
      return null;
    }
  }

  Future<void> _serve(HttpServer server) async {
    await for (final request in server) {
      try {
        await _handle(request);
      } on Object {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      }
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers.contentType = ContentType.json;
    final path = request.uri.path;
    if (request.method == 'GET' && path == '/state') {
      response.write(jsonEncode(stateProvider()));
    } else if (request.method == 'POST' && path == '/control') {
      final body = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        response.statusCode = HttpStatus.badRequest;
        response.write('{"error":"expected JSON object"}');
      } else {
        final ok = controller.apply(decoded);
        response.statusCode = ok ? HttpStatus.ok : HttpStatus.badRequest;
        response.write(ok ? '{"ok":true}' : '{"error":"unknown action"}');
      }
    } else if (request.method == 'GET' && path == '/lyrics') {
      final resolver = lyricsResolver;
      final trackId = request.uri.queryParameters['trackId'];
      if (resolver == null || trackId == null || trackId.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        response.write('{"error":"lyrics unavailable"}');
      } else {
        response.write(jsonEncode(await resolver(trackId)));
      }
    } else {
      response.statusCode = HttpStatus.notFound;
      response.write('{"error":"not found"}');
    }
    await response.close();
  }

  Future<void> dispose() async {
    final server = _server;
    _server = null;
    _port = null;
    await server?.close(force: true);
  }
}

/// Minimal control surface the IPC server drives. Implemented by the
/// desktop coordinator against [PlaybackController].
abstract interface class KikiteIpcController {
  bool apply(Map<String, dynamic> command);
}
