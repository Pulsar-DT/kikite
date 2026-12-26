/// Web stub for [LanDiscoveryService] where raw UDP multicast sockets are
/// unavailable.
library;

import 'lan_discovery_models.dart';

/// Platform-specific LAN discovery service (Web no-op stub).
class LanDiscoveryService {
  const LanDiscoveryService();

  /// Whether LAN mDNS/probe discovery is supported on the current platform.
  static const bool isSupported = false;

  /// Returns an empty stream on Web.
  Stream<DiscoveredLanServer> discover({
    Duration timeout = const Duration(seconds: 3),
    bool enableLanProbe = true,
  }) => const Stream.empty();
}
