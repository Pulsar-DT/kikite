import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'local_cast_server_stub.dart';

class _RegisteredAsset {
  const _RegisteredAsset({
    required this.path,
    required this.contentType,
  });

  final String path;
  final String contentType;
}

PlatformLocalCastServer createPlatformLocalCastServer() => IoLocalCastServer();

class IoLocalCastServer implements PlatformLocalCastServer {
  HttpServer? _server;
  String? _host;
  final Map<String, _RegisteredAsset> _tokenToAsset = {};
  final Map<String, String> _pathToToken = {};
  final Random _random = Random.secure();
  int _counter = 0;

  @override
  bool get isSupported => true;

  @override
  int? get port => _server?.port;

  @override
  String? get host => _host;

  @override
  Future<Uri?> start({String? bindHost}) async {
    if (_server != null && _host != null) {
      return Uri(scheme: 'http', host: _host, port: _server!.port);
    }
    final resolvedHost = bindHost ?? await _resolveLanIpv4Host();
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    _host = resolvedHost;
    unawaited(
      server.forEach(_handleRequest).catchError((_) {}),
    );
    return Uri(scheme: 'http', host: resolvedHost, port: server.port);
  }

  @override
  Uri? registerFile(String path, {required String contentType}) {
    final server = _server;
    final host = _host;
    if (server == null || host == null || path.isEmpty) return null;

    final existing = _pathToToken[path];
    if (existing != null) {
      final asset = _tokenToAsset[existing];
      if (asset != null && asset.contentType == contentType) {
        return Uri(
          scheme: 'http',
          host: host,
          port: server.port,
          pathSegments: ['media', existing],
        );
      }
    }

    _counter++;
    final nonce = _random.nextInt(1 << 30).toRadixString(36);
    final token = 'a${_counter}_$nonce';
    _pathToToken[path] = token;
    _tokenToAsset[token] = _RegisteredAsset(
      path: path,
      contentType: contentType,
    );
    return Uri(
      scheme: 'http',
      host: host,
      port: server.port,
      pathSegments: ['media', token],
    );
  }

  @override
  void clearRegistry() {
    _tokenToAsset.clear();
    _pathToToken.clear();
  }

  @override
  Future<void> stop() async {
    final server = _server;
    _server = null;
    _host = null;
    clearRegistry();
    if (server != null) {
      await server.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final segments = request.uri.pathSegments;
      if (segments.length != 2 || segments[0] != 'media') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      final asset = _tokenToAsset[segments[1]];
      if (asset == null) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final file = File(asset.path);
      if (!file.existsSync()) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final totalLength = file.lengthSync();
      final res = request.response;
      res.headers
        ..set(HttpHeaders.contentTypeHeader, asset.contentType)
        ..set(HttpHeaders.acceptRangesHeader, 'bytes')
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set('Access-Control-Allow-Origin', '*');

      if (request.method.toUpperCase() == 'HEAD') {
        res.statusCode = HttpStatus.ok;
        res.contentLength = totalLength;
        await res.close();
        return;
      }

      final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
      if (rangeHeader != null && rangeHeader.isNotEmpty) {
        final parsed = _parseByteRange(rangeHeader, totalLength);
        if (parsed == null) {
          res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          res.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$totalLength');
          await res.close();
          return;
        }
        final (:start, :end) = parsed;
        res.statusCode = HttpStatus.partialContent;
        res.contentLength = end - start + 1;
        res.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/$totalLength',
        );
        await res.addStream(file.openRead(start, end + 1));
        await res.close();
        return;
      }

      res.statusCode = HttpStatus.ok;
      res.contentLength = totalLength;
      await res.addStream(file.openRead());
      await res.close();
    } catch (_) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }

  static ({int start, int end})? _parseByteRange(
    String header,
    int totalLength,
  ) {
    if (totalLength <= 0) return null;
    final trimmed = header.trim().toLowerCase();
    if (!trimmed.startsWith('bytes=')) return null;
    final spec = trimmed.substring('bytes='.length).split(',').first.trim();
    final dashIdx = spec.indexOf('-');
    if (dashIdx < 0) return null;
    final left = spec.substring(0, dashIdx).trim();
    final right = spec.substring(dashIdx + 1).trim();

    if (left.isEmpty) {
      final suffixLen = int.tryParse(right);
      if (suffixLen == null || suffixLen <= 0) return null;
      final start = max(0, totalLength - suffixLen);
      return (start: start, end: totalLength - 1);
    }

    final start = int.tryParse(left);
    if (start == null || start < 0 || start >= totalLength) return null;
    final int end;
    if (right.isEmpty) {
      end = totalLength - 1;
    } else {
      final parsedEnd = int.tryParse(right);
      if (parsedEnd == null || parsedEnd < start) return null;
      end = min(parsedEnd, totalLength - 1);
    }
    return (start: start, end: end);
  }

  static Future<String> _resolveLanIpv4Host() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      String? fallbackNonLoopback;
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (addr.isLoopback) continue;
          final ip = addr.address;
          if (_isRfc1918Private(ip)) return ip;
          fallbackNonLoopback ??= ip;
        }
      }
      if (fallbackNonLoopback != null) return fallbackNonLoopback;
    } catch (_) {}
    return InternetAddress.loopbackIPv4.address;
  }

  static bool _isRfc1918Private(String ip) {
    if (ip.startsWith('192.168.') || ip.startsWith('10.')) return true;
    final parts = ip.split('.');
    if (parts.length == 4 && parts[0] == '172') {
      final second = int.tryParse(parts[1]) ?? -1;
      return second >= 16 && second <= 31;
    }
    return false;
  }
}
