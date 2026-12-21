import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../version.dart';

/// Resolved cover artwork payload returned by [KikiteIpcServer.coverResolver].
class KikiteIpcCover {
  const KikiteIpcCover({
    required this.bytes,
    required this.contentType,
  });

  final Uint8List bytes;
  final String contentType;
}

/// Cross-platform desktop IPC server (Protocol v1) so external desktop
/// integrations (compositor plugins, status bars, Stream Deck, Raycast,
/// Rainmeter, CLI wrappers, etc.) can observe playback state and drive Kikite
/// using one uniform HTTP/JSON + SSE protocol on Linux, macOS, and Windows.
///
/// Endpoints:
///   GET  /health           -> `{"ok":true,"protocolVersion":1,"appVersion":"..."}`
///   GET  /state            -> JSON snapshot of current playback state
///   GET  /events           -> SSE stream pushing `event: state` on changes
///   GET  /cover[?trackId=] -> cached artwork image bytes for current/given track
///   GET  /lyrics[?trackId=]-> structured lyrics JSON array for current/given track
///   POST /control          -> `{"action":"...","value":...}` control command
///
/// Security:
///   - Binds exclusively to IPv4 loopback (`127.0.0.1`), plus an optional Unix
///     domain socket on Linux/macOS speaking the exact same HTTP/JSON protocol.
///   - Rejects any request carrying an `Origin` header (prevents browser CSRF).
///   - Validates `Host` on TCP requests (`127.0.0.1`, `localhost`, `::1`).
///   - Enforces `Content-Type: application/json` and a 16 KiB body limit on
///     `POST /control`.
class KikiteIpcServer {
  /// Wire protocol version included in discovery metadata, `/health`, `/state`,
  /// and SSE `state` frames.
  static const int protocolVersion = 1;

  /// Fixed default loopback port so simple integrations can connect directly
  /// without reading the discovery file.
  static const int defaultPort = 47823;

  /// Maximum allowed body size for `POST /control`.
  static const int maxControlBodyBytes = 16 * 1024;

  static const Duration _sseKeepaliveInterval = Duration(seconds: 25);

  KikiteIpcServer({
    required this.stateProvider,
    required this.controller,
    this.lyricsResolver,
    this.coverResolver,
    this.searchResolver,
    this.preferredPort = defaultPort,
    this.fallbackToEphemeralPort = true,
    this.enableUnixSocket = true,
    this.writeDiscoveryFile = true,
    this.discoveryFile,
    this.unixSocketFile,
  });

  final Map<String, dynamic> Function() stateProvider;
  final KikiteIpcController controller;
  final Future<List<Map<String, dynamic>>> Function(String trackId)?
      lyricsResolver;
  final Future<KikiteIpcCover?> Function(String? trackId)? coverResolver;
  final Future<List<Map<String, dynamic>>> Function(String query)? searchResolver;
  final int preferredPort;
  final bool fallbackToEphemeralPort;
  final bool enableUnixSocket;
  final bool writeDiscoveryFile;
  final File? discoveryFile;
  final File? unixSocketFile;

  HttpServer? _tcpServer;
  HttpServer? _unixServer;
  int? _boundPort;
  String? _unixSocketPath;
  String? _discoveryFilePath;
  bool _wroteDiscoveryFile = false;
  bool _disposed = false;

  final Set<HttpResponse> _sseClients = <HttpResponse>{};
  Timer? _keepaliveTimer;

  /// Bound TCP port on `127.0.0.1`, or `null` if not running.
  int? get boundPort => _boundPort;

  /// Bound Unix domain socket path (Linux/macOS), or `null` if not active.
  String? get unixSocketPath => _unixSocketPath;

  /// Path of the written `ipc.json` discovery file, or `null` if not written.
  String? get discoveryFilePath => _discoveryFilePath;

  /// Number of currently connected SSE `/events` clients.
  int get sseClientCount => _sseClients.length;

  static bool get _isFlutterTest =>
      Platform.environment['FLUTTER_TEST'] == 'true';

  /// Default per-user directory for IPC runtime metadata (`ipc.json`, `ipc.sock`).
  static Directory? defaultRuntimeDirectory() {
    final env = Platform.environment;
    if (Platform.isLinux) {
      final xdg = env['XDG_RUNTIME_DIR']?.trim();
      if (xdg != null && xdg.isNotEmpty) {
        return Directory('$xdg/kikite');
      }
      final home = env['HOME']?.trim();
      if (home != null && home.isNotEmpty) {
        return Directory('$home/.cache/kikite');
      }
      return null;
    }
    if (Platform.isMacOS) {
      final home = env['HOME']?.trim();
      if (home != null && home.isNotEmpty) {
        return Directory('$home/Library/Application Support/kikite');
      }
      return null;
    }
    if (Platform.isWindows) {
      final localAppData =
          (env['LOCALAPPDATA'] ?? env['APPDATA'])?.trim();
      if (localAppData != null && localAppData.isNotEmpty) {
        return Directory('$localAppData\\kikite');
      }
      return null;
    }
    return null;
  }

