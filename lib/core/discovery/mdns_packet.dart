/// Pure-Dart RFC 1035 / RFC 6762 mDNS packet encoder, decoder, and service
/// record resolver for discovering Onzoku and OpenSubsonic servers on LAN.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'lan_discovery_models.dart';

/// Standard mDNS multicast IPv4 address (`224.0.0.251`).
const String kMdnsMulticastIpv4 = '224.0.0.251';

/// Standard mDNS UDP port (`5353`).
const int kMdnsPort = 5353;

/// mDNS service types queried for Onzoku & OpenSubsonic servers.
const List<String> kMusicMdnsServiceTypes = [
  '_onzoku._tcp.local',
  '_subsonic._tcp.local',
  '_http._tcp.local',
];

/// DNS resource record types used in mDNS service discovery.
abstract final class DnsRecordType {
  static const int a = 1;
  static const int ptr = 12;
  static const int txt = 16;
  static const int aaaa = 28;
  static const int srv = 33;
}

/// DNS class IN.
const int kDnsClassIn = 1;

/// Unicast-response bit (RFC 6762 §5.4) for mDNS questions.
const int kMdnsUnicastResponseBit = 0x8000;

/// Parsed DNS/mDNS resource record.
sealed class MdnsResourceRecord {
  const MdnsResourceRecord({
    required this.name,
    required this.type,
    required this.ttl,
  });

  /// Owner domain name (lowercased, without trailing dot).
  final String name;

  /// DNS RR type code.
  final int type;

  /// Time-to-live in seconds.
  final int ttl;
}

class MdnsPtrRecord extends MdnsResourceRecord {
  const MdnsPtrRecord({
    required super.name,
    required super.ttl,
    required this.domainName,
  }) : super(type: DnsRecordType.ptr);

  /// Target service instance name (preserving original casing for display).
  final String domainName;
}

class MdnsSrvRecord extends MdnsResourceRecord {
  const MdnsSrvRecord({
    required super.name,
    required super.ttl,
    required this.priority,
    required this.weight,
    required this.port,
    required this.target,
  }) : super(type: DnsRecordType.srv);

  final int priority;
  final int weight;
  final int port;

  /// Target hostname (lowercased, without trailing dot).
  final String target;
}

class MdnsTxtRecord extends MdnsResourceRecord {
  const MdnsTxtRecord({
    required super.name,
    required super.ttl,
    required this.entries,
  }) : super(type: DnsRecordType.txt);

  final Map<String, String> entries;
}

class MdnsARecord extends MdnsResourceRecord {
  const MdnsARecord({
    required super.name,
    required super.ttl,
    required this.address,
  }) : super(type: DnsRecordType.a);

  /// Dotted IPv4 address (e.g. `192.168.1.50`).
  final String address;
}

class MdnsAaaaRecord extends MdnsResourceRecord {
  const MdnsAaaaRecord({
    required super.name,
    required super.ttl,
    required this.address,
  }) : super(type: DnsRecordType.aaaa);

  /// Formatted IPv6 address.
  final String address;
}

/// Parsed mDNS packet.
class MdnsPacket {
  const MdnsPacket({
    required this.transactionId,
    required this.flags,
    required this.records,
  });

  final int transactionId;
  final int flags;
  final List<MdnsResourceRecord> records;

  /// True when the QR bit (bit 15) indicates a DNS response.
  bool get isResponse => (flags & 0x8000) != 0;
}

/// Encodes an mDNS PTR query packet for one or more [serviceTypes].
Uint8List encodeMdnsPtrQuery(
  List<String> serviceTypes, {
  bool unicastResponse = true,
  int transactionId = 0,
}) {
  final out = BytesBuilder(copy: false);

  void writeUint16(int v) {
    out.addByte((v >> 8) & 0xFF);
    out.addByte(v & 0xFF);
  }

  // 12-byte DNS header: ID, Flags (0 = standard query), QDCOUNT, AN, NS, AR.
  writeUint16(transactionId);
  writeUint16(0);
  writeUint16(serviceTypes.length);
  writeUint16(0);
  writeUint16(0);
  writeUint16(0);

  final qclass = unicastResponse
      ? (kDnsClassIn | kMdnsUnicastResponseBit)
      : kDnsClassIn;

  for (final rawService in serviceTypes) {
    final labels = rawService
        .split('.')
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    for (final label in labels) {
      final bytes = utf8.encode(label);
      if (bytes.length > 63) {
        throw ArgumentError.value(
          rawService,
          'serviceTypes',
          'DNS label exceeds 63 bytes',
        );
      }
      out.addByte(bytes.length);
      out.add(bytes);
    }
    out.addByte(0); // Root label terminator.
    writeUint16(DnsRecordType.ptr);
    writeUint16(qclass);
  }

  return out.toBytes();
}

