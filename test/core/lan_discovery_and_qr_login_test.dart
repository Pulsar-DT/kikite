import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/discovery/lan_discovery_service.dart';
import 'package:kikite/core/discovery/qr_login_payload.dart';

/// Helper to build synthetic DNS/mDNS response packets for testing.
class _DnsPacketBuilder {
  final BytesBuilder _buf = BytesBuilder(copy: false);
  final List<_RrSpec> _answers = [];

  void addPtr(String owner, String target, {int ttl = 120}) {
    _answers.add(_RrSpec(owner, DnsRecordType.ptr, ttl, _encodeName(target)));
  }

  void addSrv(
    String owner,
    String target,
    int port, {
    int priority = 0,
    int weight = 0,
    int ttl = 120,
  }) {
    final rdata = BytesBuilder(copy: false);
    _writeU16(rdata, priority);
    _writeU16(rdata, weight);
    _writeU16(rdata, port);
    rdata.add(_encodeName(target));
    _answers.add(_RrSpec(owner, DnsRecordType.srv, ttl, rdata.toBytes()));
  }

  void addTxt(String owner, List<String> entries, {int ttl = 120}) {
    final rdata = BytesBuilder(copy: false);
    for (final e in entries) {
      final bytes = utf8.encode(e);
      rdata.addByte(bytes.length);
      rdata.add(bytes);
    }
    _answers.add(_RrSpec(owner, DnsRecordType.txt, ttl, rdata.toBytes()));
  }

  void addA(String owner, List<int> octets, {int ttl = 120}) {
    _answers.add(
      _RrSpec(owner, DnsRecordType.a, ttl, Uint8List.fromList(octets)),
    );
  }

  void addAaaa(String owner, List<int> bytes16, {int ttl = 120}) {
    _answers.add(
      _RrSpec(owner, DnsRecordType.aaaa, ttl, Uint8List.fromList(bytes16)),
    );
  }

  Uint8List build({int txId = 0, int flags = 0x8400}) {
    _writeU16(_buf, txId);
    _writeU16(_buf, flags);
    _writeU16(_buf, 0); // QDCOUNT
    _writeU16(_buf, _answers.length); // ANCOUNT
    _writeU16(_buf, 0); // NSCOUNT
    _writeU16(_buf, 0); // ARCOUNT

    for (final rr in _answers) {
      _buf.add(_encodeName(rr.owner));
      _writeU16(_buf, rr.type);
      _writeU16(_buf, kDnsClassIn);
      _writeU32(_buf, rr.ttl);
      _writeU16(_buf, rr.rdata.length);
      _buf.add(rr.rdata);
    }
    return _buf.toBytes();
  }

  static Uint8List _encodeName(String name) {
    final out = BytesBuilder(copy: false);
    for (final label in name.split('.').where((l) => l.isNotEmpty)) {
      final bytes = utf8.encode(label);
      out.addByte(bytes.length);
      out.add(bytes);
    }
    out.addByte(0);
    return out.toBytes();
  }

  static void _writeU16(BytesBuilder b, int v) {
    b.addByte((v >> 8) & 0xFF);
    b.addByte(v & 0xFF);
  }

  static void _writeU32(BytesBuilder b, int v) {
    b.addByte((v >> 24) & 0xFF);
    b.addByte((v >> 16) & 0xFF);
    b.addByte((v >> 8) & 0xFF);
    b.addByte(v & 0xFF);
  }
}

class _RrSpec {
  const _RrSpec(this.owner, this.type, this.ttl, this.rdata);
  final String owner;
  final int type;
  final int ttl;
  final Uint8List rdata;
}