  /// Default discovery metadata file path for the current desktop OS.
  static File? defaultDiscoveryFile() {
    final dir = defaultRuntimeDirectory();
    if (dir == null) return null;
    return File('${dir.path}${Platform.pathSeparator}ipc.json');
  }

  /// Default Unix domain socket path on Linux and macOS (`null` on Windows).
  static File? defaultUnixSocketFile() {
    if (!Platform.isLinux && !Platform.isMacOS) return null;
    final dir = defaultRuntimeDirectory();
    if (dir == null) return null;
    return File('${dir.path}${Platform.pathSeparator}ipc.sock');
  }

  /// Starts the loopback TCP server (and optional Unix socket on Linux/macOS)
  /// and writes the `ipc.json` discovery file. Returns the bound TCP port.
  Future<int?> start() async {
    if (_disposed) return null;
    if (_tcpServer != null) return _boundPort;

    HttpServer? server;
    try {
      server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        preferredPort,
      );
    } on Object {
      if (fallbackToEphemeralPort && preferredPort != 0) {
        try {
          server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        } on Object {
          return null;
        }
      } else {
        return null;
      }
    }

    _tcpServer = server;
    _boundPort = server.port;
    unawaited(_serve(server, isUnixSocket: false));

    final boundPreferred =
        preferredPort == 0 || _boundPort == preferredPort;
    if (enableUnixSocket &&
        (Platform.isLinux || Platform.isMacOS) &&
        (unixSocketFile != null || (!_isFlutterTest && boundPreferred))) {
      await _startUnixSocket();
    }

    if (writeDiscoveryFile && (discoveryFile != null || !_isFlutterTest)) {
      await _writeDiscoveryMetadata();
    }