/// Decodes a raw DNS/mDNS UDP datagram into an [MdnsPacket].
///
/// Returns `null` if the packet is truncated or structurally invalid.
MdnsPacket? decodeMdnsPacket(Uint8List data) {
  if (data.length < 12) return null;
  final view = ByteData.sublistView(data);
  final txId = view.getUint16(0);
  final flags = view.getUint16(2);
  final qdCount = view.getUint16(4);
  final anCount = view.getUint16(6);
  final nsCount = view.getUint16(8);
  final arCount = view.getUint16(10);

  var offset = 12;

  // Skip questions.
  for (var i = 0; i < qdCount; i++) {
    final nameResult = _readDnsName(data, offset);
    if (nameResult == null) return null;
    offset = nameResult.nextOffset + 4; // QTYPE (2) + QCLASS (2)
    if (offset > data.length) return null;
  }

  final totalRecords = anCount + nsCount + arCount;
  // Guard against absurdly large counts in malformed packets.
  if (totalRecords > 512) return null;

  final records = <MdnsResourceRecord>[];
  for (var i = 0; i < totalRecords; i++) {
    if (offset >= data.length) break;
    final nameResult = _readDnsName(data, offset);
    if (nameResult == null) break;
    offset = nameResult.nextOffset;
    if (offset + 10 > data.length) break;

    final rrType = view.getUint16(offset);
    // final rrClass = view.getUint16(offset + 2);
    final ttl = view.getUint32(offset + 4);
    final rdLength = view.getUint16(offset + 8);
    offset += 10;

    if (offset + rdLength > data.length) break;
    final rdataStart = offset;
    offset += rdLength;

    final ownerLower = nameResult.name.toLowerCase();
    switch (rrType) {
      case DnsRecordType.ptr:
        final ptrTarget = _readDnsName(data, rdataStart);
        if (ptrTarget != null && ptrTarget.name.isNotEmpty) {
          records.add(
            MdnsPtrRecord(
              name: ownerLower,
              ttl: ttl,
              domainName: ptrTarget.name,
            ),
          );
        }
      case DnsRecordType.srv:
        if (rdLength >= 6) {
          final priority = view.getUint16(rdataStart);
          final weight = view.getUint16(rdataStart + 2);
          final port = view.getUint16(rdataStart + 4);
          final target = _readDnsName(data, rdataStart + 6);
          if (target != null && target.name.isNotEmpty && port > 0) {
            records.add(
              MdnsSrvRecord(
                name: ownerLower,
                ttl: ttl,
                priority: priority,
                weight: weight,
                port: port,
                target: target.name.toLowerCase(),
              ),
            );
          }
        }
      case DnsRecordType.txt:
        final entries = _parseTxtRdata(data, rdataStart, rdLength);
        records.add(
          MdnsTxtRecord(name: ownerLower, ttl: ttl, entries: entries),
        );
      case DnsRecordType.a:
        if (rdLength == 4) {
          final ip =
              '${data[rdataStart]}.${data[rdataStart + 1]}.${data[rdataStart + 2]}.${data[rdataStart + 3]}';
          records.add(MdnsARecord(name: ownerLower, ttl: ttl, address: ip));
        }
      case DnsRecordType.aaaa:
        if (rdLength == 16) {
          final groups = <String>[];
          for (var g = 0; g < 16; g += 2) {
            final word = view.getUint16(rdataStart + g);
            groups.add(word.toRadixString(16));
          }
          records.add(
            MdnsAaaaRecord(
              name: ownerLower,
              ttl: ttl,
              address: groups.join(':'),
            ),
          );
        }
    }
  }

  return MdnsPacket(transactionId: txId, flags: flags, records: records);
}

class _DnsNameResult {
  const _DnsNameResult(this.name, this.nextOffset);
  final String name;
  final int nextOffset;
}

