/// Models for LAN-discovered Onzoku / OpenSubsonic music servers.
library;

/// How a LAN server was discovered.
enum DiscoverySource {
  /// Discovered via multicast DNS (mDNS / Bonjour / Avahi).
  mdns,

  /// Discovered via direct LAN HTTP ping probe.
  lanProbe,
}

/// A music server discovered on the local network.
class DiscoveredLanServer {
  const DiscoveredLanServer({
    required this.name,
    required this.host,
    required this.port,
    this.scheme = 'http',
    this.path = '',
    this.serviceType = '',
    this.isOnzoku = false,
    this.serverVersion,
    this.source = DiscoverySource.mdns,
    this.txt = const {},
  });

  /// Human-readable server or instance name.
  final String name;

  /// Resolved IP address or `.local` hostname.
  final String host;

  /// TCP port (e.g. 4100 for Onzoku, 4533 for Navidrome, 80/443).
  final int port;

  /// URL scheme (`http` or `https`).
  final String scheme;

  /// Optional base path (e.g. `/music`), without trailing slash.
  final String path;

  /// mDNS service type (e.g. `_onzoku._tcp.local`) or probe label.
  final String serviceType;

  /// Whether the server advertised itself as Onzoku.
  final bool isOnzoku;

  /// Optional server version advertised in TXT or ping response.
  final String? serverVersion;

  /// Discovery mechanism that found this server.
  final DiscoverySource source;

  /// Raw TXT record key-value metadata, if discovered via mDNS.
  final Map<String, String> txt;

  /// Canonical base URL suitable for `ServerConfig.baseUrl`.
  String get baseUrl {
    final normalizedScheme = scheme.toLowerCase() == 'https' ? 'https' : 'http';
    final isDefaultPort =
        (normalizedScheme == 'http' && port == 80) ||
        (normalizedScheme == 'https' && port == 443);
    final formattedHost =
        host.contains(':') && !host.startsWith('[') ? '[$host]' : host;
    final cleanPath = _normalizePath(path);
    final portPart = isDefaultPort ? '' : ':$port';
    return '$normalizedScheme://$formattedHost$portPart$cleanPath';
  }

  /// Stable deduplication key (case-insensitive canonical origin + path).
  String get dedupeKey => baseUrl.toLowerCase();

  /// Short `host:port` display label for compact chips.
  String get hostPortLabel {
    final formattedHost =
        host.contains(':') && !host.startsWith('[') ? '[$host]' : host;
    return '$formattedHost:$port';
  }

  DiscoveredLanServer copyWith({
    String? name,
    String? host,
    int? port,
    String? scheme,
    String? path,
    String? serviceType,
    bool? isOnzoku,
    String? serverVersion,
    DiscoverySource? source,
    Map<String, String>? txt,
  }) {
    return DiscoveredLanServer(
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      scheme: scheme ?? this.scheme,
      path: path ?? this.path,
      serviceType: serviceType ?? this.serviceType,
      isOnzoku: isOnzoku ?? this.isOnzoku,
      serverVersion: serverVersion ?? this.serverVersion,
      source: source ?? this.source,
      txt: txt ?? this.txt,
    );
  }

  static String _normalizePath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return '';
    final withLeading = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return withLeading.endsWith('/')
        ? withLeading.substring(0, withLeading.length - 1)
        : withLeading;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiscoveredLanServer && dedupeKey == other.dedupeKey;

  @override
  int get hashCode => dedupeKey.hashCode;

  @override
  String toString() =>
      'DiscoveredLanServer(name: $name, url: $baseUrl, onzoku: $isOnzoku, source: $source)';
}
