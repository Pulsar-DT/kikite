/// Cross-platform LAN mDNS & probe discovery facade.
library;

export 'lan_discovery_models.dart';
export 'lan_discovery_service_stub.dart'
    if (dart.library.io) 'lan_discovery_service_io.dart';
export 'mdns_packet.dart';