    return _boundPort;
  }

  Future<void> _startUnixSocket() async {
    final sockFile = unixSocketFile ?? defaultUnixSocketFile();
    if (sockFile == null) return;
    try {
      await sockFile.parent.create(recursive: true);
      if (await sockFile.exists()) {
        // Only remove a stale socket if nothing is actively accepting on it.
        var alive = false;
        try {
          final probe = await Socket.connect(
            InternetAddress(sockFile.path, type: InternetAddressType.unix),
            0,
            timeout: const Duration(milliseconds: 150),
          );
          alive = true;
          await probe.close();
        } on Object {
          alive = false;
        }
        if (alive) return;
        try {
          await sockFile.delete();
        } on Object {
          return;
        }
      }
      final addr = InternetAddress(
        sockFile.path,
        type: InternetAddressType.unix,
      );
      final unix = await HttpServer.bind(addr, 0);
      _unixServer = unix;
      _unixSocketPath = sockFile.path;
      // Restrict socket permissions to the current user (0600) on POSIX.
      if (Platform.isLinux || Platform.isMacOS) {
        try {
          await Process.run('chmod', ['600', sockFile.path]);
        } on Object {
          // Best-effort; XDG_RUNTIME_DIR is already 0700 on Linux.
        }
      }
      unawaited(_serve(unix, isUnixSocket: true));
    } on Object {
      // Loopback TCP remains available even if Unix socket binding fails.
      _unixServer = null;
      _unixSocketPath = null;
    }
  }

  Future<void> _writeDiscoveryMetadata() async {
    final file = discoveryFile ?? defaultDiscoveryFile();
    final port = _boundPort;
    if (file == null || port == null) return;
    try {
      await file.parent.create(recursive: true);
      final payload = <String, dynamic>{
        'protocolVersion': protocolVersion,
        'appVersion': kAppVersion,
        'pid': pid,
        'host': '127.0.0.1',
        'port': port,
        'url': 'http://127.0.0.1:$port',
        if (_unixSocketPath != null) 'socketPath': _unixSocketPath,
      };
      final tmp = File('${file.path}.tmp.$pid');
      await tmp.writeAsString(jsonEncode(payload));
      await tmp.rename(file.path);
      _discoveryFilePath = file.path;
      _wroteDiscoveryFile = true;
    } on Object {
      // Discovery file is best-effort; server still serves loopback HTTP.
    }
  }

  /// Pushes a `state` SSE event to all currently connected `/events` clients.
  void broadcastState([Map<String, dynamic>? snapshot]) {
    if (_disposed || _sseClients.isEmpty) return;
    final payload = _normalizeState(snapshot ?? stateProvider());
    final frame = 'event: state\ndata: ${jsonEncode(payload)}\n\n';
    _broadcastRawSse(frame);
  }

  void _broadcastRawSse(String frame) {
    if (_sseClients.isEmpty) return;
    final dead = <HttpResponse>[];
    for (final client in List<HttpResponse>.of(_sseClients)) {
      try {
        client.write(frame);
        unawaited(
          client.flush().catchError((Object _) {
            _removeSseClient(client);
          }),
        );
      } on Object {
        dead.add(client);
      }
    }
    for (final client in dead) {
      _removeSseClient(client);
    }
  }

  void _addSseClient(HttpResponse client) {
    _sseClients.add(client);
    _keepaliveTimer ??= Timer.periodic(_sseKeepaliveInterval, (_) {
      if (_sseClients.isEmpty) {
        _keepaliveTimer?.cancel();
        _keepaliveTimer = null;
        return;
      }
      _broadcastRawSse(': keepalive\n\n');
    });
  }

  void _removeSseClient(HttpResponse client) {
    _sseClients.remove(client);
    if (_sseClients.isEmpty) {
      _keepaliveTimer?.cancel();
      _keepaliveTimer = null;
    }
    try {
      unawaited(client.close().catchError((Object _) {}));
    } on Object {
      // Already closed.
    }
  }

  Future<void> _serve(HttpServer server, {required bool isUnixSocket}) async {
    await for (final request in server) {
      unawaited(_handleSafely(request, isUnixSocket: isUnixSocket));
    }
  }

  Future<void> _handleSafely(
    HttpRequest request, {
    required bool isUnixSocket,
  }) async {
    try {
      await _handle(request, isUnixSocket: isUnixSocket);
    } on Object {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        request.response.headers.contentType = ContentType.json;
        request.response.write('{"error":"internal server error"}');
        await request.response.close();
      } on Object {
        // Response already closed or detached.
      }
    }
  }

  bool _isAllowedHost(String? rawHost) {
    if (rawHost == null || rawHost.trim().isEmpty) return true;
    final host = rawHost.trim().toLowerCase();
    String hostname;
    if (host.startsWith('[')) {
      final close = host.indexOf(']');
      if (close < 0) return false;
      hostname = host.substring(1, close);
    } else {
      final colon = host.indexOf(':');
      hostname = colon >= 0 ? host.substring(0, colon) : host;
    }
    return hostname == '127.0.0.1' ||
        hostname == 'localhost' ||
        hostname == '::1';
  }

  Map<String, dynamic> _normalizeState(Map<String, dynamic> raw) {
    if (raw['protocolVersion'] == protocolVersion) return raw;
    return <String, dynamic>{
      'protocolVersion': protocolVersion,
      ...raw,
    };
  }

  Future<void> _handle(
    HttpRequest request, {
    required bool isUnixSocket,
  }) async {
    final response = request.response;

    // Block cross-origin browser requests (CSRF protection).
    if (request.headers.value('origin') != null) {
      response.statusCode = HttpStatus.forbidden;
      response.headers.contentType = ContentType.json;
      response.write('{"error":"cross-origin requests are not allowed"}');
      await response.close();
      return;
    }

    // Block DNS rebinding on loopback TCP sockets.
    if (!isUnixSocket && !_isAllowedHost(request.headers.value(HttpHeaders.hostHeader))) {
      response.statusCode = HttpStatus.forbidden;
      response.headers.contentType = ContentType.json;
      response.write('{"error":"invalid host"}');
      await response.close();
      return;
    }

    final path = request.uri.path;
    final method = request.method;

    if (method == 'GET' && (path == '/' || path == '/health')) {
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({
          'ok': true,
          'protocolVersion': protocolVersion,
          'appVersion': kAppVersion,
        }),
      );
      await response.close();
      return;
    }

    if (method == 'GET' && path == '/state') {
      response.headers.contentType = ContentType.json;
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      response.write(jsonEncode(_normalizeState(stateProvider())));
      await response.close();
      return;
    }

    if (method == 'GET' && path == '/events') {
      response.statusCode = HttpStatus.ok;
      response.headers.set(
        HttpHeaders.contentTypeHeader,
        'text/event-stream; charset=utf-8',
      );
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      response.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
      response.headers.set('X-Accel-Buffering', 'no');
      response.bufferOutput = false;

      _addSseClient(response);
      unawaited(
        response.done.whenComplete(() => _removeSseClient(response)),
      );
      final initial = _normalizeState(stateProvider());
      response.write('event: state\ndata: ${jsonEncode(initial)}\n\n');
      await response.flush();
      return;
    }

    if (method == 'GET' && path == '/cover') {
      final resolver = coverResolver;
      if (resolver == null) {
        response.statusCode = HttpStatus.notFound;
        response.headers.contentType = ContentType.json;
        response.write('{"error":"cover unavailable"}');
        await response.close();
        return;
      }
      final trackIdParam = request.uri.queryParameters['trackId']?.trim();
      final cover = await resolver(
        (trackIdParam != null && trackIdParam.isNotEmpty) ? trackIdParam : null,
      );
      if (cover == null || cover.bytes.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        response.headers.contentType = ContentType.json;
        response.write('{"error":"cover unavailable"}');
        await response.close();
        return;
      }
      response.statusCode = HttpStatus.ok;
      response.headers.set(HttpHeaders.contentTypeHeader, cover.contentType);
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      response.headers.contentLength = cover.bytes.length;
      response.add(cover.bytes);
      await response.close();
      return;
    }

    if (method == 'GET' && path == '/lyrics') {
      response.headers.contentType = ContentType.json;
      final resolver = lyricsResolver;
      var trackId = request.uri.queryParameters['trackId']?.trim() ?? '';
      if (trackId.isEmpty) {
        final track = stateProvider()['track'];
        if (track is Map && track['id'] is String) {
          trackId = (track['id'] as String).trim();
        }
      }
      if (resolver == null || trackId.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        response.write('{"error":"lyrics unavailable"}');
      } else {
        final lyrics = await resolver(trackId);
        response.write(jsonEncode(lyrics));
      }
      await response.close();
      return;
    }

    if (method == 'GET' && path == '/search') {
      response.headers.contentType = ContentType.json;
      final resolver = searchResolver;
      final query = request.uri.queryParameters['q']?.trim() ?? '';
      if (resolver == null || query.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        response.write('{"error":"search unavailable"}');
      } else {
        response.write(jsonEncode(await resolver(query)));
      }
      await response.close();
      return;
    }

    if (method == 'POST' && path == '/control') {
      response.headers.contentType = ContentType.json;
      final mime = request.headers.contentType?.mimeType.toLowerCase();
      if (mime != 'application/json') {
        response.statusCode = HttpStatus.unsupportedMediaType;
        response.write('{"error":"Content-Type must be application/json"}');
        await response.close();
        return;
      }

      final bytes = await _readBoundedBody(request, maxControlBodyBytes);
      if (bytes == null) {
        response.statusCode = HttpStatus.requestEntityTooLarge;
        response.write('{"error":"payload too large"}');
        await response.close();
        return;
      }

      final Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(bytes));
      } on FormatException {
        response.statusCode = HttpStatus.badRequest;
        response.write('{"error":"invalid JSON"}');
        await response.close();
        return;
      }

      if (decoded is! Map<String, dynamic>) {
        response.statusCode = HttpStatus.badRequest;
        response.write('{"error":"expected JSON object"}');
      } else {
        final ok = await controller.apply(decoded);
        response.statusCode = ok ? HttpStatus.ok : HttpStatus.badRequest;
        response.write(ok ? '{"ok":true}' : '{"error":"unknown or invalid action"}');
      }
      await response.close();
      return;
    }

    response.statusCode = HttpStatus.notFound;
    response.headers.contentType = ContentType.json;
    response.write('{"error":"not found"}');
    await response.close();
  }

  Future<Uint8List?> _readBoundedBody(HttpRequest request, int maxBytes) async {
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in request) {
      total += chunk.length;
      if (total > maxBytes) return null;
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  /// Stops all listeners, closes active SSE clients, and removes the discovery
  /// file and Unix socket created by this instance.
  Future<void> dispose() async {
    _disposed = true;
    _keepaliveTimer?.cancel();
    _keepaliveTimer = null;

    final clients = List<HttpResponse>.of(_sseClients);
    _sseClients.clear();
    for (final client in clients) {
      try {
        await client.close().timeout(const Duration(milliseconds: 200));
      } on Object {
        // Ignore already-closed clients.
      }
    }

    final tcp = _tcpServer;
    final unix = _unixServer;
    final sockPath = _unixSocketPath;
    final discPath = _discoveryFilePath;
    final wroteDisc = _wroteDiscoveryFile;

    _tcpServer = null;
    _unixServer = null;
    _boundPort = null;
    _unixSocketPath = null;
    _discoveryFilePath = null;
    _wroteDiscoveryFile = false;

    await tcp?.close(force: true);
    await unix?.close(force: true);

    if (sockPath != null) {
      try {
        final f = File(sockPath);
        if (await f.exists()) {
          await f.delete();
        }
      } on Object {
        // Best-effort cleanup.
      }
    }

    if (wroteDisc && discPath != null) {
      try {
        final f = File(discPath);
        if (await f.exists()) {
          final raw = await f.readAsString();
          final decoded = jsonDecode(raw);
          if (decoded is Map && decoded['pid'] == pid) {
            await f.delete();
          }
        }
      } on Object {
        // Best-effort cleanup.
      }
    }
  }
}

/// Minimal control surface the IPC server drives. Implemented by the
/// desktop coordinator against [PlaybackController].
abstract interface class KikiteIpcController {
  FutureOr<bool> apply(Map<String, dynamic> command);
}