void main() {
  group('mDNS packet encoding & decoding', () {
    test('encodes PTR query for multiple service types with QU bit', () {
      final bytes = encodeMdnsPtrQuery(kMusicMdnsServiceTypes);
      final view = ByteData.sublistView(bytes);
      expect(view.getUint16(0), 0); // txId
      expect(view.getUint16(2), 0); // standard query flags
      expect(view.getUint16(4), kMusicMdnsServiceTypes.length); // QDCOUNT
      expect(view.getUint16(6), 0); // ANCOUNT

      // Verify first QNAME starts with `_onzoku`.
      final firstLen = bytes[12];
      expect(utf8.decode(bytes.sublist(13, 13 + firstLen)), '_onzoku');

      // Last two bytes are QCLASS with QU bit set (0x8001).
      expect(view.getUint16(bytes.length - 2), 0x8001);
      expect(view.getUint16(bytes.length - 4), DnsRecordType.ptr);
    });

    test('decodes PTR, SRV, TXT, A, and AAAA records', () {
      final builder = _DnsPacketBuilder()
        ..addPtr('_onzoku._tcp.local', 'Home Onzoku._onzoku._tcp.local')
        ..addSrv(
          'Home Onzoku._onzoku._tcp.local',
          'nas.local',
          4100,
        )
        ..addTxt(
          'Home Onzoku._onzoku._tcp.local',
          ['name=Living Room Onzoku', 'version=1.4.0', 'path=/music', 'tls=true'],
        )
        ..addA('nas.local', [192, 168, 1, 50])
        ..addAaaa('nas.local', [
          0xfe, 0x80, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
        ]);

      final packet = decodeMdnsPacket(builder.build());
      expect(packet, isNotNull);
      expect(packet!.isResponse, isTrue);
      expect(packet.records, hasLength(5));

      final resolver = MdnsServiceResolver();
      final servers = resolver.addPacket(packet);
      expect(servers, hasLength(1));

      final s = servers.single;
      expect(s.name, 'Living Room Onzoku');
      expect(s.host, '192.168.1.50');
      expect(s.port, 4100);
      expect(s.scheme, 'https');
      expect(s.path, '/music');
      expect(s.baseUrl, 'https://192.168.1.50:4100/music');
      expect(s.isOnzoku, isTrue);
      expect(s.serverVersion, '1.4.0');
      expect(s.source, DiscoverySource.mdns);
    });

    test('decodes DNS name compression pointers safely', () {
      // Craft a packet with a compressed PTR target pointing back to `_onzoku._tcp.local` at offset 12.
      final out = BytesBuilder(copy: false);
      void u16(int v) {
        out.addByte((v >> 8) & 0xFF);
        out.addByte(v & 0xFF);
      }

      void u32(int v) {
        out.addByte((v >> 24) & 0xFF);
        out.addByte((v >> 16) & 0xFF);
        out.addByte((v >> 8) & 0xFF);
        out.addByte(v & 0xFF);
      }

      // Header: 1 answer.
      u16(0);
      u16(0x8400);
      u16(0);
      u16(1);
      u16(0);
      u16(0);

      // Offset 12: owner `_onzoku._tcp.local`
      for (final label in ['_onzoku', '_tcp', 'local']) {
        final b = utf8.encode(label);
        out.addByte(b.length);
        out.add(b);
      }
      out.addByte(0);

      u16(DnsRecordType.ptr);
      u16(kDnsClassIn);
      u32(120);

      // RDATA: label `Studio` + compression pointer to offset 12 (0xC00C).
      final instLabel = utf8.encode('Studio');
      u16(1 + instLabel.length + 2);
      out.addByte(instLabel.length);
      out.add(instLabel);
      out.addByte(0xC0);
      out.addByte(12);

      final packet = decodeMdnsPacket(out.toBytes());
      expect(packet, isNotNull);
      expect(packet!.records, hasLength(1));
      final ptr = packet.records.single as MdnsPtrRecord;
      expect(ptr.name, '_onzoku._tcp.local');
      expect(ptr.domainName, 'Studio._onzoku._tcp.local');
    });

    test('handles cyclic compression pointers and truncated packets without crashing', () {
      // Truncated header.
      expect(decodeMdnsPacket(Uint8List(4)), isNull);

      // Cyclic pointer at offset 12 pointing to offset 12 (0xC00C).
      final cyclic = Uint8List.fromList([
        0, 0, 0x84, 0, 0, 0, 0, 1, 0, 0, 0, 0,
        0xC0, 0x0C,
        0, 12, 0, 1, 0, 0, 0, 120, 0, 2, 0xC0, 0x0C,
      ]);
      final packet = decodeMdnsPacket(cyclic);
      expect(packet, isNotNull);
      expect(packet!.records, isEmpty);
    });
  });

  group('MdnsServiceResolver filtering & deduplication', () {
    test('filters generic _http._tcp.local to music servers only', () {
      final builder = _DnsPacketBuilder()
        ..addPtr('_http._tcp.local', 'HP Printer._http._tcp.local')
        ..addSrv('HP Printer._http._tcp.local', 'printer.local', 80)
        ..addA('printer.local', [192, 168, 1, 20])
        ..addPtr('_http._tcp.local', 'Navidrome._http._tcp.local')
        ..addSrv('Navidrome._http._tcp.local', 'musicbox.local', 4533)
        ..addA('musicbox.local', [192, 168, 1, 21]);

      final resolver = MdnsServiceResolver();
      final servers = resolver.addPacket(decodeMdnsPacket(builder.build())!);

      expect(servers, hasLength(1));
      expect(servers.single.name, 'Navidrome');
      expect(servers.single.baseUrl, 'http://192.168.1.21:4533');
      expect(servers.single.isOnzoku, isFalse);
    });

    test('deduplicates same host:port across _subsonic and _onzoku preferring Onzoku', () {
      final p1 = _DnsPacketBuilder()
        ..addPtr('_subsonic._tcp.local', 'My Server._subsonic._tcp.local')
        ..addSrv('My Server._subsonic._tcp.local', 'box.local', 4100)
        ..addA('box.local', [10, 0, 0, 5]);
      final p2 = _DnsPacketBuilder()
        ..addPtr('_onzoku._tcp.local', 'My Onzoku._onzoku._tcp.local')
        ..addSrv('My Onzoku._onzoku._tcp.local', 'box.local', 4100);

      final resolver = MdnsServiceResolver();
      resolver.addPacket(decodeMdnsPacket(p1.build())!);
      final servers = resolver.addPacket(decodeMdnsPacket(p2.build())!);

      expect(servers, hasLength(1));
      expect(servers.single.isOnzoku, isTrue);
      expect(servers.single.name, 'My Onzoku');
    });

    test('removes service on TTL=0 goodbye packet', () {
      final announce = _DnsPacketBuilder()
        ..addPtr('_onzoku._tcp.local', 'Desk._onzoku._tcp.local')
        ..addSrv('Desk._onzoku._tcp.local', 'desk.local', 4100)
        ..addA('desk.local', [192, 168, 1, 9]);
      final goodbye = _DnsPacketBuilder()
        ..addPtr('_onzoku._tcp.local', 'Desk._onzoku._tcp.local', ttl: 0);

      final resolver = MdnsServiceResolver();
      expect(
        resolver.addPacket(decodeMdnsPacket(announce.build())!),
        hasLength(1),
      );
      expect(
        resolver.addPacket(decodeMdnsPacket(goodbye.build())!),
        isEmpty,
      );
    });

    test('DiscoveredLanServer formats default ports and IPv6 hosts cleanly', () {
      const http80 = DiscoveredLanServer(
        name: 'A',
        host: '192.168.1.2',
        port: 80,
        scheme: 'http',
      );
      const https443 = DiscoveredLanServer(
        name: 'B',
        host: 'music.local',
        port: 443,
        scheme: 'https',
        path: 'sub/',
      );
      const ipv6 = DiscoveredLanServer(
        name: 'C',
        host: 'fd00::1',
        port: 4100,
      );

      expect(http80.baseUrl, 'http://192.168.1.2');
      expect(https443.baseUrl, 'https://music.local/sub');
      expect(ipv6.baseUrl, 'http://[fd00::1]:4100');
    });
  });

  group('QR login payload parser', () {
    test('parses onzoku://login?... query link', () {
      final result = parseQrLoginPayload(
        'onzoku://login?url=https%3A%2F%2Fmusic.example.com&name=Home&username=rain&apiKey=ozk_secret123&localUrl=http%3A%2F%2F192.168.1.50%3A4100',
      );
      expect(result, isA<QrServerCredentialsPayload>());
      final creds = result as QrServerCredentialsPayload;
      expect(creds.url, 'https://music.example.com');
      expect(creds.name, 'Home');
      expect(creds.username, 'rain');
      expect(creds.apiKey, 'ozk_secret123');
      expect(creds.hasApiKey, isTrue);
      expect(creds.localUrl, 'http://192.168.1.50:4100');
    });

    test('parses kikite://add-server?... link', () {
      final result = parseQrLoginPayload(
        'kikite://add-server?url=http%3A%2F%2F10.0.0.5%3A4100&user=alex&apiKey=tok_abc',
      );
      expect(result, isA<QrServerCredentialsPayload>());
      final creds = result as QrServerCredentialsPayload;
      expect(creds.url, 'http://10.0.0.5:4100');
      expect(creds.username, 'alex');
      expect(creds.apiKey, 'tok_abc');
    });

    test('parses JSON {url, username, apiKey} and password payloads', () {
      final apiKeyRes = parseQrLoginPayload(
        '{"url":"https://audio.example.org","name":"Studio","username":"rain","apiKey":"ozk_999"}',
      );
      expect(apiKeyRes, isA<QrServerCredentialsPayload>());
      final c1 = apiKeyRes as QrServerCredentialsPayload;
      expect(c1.url, 'https://audio.example.org');
      expect(c1.name, 'Studio');
      expect(c1.username, 'rain');
      expect(c1.apiKey, 'ozk_999');

      final pwRes = parseQrLoginPayload(
        '{"server":"http://192.168.1.10:4533","user":"dj","password":"s3cret","local_url":"http://192.168.1.10:4533"}',
      );
      expect(pwRes, isA<QrServerCredentialsPayload>());
      final c2 = pwRes as QrServerCredentialsPayload;
      expect(c2.url, 'http://192.168.1.10:4533');
      expect(c2.username, 'dj');
      expect(c2.password, 's3cret');
      expect(c2.hasPassword, isTrue);
      expect(c2.localUrl, 'http://192.168.1.10:4533');
    });

    test('parses pairing and invite URLs', () {
      final pairHttp = parseQrLoginPayload(
        'https://music.example.com/pair/ABCD-1234',
      );
      expect(pairHttp, isA<QrPairingPayload>());
      final p1 = pairHttp as QrPairingPayload;
      expect(p1.code, 'ABCD-1234');
      expect(p1.route, '/pair/ABCD-1234');
      expect(p1.serverUrl, 'https://music.example.com');

      final pairScheme = parseQrLoginPayload('onzoku://pair/WXYZ-9999');
      expect(pairScheme, isA<QrPairingPayload>());
      expect((pairScheme as QrPairingPayload).code, 'WXYZ-9999');

      final inviteHttp = parseQrLoginPayload(
        'https://music.example.com/invite/inv_token_42',
      );
      expect(inviteHttp, isA<QrInvitePayload>());
      final inv = inviteHttp as QrInvitePayload;
      expect(inv.token, 'inv_token_42');
      expect(inv.serverUrl, 'https://music.example.com');
      expect(inv.route, startsWith('/invite/inv_token_42'));
    });

    test('parses direct http(s):// server URL', () {
      final res = parseQrLoginPayload('http://192.168.1.50:4100');
      expect(res, isA<QrServerCredentialsPayload>());
      final creds = res as QrServerCredentialsPayload;
      expect(creds.url, 'http://192.168.1.50:4100');
      expect(creds.name, '192.168.1.50');
      expect(creds.hasApiKey, isFalse);
    });

    test('rejects malicious, non-http(s), credential-bearing, and malformed payloads', () {
      const invalidPayloads = [
        '',
        '   ',
        'not a url',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'data:text/html,<script>alert(1)</script>',
        'ftp://files.example.com:21',
        'intent://scan/#Intent;end',
        'https://admin:secret@evil.example.com',
        'onzoku://login?url=javascript:alert(1)&apiKey=tok',
        'onzoku://login?url=file:///etc/passwd',
        'onzoku://login?url=https://user:pass@evil.example.com',
        'onzoku://login?url=https://ok.example.com&localUrl=javascript:void(0)',
        'onzoku://login?apiKey=missing_url',
        '{"url": "javascript:alert(1)", "apiKey": "x"}',
        '{"url": "ftp://example.com"}',
        '{"url": "https://user:pass@example.com"}',
        '{"url": "https://ok.example.com", "localUrl": "file:///etc/hosts"}',
        '{"username": "no_url"}',
        '{not valid json',
        'https://music.example.com\nEvil: header',
      ];

      for (final raw in invalidPayloads) {
        expect(
          () => parseQrLoginPayload(raw),
          throwsA(isA<QrLoginParseException>()),
          reason: 'Expected rejection for payload: $raw',
        );
        expect(tryParseQrLoginPayload(raw), isNull);
      }
    });
  });
}
