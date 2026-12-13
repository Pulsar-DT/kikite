import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:kikite/core/logging/app_logger.dart';

import 'local_cast_server_stub.dart';

void _logCastServerDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[local-cast-server] $message'));
  }
}

void _logCastServerWarn(String message) {
  debugPrint(AppLogger.redactText('[local-cast-server] WARN $message'));
}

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
  Future<Uri?>? _startFuture;
  int _startEpoch = 0;
  final Map<String, _RegisteredAsset> _tokenToAsset = {};
  final Map<String, String> _pathToToken = {};
  final Random _random = Random.secure();

  @override
  bool get isSupported => true;

  @override
  int? get port => _server?.port;

  @override
  String? get host => _host;

  @override
  Future<Uri?> start({String? bindHost}) {
    if (_server != null && _host != null) {
      return Future.value(
        Uri(scheme: 'http', host: _host, port: _server!.port),
      );
    }
    final pending = _startFuture;
    if (pending != null) return pending;
    final future = _startInternal(bindHost: bindHost);
    _startFuture = future;
    return future.whenComplete(() {
      if (identical(_startFuture, future)) {
        _startFuture = null;
      }
    });
  }

  Future<Uri?> _startInternal({String? bindHost}) async {
    final epoch = _startEpoch;
    final resolvedHost = bindHost ?? await _resolveLanIpv4Host();
    if (epoch != _startEpoch) return null;

    final bindAddress = InternetAddress.tryParse(resolvedHost);
    if (bindAddress == null ||
        bindAddress.type != InternetAddressType.IPv4 ||
        bindAddress == InternetAddress.anyIPv4) {
      throw StateError(
        'Invalid LAN IPv4 address for local Cast relay server: $resolvedHost',
      );
    }

    final HttpServer server = await HttpServer.bind(bindAddress, 0);
    final effectiveHost = resolvedHost;

    if (epoch != _startEpoch) {
      await server.close(force: true);
      return null;
    }

    _server = server;
    _host = effectiveHost;
    unawaited(
      server.forEach(_handleRequest).catchError((Object e) {
        _logCastServerWarn('Local cast server loop error: $e');
      }),
    );
    return Uri(scheme: 'http', host: effectiveHost, port: server.port);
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

    final token = _generateToken();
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

  String _generateToken() {
    final bytes = List<int>.generate(
      16,
      (_) => _random.nextInt(256),
      growable: false,
    );
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  @override
  void clearRegistry() {
    _tokenToAsset.clear();
    _pathToToken.clear();
  }

  @override
  Future<void> stop() async {
    _startEpoch++;
    _startFuture = null;
    final server = _server;
    _server = null;
    _host = null;
    clearRegistry();
    if (server != null) {
      await server.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    var headersSent = false;
    try {
      final method = request.method.toUpperCase();
      if (method == 'OPTIONS') {
        final res = request.response;
        res.statusCode = HttpStatus.noContent;
        res.headers
          ..set('Access-Control-Allow-Origin', '*')
          ..set('Access-Control-Allow-Methods', 'GET, HEAD, OPTIONS')
          ..set('Access-Control-Allow-Headers', 'Range, Content-Type')
          ..set(
            'Access-Control-Expose-Headers',
            'Accept-Ranges, Content-Range, Content-Length',
          );
        await res.close();
        return;
      }
      if (method != 'GET' && method != 'HEAD') {
        request.response.statusCode = HttpStatus.methodNotAllowed;
        request.response.headers.set(
          HttpHeaders.allowHeader,
          'GET, HEAD, OPTIONS',
        );
        await request.response.close();
        return;
      }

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
      if (!await file.exists()) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final totalLength = await file.length();
      final res = request.response;
      res.headers
        ..set(HttpHeaders.contentTypeHeader, asset.contentType)
        ..set(HttpHeaders.acceptRangesHeader, 'bytes')
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set('Access-Control-Allow-Origin', '*')
        ..set(
          'Access-Control-Expose-Headers',
          'Accept-Ranges, Content-Range, Content-Length',
        );

      if (method == 'HEAD') {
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
        headersSent = true;
        await res.addStream(file.openRead(start, end + 1));
        await res.close();
        return;
      }

      res.statusCode = HttpStatus.ok;
      res.contentLength = totalLength;
      headersSent = true;
      await res.addStream(file.openRead());
      await res.close();
    } catch (e) {
      _logCastServerWarn(
        'Local cast request error for ${_redactCastPath(request.uri)}: $e',
      );
      if (!headersSent) {
        try {
          request.response.statusCode = HttpStatus.internalServerError;
        } catch (statusErr) {
          _logCastServerDebug(
            'Ignoring error setting 500 status on cast response: $statusErr',
          );
        }
      }
      try {
        await request.response.close();
      } catch (closeErr) {
        _logCastServerDebug(
          'Ignoring error closing cast response: $closeErr',
        );
      }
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

  static String _redactCastPath(Uri uri) {
    final segments = uri.pathSegments;
    if (segments.length >= 2 && segments[0] == 'media') {
      return uri
          .replace(pathSegments: ['media', 'REDACTED', ...segments.skip(2)])
          .toString();
    }
    return uri.toString();
  }

  static const List<String> _excludedInterfacePrefixes = [
    'tun',
    'utun',
    'wg',
    'tailscale',
    'rmnet',
    'pdp_ip',
    'docker',
    'br-',
    'veth',
    'lo',
  ];

  static const List<String> _preferredInterfacePrefixes = [
    'wlan',
    'en0',
    'eth',
    'enp',
    'wlp',
  ];

  @visibleForTesting
  static String? selectBestLanIpv4(
    Iterable<({String name, List<String> ipv4s})> interfaces,
  ) {
    String? fallbackPrivate;
    for (final iface in interfaces) {
      final lower = iface.name.toLowerCase();
      if (_isExcludedInterface(lower)) continue;
      final preferred = _isPreferredInterface(lower);
      for (final ip in iface.ipv4s) {
        if (ip == '127.0.0.1' || !_isRfc1918Private(ip)) continue;
        if (preferred) return ip;
        fallbackPrivate ??= ip;
      }
    }
    return fallbackPrivate;
  }

  static bool _isExcludedInterface(String lowerName) {
    for (final prefix in _excludedInterfacePrefixes) {
      if (lowerName.startsWith(prefix)) return true;
    }
    return false;
  }

  static bool _isPreferredInterface(String lowerName) {
    for (final prefix in _preferredInterfacePrefixes) {
      if (prefix == 'en0') {
        if (lowerName == 'en0') return true;
      } else if (lowerName.startsWith(prefix)) {
        return true;
      }
    }
    return false;
  }

  static Future<String> _resolveLanIpv4Host() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLinkLocal: false,
    );
    final selected = selectBestLanIpv4(
      interfaces.map(
        (iface) => (
          name: iface.name,
          ipv4s: [
            for (final addr in iface.addresses)
              if (!addr.isLoopback) addr.address,
          ],
        ),
      ),
    );
    if (selected == null) {
      throw StateError(
        'No reachable LAN IPv4 address found for local Cast relay server. '
        'Connect to Wi-Fi or a local network.',
      );
    }
    return selected;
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