_DnsNameResult? _readDnsName(Uint8List data, int startOffset) {
  final labels = <String>[];
  var offset = startOffset;
  var nextOffset = startOffset;
  var jumped = false;
  var hops = 0;
  const maxHops = 16;
  const maxLabels = 64;

  while (offset < data.length) {
    final len = data[offset];
    if (len == 0) {
      if (!jumped) nextOffset = offset + 1;
      return _DnsNameResult(labels.join('.'), nextOffset);
    }

    // Compression pointer: top two bits are 11 (0xC0).
    if ((len & 0xC0) == 0xC0) {
      if (offset + 1 >= data.length) return null;
      final pointer = ((len & 0x3F) << 8) | data[offset + 1];
      if (pointer >= data.length) return null;
      if (!jumped) {
        nextOffset = offset + 2;
        jumped = true;
      }
      offset = pointer;
      hops++;
      if (hops > maxHops) return null; // Cycle protection.
      continue;
    }

    // Reserved/invalid label type bits.
    if ((len & 0xC0) != 0) return null;

    offset++;
    if (offset + len > data.length) return null;
    labels.add(utf8.decode(data.sublist(offset, offset + len), allowMalformed: true));
    offset += len;
    if (labels.length > maxLabels) return null;
  }

  return null;
}

Map<String, String> _parseTxtRdata(Uint8List data, int start, int length) {
  final result = <String, String>{};
  final end = start + length;
  var pos = start;
  while (pos < end) {
    final segLen = data[pos++];
    if (pos + segLen > end) break;
    if (segLen == 0) continue;
    final entry = utf8.decode(
      data.sublist(pos, pos + segLen),
      allowMalformed: true,
    );
    pos += segLen;
    final eqIdx = entry.indexOf('=');
    if (eqIdx <= 0) {
      result[entry.toLowerCase()] = 'true';
    } else {
      final key = entry.substring(0, eqIdx).trim().toLowerCase();
      final val = entry.substring(eqIdx + 1).trim();
      if (key.isNotEmpty) {
        result[key] = val;
      }
    }
  }
  return result;
}

/// Accumulates mDNS PTR/SRV/TXT/A/AAAA records across packets and resolves
/// complete [DiscoveredLanServer] entries.
class MdnsServiceResolver {
  // serviceType (lower) -> set of instance full names (original casing).
  final Map<String, Map<String, String>> _ptrByService = {};

  // instance name (lower) -> SRV record.
  final Map<String, MdnsSrvRecord> _srvByInstance = {};

  // instance name (lower) -> merged TXT key-values.
  final Map<String, Map<String, String>> _txtByInstance = {};

  // hostname (lower) -> IPv4 address.
  final Map<String, String> _ipv4ByHost = {};

  // hostname (lower) -> IPv6 address (fallback if no IPv4).
  final Map<String, String> _ipv6ByHost = {};

  /// Feeds all records from a parsed [packet] and returns all currently
  /// resolvable music servers.
  List<DiscoveredLanServer> addPacket(MdnsPacket packet) {
    for (final rec in packet.records) {
      addRecord(rec);
    }
    return resolveServers();
  }

  /// Feeds a single [MdnsResourceRecord].
  void addRecord(MdnsResourceRecord record) {
    switch (record) {
      case MdnsPtrRecord():
        if (record.ttl == 0) {
          _ptrByService[record.name]?.remove(record.domainName.toLowerCase());
        } else {
          final map = _ptrByService.putIfAbsent(record.name, () => {});
          map[record.domainName.toLowerCase()] = record.domainName;
        }
      case MdnsSrvRecord():
        if (record.ttl == 0) {
          _srvByInstance.remove(record.name);
        } else {
          _srvByInstance[record.name] = record;
        }
      case MdnsTxtRecord():
        if (record.ttl == 0) {
          _txtByInstance.remove(record.name);
        } else {
          final existing = _txtByInstance.putIfAbsent(record.name, () => {});
          existing.addAll(record.entries);
        }
      case MdnsARecord():
        if (record.ttl == 0) {
          _ipv4ByHost.remove(record.name);
        } else {
          _ipv4ByHost[record.name] = record.address;
        }
      case MdnsAaaaRecord():
        if (record.ttl == 0) {
          _ipv6ByHost.remove(record.name);
        } else {
          _ipv6ByHost[record.name] = record.address;
        }
    }
  }

