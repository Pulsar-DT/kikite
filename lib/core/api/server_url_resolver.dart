import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import 'server_http_client.dart';
import 'subsonic_auth.dart';
import 'subsonic_models.dart';

typedef ServerUrlProbe = Future<bool> Function(
  Uri uri,
  Duration timeout, {
  ServerConfig? server,
});

class _ResolvedUrlCacheEntry {
  const _ResolvedUrlCacheEntry({
    required this.localUrl,
    required this.wanUrl,
    required this.resolvedUrl,
    required this.usingLocal,
    required this.resolvedAt,
  });

  final String localUrl;
  final String wanUrl;
  final String resolvedUrl;
  final bool usingLocal;
  final DateTime resolvedAt;
}

/// Probes an optional LAN [ServerConfig.localUrl] with a fast timeout and falls
/// back to the WAN [ServerConfig.baseUrl] when the LAN host is unreachable.
///
/// Decisions are cached briefly ([cacheTtl]) per server to avoid repeated probe
/// latency on every request, and can be reset immediately on network changes or
/// server configuration edits via [invalidate] / [invalidateAll].
class ServerUrlResolver {
  ServerUrlResolver({
    ServerUrlProbe? probe,
    this.probeTimeout = const Duration(milliseconds: 1500),
    this.cacheTtl = const Duration(seconds: 60),
    DateTime Function()? now,
    @visibleForTesting
    http.Client Function(ServerConfig? server)? httpClientFactory,
  }) : _probe =
           probe ??
           ((uri, timeout, {server}) => _defaultProbe(
             uri,
             timeout,
             server: server,
             clientFactory: httpClientFactory,
           )),
       _now = now ?? DateTime.now;

  final ServerUrlProbe _probe;
  final Duration probeTimeout;
  final Duration cacheTtl;
  final DateTime Function() _now;

  final Map<String, _ResolvedUrlCacheEntry> _cache = {};
  final Map<String, Future<String>> _inFlight = {};
  final Map<String, int> _serverEpoch = {};
  int _globalEpoch = 0;

  /// Resolves the active base URL for [server]: returns normalized
  /// [ServerConfig.localUrl] when configured and reachable within
  /// [probeTimeout], otherwise falls back to normalized [ServerConfig.baseUrl].
  Future<String> resolveBaseUrl(
    ServerConfig server, {
    bool forceRefresh = false,
  }) {
    final wanUrl = normalizeServerUrl(server.baseUrl);
    final rawLocal = server.normalizedLocalUrl;
    if (rawLocal == null) {
      _cache.remove(server.id);
      return Future<String>.value(wanUrl);
    }
    final localUrl = normalizeServerUrl(rawLocal);
    if (localUrl.isEmpty || localUrl == wanUrl) {
      _cache.remove(server.id);
      return Future<String>.value(wanUrl);
    }

    if (!forceRefresh) {
      final cached = _cache[server.id];
      if (cached != null &&
          cached.localUrl == localUrl &&
          cached.wanUrl == wanUrl &&
          _now().difference(cached.resolvedAt) < cacheTtl) {
        return Future<String>.value(cached.resolvedUrl);
      }
      final pending = _inFlight[server.id];
      if (pending != null) return pending;
    }

    final future = _probeAndCache(
      server: server,
      localUrl: localUrl,
      wanUrl: wanUrl,
    );
    _inFlight[server.id] = future;
    future.whenComplete(() {
      if (identical(_inFlight[server.id], future)) {
        _inFlight.remove(server.id);
      }
    });
    return future;
  }

  /// Returns a copy of [server] with [ServerConfig.resolvedBaseUrl] populated.
  Future<ServerConfig> resolveServer(
    ServerConfig server, {
    bool forceRefresh = false,
  }) async {
    final resolved = await resolveBaseUrl(server, forceRefresh: forceRefresh);
    if (resolved.isEmpty || resolved == normalizeServerUrl(server.baseUrl)) {
      return server.copyWith(clearResolvedBaseUrl: true);
    }
    return server.copyWith(resolvedBaseUrl: resolved);
  }

  Future<String> _probeAndCache({
    required ServerConfig server,
    required String localUrl,
    required String wanUrl,
  }) async {
    final startGlobalEpoch = _globalEpoch;
    final startServerEpoch = _serverEpoch[server.id] ?? 0;
    final uri = Uri.tryParse(localUrl);
    var reachable = false;
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      try {
        reachable = await _probe(uri, probeTimeout, server: server).timeout(
          probeTimeout + const Duration(milliseconds: 250),
          onTimeout: () => false,
        );
      } catch (_) {
        reachable = false;
      }
    }
    final chosen = reachable ? localUrl : wanUrl;
    if (_globalEpoch == startGlobalEpoch &&
        (_serverEpoch[server.id] ?? 0) == startServerEpoch) {
      _cache[server.id] = _ResolvedUrlCacheEntry(
        localUrl: localUrl,
        wanUrl: wanUrl,
        resolvedUrl: chosen,
        usingLocal: reachable,
        resolvedAt: _now(),
      );
    }
    return chosen;
  }

  /// Returns the currently cached resolved URL for [serverId], if still valid.
  String? cachedUrlFor(String serverId) {
    final entry = _cache[serverId];
    if (entry == null) return null;
    if (_now().difference(entry.resolvedAt) >= cacheTtl) return null;
    return entry.resolvedUrl;
  }

  /// Returns `true` if [serverId] is currently cached as using its LAN URL.
  bool isUsingLocalUrl(String serverId) {
    final entry = _cache[serverId];
    if (entry == null) return false;
    if (_now().difference(entry.resolvedAt) >= cacheTtl) return false;
    return entry.usingLocal;
  }

  /// Clears cached URL resolution for [serverId].
  void invalidate(String serverId) {
    _serverEpoch[serverId] = (_serverEpoch[serverId] ?? 0) + 1;
    _cache.remove(serverId);
    _inFlight.remove(serverId);
  }

  /// Clears all cached LAN/WAN decisions (e.g. on Wi-Fi/cellular change).
  void invalidateAll() {
    _globalEpoch++;
    _cache.clear();
    _inFlight.clear();
  }

  static Future<bool> _defaultProbe(
    Uri baseUri,
    Duration timeout, {
    ServerConfig? server,
    http.Client Function(ServerConfig? server)? clientFactory,
  }) async {
    // Probe without credentials or customHeaders so we never leak secrets to an
    // unverified LAN host or captive portal. Any real Subsonic/OpenSubsonic
    // server responds to unauthenticated ping.view?f=json with HTTP 200 and a
    // JSON `subsonic-response` envelope (typically status: failed, code 10/40).
    final probeUri = baseUri.replace(
      path: '${baseUri.path}/rest/ping.view',
      queryParameters: const <String, String>{
        'v': subsonicApiVersion,
        'c': 'kikite',
        'f': 'json',
      },
    );
    final sanitizedServer = server?.copyWith(customHeaders: const {});
    final client = clientFactory != null
        ? clientFactory(sanitizedServer)
        : (sanitizedServer != null
              ? createServerHttpClient(sanitizedServer)
              : http.Client());
    try {
      final req = http.Request('GET', probeUri)..followRedirects = false;
      final streamed = await client.send(req).timeout(timeout);
      if (streamed.statusCode != 200) {
        await streamed.stream.drain<void>().catchError((_) {});
        return false;
      }
      final bodyBytes = await streamed.stream.toBytes().timeout(timeout);
      final decoded = jsonDecode(utf8.decode(bodyBytes));
      return decoded is Map<String, dynamic> &&
          decoded['subsonic-response'] is Map<String, dynamic>;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }
}
