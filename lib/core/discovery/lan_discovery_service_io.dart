/// Native (Desktop / Android / iOS) LAN server discovery service using pure
/// Dart stdlib UDP multicast mDNS + lightweight local HTTP ping probes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'lan_discovery_models.dart';
import 'mdns_packet.dart';

/// Common ports to probe on localhost / local interface hosts when mDNS
/// advertisements are absent or blocked by AP isolation.
const List<int> kCommonMusicServerPorts = [
  4100, // Onzoku default
  4533, // Navidrome default
  4040, // Subsonic / Airsonic default
  4747, // Gonic default
];

/// Platform-specific LAN discovery service (Desktop / Android / iOS).
class LanDiscoveryService {
  const LanDiscoveryService();

  /// Whether LAN mDNS/probe discovery is supported on the current platform.
  static const bool isSupported = true;

  /// Discovers Onzoku and OpenSubsonic servers on the LAN via mDNS multicast
  /// (`_onzoku._tcp.local`, `_subsonic._tcp.local`, `_http._tcp.local`) and
  /// lightweight local HTTP ping probes.
  ///
  /// Emits each newly discovered [DiscoveredLanServer] (deduplicated by
  /// canonical base URL) until [timeout] elapses or the returned stream
  /// subscription is cancelled.
  Stream<DiscoveredLanServer> discover({
    Duration timeout = const Duration(seconds: 3),
    bool enableLanProbe = true,
  }) {
    final controller = StreamController<DiscoveredLanServer>();
    final seen = <String, DiscoveredLanServer>{};
    var closed = false;

    void emitIfNew(DiscoveredLanServer server) {
      if (closed || controller.isClosed) return;
      final existing = seen[server.dedupeKey];
      if (existing == null || (!existing.isOnzoku && server.isOnzoku)) {
        seen[server.dedupeKey] = server;
        controller.add(server);
      }
    }

    Future<void> run() async {
      final tasks = <Future<void>>[
        _runMdnsScan(timeout: timeout, onFound: emitIfNew),
      ];
      if (enableLanProbe) {
        tasks.add(_runLocalHostProbe(timeout: timeout, onFound: emitIfNew));
      }
      await Future.wait(tasks);
      if (!closed && !controller.isClosed) {
        await controller.close();
      }
    }

    controller.onListen = () {
      unawaited(run());
    };
    controller.onCancel = () {
      closed = true;
    };

    return controller.stream;
  }

  Future<void> _runMdnsScan({
    required Duration timeout,
    required void Function(DiscoveredLanServer server) onFound,
  }) async {
    RawDatagramSocket? socket;
    StreamSubscription<RawSocketEvent>? sub;
    Timer? reQueryTimer;

    try {
      // Bind ephemeral UDP port with reuseAddress so we don't conflict with
      // Avahi / mDNSResponder on port 5353, while still receiving unicast-bit
      // mDNS responses and joining the multicast group when permitted.
      try {
        socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          kMdnsPort,
          reuseAddress: true,
          reusePort: !Platform.isWindows,
        );
      } catch (_) {
        socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          0,
          reuseAddress: true,
        );
      }

      final multicastAddr = InternetAddress(kMdnsMulticastIpv4);
      try {
        socket.joinMulticast(multicastAddr);
      } catch (_) {
        // Joining multicast may fail on restricted interfaces; unicast-response
        // queries (QU bit) still deliver replies to our bound port.
      }

      final resolver = MdnsServiceResolver();
      final queryPacket = encodeMdnsPtrQuery(
        kMusicMdnsServiceTypes,
        unicastResponse: true,
      );

      sub = socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        Datagram? dg;
        while ((dg = socket?.receive()) != null) {
          final packet = decodeMdnsPacket(dg!.data);
          if (packet == null) continue;
          final servers = resolver.addPacket(packet);
          for (final s in servers) {
            onFound(s);
          }
        }
      }, onError: (_) {});

      // Send initial query + one re-query halfway through the timeout.
      void sendQuery() {
        try {
          socket?.send(queryPacket, multicastAddr, kMdnsPort);
        } catch (_) {}
      }

      sendQuery();
      final retryDelay = Duration(
        milliseconds: (timeout.inMilliseconds ~/ 3).clamp(300, 1200),
      );
      reQueryTimer = Timer(retryDelay, sendQuery);

      await Future<void>.delayed(timeout);
    } catch (_) {
      // Non-fatal: LAN discovery is best-effort.
    } finally {
      reQueryTimer?.cancel();
      await sub?.cancel();
      socket?.close();
    }
  }

  /// Probes localhost and the device's own LAN IPv4 addresses on common
  /// Onzoku/Subsonic ports to quickly find locally-running servers even if
  /// mDNS is disabled.
  Future<void> _runLocalHostProbe({
    required Duration timeout,
    required void Function(DiscoveredLanServer server) onFound,
  }) async {
    final hosts = <String>{'127.0.0.1'};
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.isLinkLocal) {
            hosts.add(addr.address);
          }
        }
      }
    } catch (_) {}

    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 700);
    final probeTimeout = Duration(
      milliseconds: timeout.inMilliseconds.clamp(500, 1500),
    );

    try {
      final futures = <Future<void>>[];
      for (final host in hosts) {
        for (final port in kCommonMusicServerPorts) {
          futures.add(
            _probeSingleEndpoint(
              client: client,
              host: host,
              port: port,
              timeout: probeTimeout,
              onFound: onFound,
            ),
          );
        }
      }
      await Future.wait(futures);
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _probeSingleEndpoint({
    required HttpClient client,
    required String host,
    required int port,
    required Duration timeout,
    required void Function(DiscoveredLanServer server) onFound,
  }) async {
    try {
      final uri = Uri(
        scheme: 'http',
        host: host,
        port: port,
        path: '/rest/ping.view',
        queryParameters: const {
          'f': 'json',
          'v': '1.16.1',
          'c': 'kikite-discovery',
        },
      );
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(timeout);
      if (res.statusCode < 200 || res.statusCode >= 500) {
        await res.drain<void>();
        return;
      }

      final body = await res
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return;
      final sub = decoded['subsonic-response'];
      if (sub is! Map<String, dynamic>) return;

      // Even an unauthenticated ping returns `subsonic-response` with
      // `type` / `serverVersion` (e.g. `onzoku`, `navidrome`, `gonic`).
      final serverType = (sub['type'] as String? ?? '').trim();
      final serverVersion = (sub['serverVersion'] as String? ?? '').trim();
      final isOnzoku = serverType.toLowerCase().contains('onzoku') ||
          port == 4100 && serverType.isEmpty && sub.containsKey('status');
      final displayName = serverType.isNotEmpty
          ? '${_capitalize(serverType)} ($host)'
          : (host == '127.0.0.1' ? 'Local Server' : host);

      onFound(
        DiscoveredLanServer(
          name: displayName,
          host: host,
          port: port,
          scheme: 'http',
          serviceType: 'lan-probe',
          isOnzoku: isOnzoku,
          serverVersion: serverVersion.isNotEmpty ? serverVersion : null,
          source: DiscoverySource.lanProbe,
        ),
      );
    } catch (_) {
      // Ignore unreachable ports / non-Subsonic services.
    }
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