  /// Resolves all accumulated records into deduplicated [DiscoveredLanServer]s.
  List<DiscoveredLanServer> resolveServers() {
    final byDedupe = <String, DiscoveredLanServer>{};

    // Prefer explicit music service types before generic _http._tcp.local.
    const orderedTypes = [
      '_onzoku._tcp.local',
      '_subsonic._tcp.local',
      '_http._tcp.local',
    ];

    for (final serviceType in orderedTypes) {
      final instances = _ptrByService[serviceType];
      if (instances == null || instances.isEmpty) continue;

      for (final entry in instances.entries) {
        final instanceLower = entry.key;
        final instanceDisplay = entry.value;
        final srv = _srvByInstance[instanceLower];
        if (srv == null) continue;

        final txt = _txtByInstance[instanceLower] ?? const <String, String>{};

        // For generic _http._tcp.local, only surface services that identify
        // themselves as Onzoku or OpenSubsonic/Subsonic/Navidrome/Gonic.
        if (serviceType == '_http._tcp.local' &&
            !_looksLikeMusicHttpService(instanceDisplay, txt)) {
          continue;
        }

        final resolvedHost =
            _ipv4ByHost[srv.target] ?? _ipv6ByHost[srv.target] ?? srv.target;
        if (resolvedHost.isEmpty) continue;

        final isOnzoku = serviceType == '_onzoku._tcp.local' ||
            _txtIndicatesOnzoku(instanceDisplay, txt);
        final scheme = _resolveScheme(txt, srv.port);
        final path = txt['path'] ?? txt['basepath'] ?? txt['base_path'] ?? '';
        final displayName = _resolveDisplayName(
          instanceDisplay,
          serviceType,
          txt,
        );
        final version = txt['version'] ?? txt['ver'];

        final candidate = DiscoveredLanServer(
          name: displayName,
          host: resolvedHost,
          port: srv.port,
          scheme: scheme,
          path: path,
          serviceType: serviceType,
          isOnzoku: isOnzoku,
          serverVersion: (version != null && version.isNotEmpty)
              ? version
              : null,
          source: DiscoverySource.mdns,
          txt: Map.unmodifiable(txt),
        );

        final existing = byDedupe[candidate.dedupeKey];
        if (existing == null ||
            (!existing.isOnzoku && candidate.isOnzoku)) {
          byDedupe[candidate.dedupeKey] = candidate;
        }
      }
    }

    return byDedupe.values.toList(growable: false);
  }

  static bool _looksLikeMusicHttpService(
    String instanceName,
    Map<String, String> txt,
  ) {
    final hay = [
      instanceName,
      txt['type'] ?? '',
      txt['server'] ?? '',
      txt['app'] ?? '',
      txt['service'] ?? '',
      txt['product'] ?? '',
      txt['onzoku'] ?? '',
      txt['subsonic'] ?? '',
    ].join(' ').toLowerCase();

    return hay.contains('onzoku') ||
        hay.contains('subsonic') ||
        hay.contains('opensubsonic') ||
        hay.contains('navidrome') ||
        hay.contains('gonic') ||
        txt['onzoku'] == 'true' ||
        txt['onzoku'] == '1' ||
        txt['subsonic'] == 'true' ||
        txt['subsonic'] == '1';
  }

  static bool _txtIndicatesOnzoku(
    String instanceName,
    Map<String, String> txt,
  ) {
    if (txt['onzoku'] == 'true' || txt['onzoku'] == '1') return true;
    final combined = [
      instanceName,
      txt['type'] ?? '',
      txt['server'] ?? '',
      txt['app'] ?? '',
      txt['product'] ?? '',
    ].join(' ').toLowerCase();
    return combined.contains('onzoku');
  }

  static String _resolveScheme(Map<String, String> txt, int port) {
    final explicit = (txt['scheme'] ?? txt['proto'] ?? '').toLowerCase();
    if (explicit == 'https' || explicit == 'http') return explicit;
    final tls = (txt['tls'] ?? txt['https'] ?? txt['ssl'] ?? '').toLowerCase();
    if (tls == 'true' || tls == '1' || tls == 'yes') return 'https';
    if (port == 443) return 'https';
    return 'http';
  }

  static String _resolveDisplayName(
    String instanceDisplay,
    String serviceType,
    Map<String, String> txt,
  ) {
    final fromTxt = (txt['name'] ?? txt['title'] ?? '').trim();
    if (fromTxt.isNotEmpty) return fromTxt;

    final suffix = '.$serviceType';
    if (instanceDisplay.toLowerCase().endsWith(suffix)) {
      final stripped = instanceDisplay
          .substring(0, instanceDisplay.length - suffix.length)
          .trim();
      if (stripped.isNotEmpty) return stripped;
    }
    return instanceDisplay;
  }
}
