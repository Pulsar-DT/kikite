import 'package:http/http.dart' as http;

import 'server_http_client_web.dart'
    if (dart.library.io) 'server_http_client_io.dart' as impl;
import 'subsonic_models.dart';

/// Sanitizes [raw] custom HTTP headers by trimming header names and dropping
/// empty keys.
Map<String, String> sanitizeCustomHeaders(Map<String, String> raw) {
  if (raw.isEmpty) return const {};
  final out = <String, String>{};
  for (final entry in raw.entries) {
    final key = entry.key.trim();
    if (key.isEmpty) continue;
    out[key] = entry.value.trim();
  }
  return Map<String, String>.unmodifiable(out);
}

/// Extracts lowercase allowed TLS hostnames for [server] (WAN [baseUrl] and
/// optional LAN [localUrl]) so self-signed cert trust stays strictly scoped to
/// this server.
Set<String> allowedHostsForServer(ServerConfig server) {
  final hosts = <String>{};
  void addUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return;
    final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(withScheme);
    final host = uri?.host.trim().toLowerCase() ?? '';
    if (host.isNotEmpty) {
      hosts.add(host);
    }
  }

  addUrl(server.baseUrl);
  addUrl(server.localUrl);
  addUrl(server.resolvedBaseUrl);
  return hosts;
}

/// Wraps an [http.Client] to attach [customHeaders] to every outgoing request
/// without overwriting headers explicitly set on the request.
class HeaderInjectingHttpClient extends http.BaseClient {
  HeaderInjectingHttpClient(
    this._inner,
    Map<String, String> customHeaders, {
    this.closeInner = true,
  }) : _headers = sanitizeCustomHeaders(customHeaders);

  final http.Client _inner;
  final Map<String, String> _headers;
  final bool closeInner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (_headers.isNotEmpty) {
      final existingLower = {
        for (final k in request.headers.keys) k.toLowerCase(),
      };
      for (final entry in _headers.entries) {
        if (!existingLower.contains(entry.key.toLowerCase())) {
          request.headers[entry.key] = entry.value;
        }
      }
    }
    return _inner.send(request);
  }

  @override
  void close() {
    if (closeInner) {
      _inner.close();
    }
    super.close();
  }
}

/// Creates a platform-appropriate [http.Client] configured for [server]:
/// - On IO platforms, honors [ServerConfig.allowSelfSignedCert] strictly for
///   [allowedHostsForServer] hosts.
/// - Attaches [ServerConfig.customHeaders] to all requests.
http.Client createServerHttpClient(ServerConfig server) {
  final base = impl.createPlatformServerHttpClient(
    allowSelfSignedCert: server.allowSelfSignedCert,
    allowedHosts: allowedHostsForServer(server),
  );
  final headers = sanitizeCustomHeaders(server.customHeaders);
  if (headers.isEmpty) return base;
  return HeaderInjectingHttpClient(base, headers, closeInner: true);
}

/// Wraps an injected [http.Client] with [server.customHeaders] when non-empty
/// without taking ownership of closing [inner].
http.Client wrapInjectedHttpClient(http.Client inner, ServerConfig server) {
  final headers = sanitizeCustomHeaders(server.customHeaders);
  if (headers.isEmpty) return inner;
  return HeaderInjectingHttpClient(inner, headers, closeInner: false);
}
