import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';

void main() {
  const server = ServerConfig(
    id: 'srv-1',
    name: 'Test Server',
    baseUrl: 'https://music.example.com',
    username: 'alice',
    authMode: AuthMode.token,
    credential: 'secret',
    customHeaders: {'X-Proxy-Auth': 'proxy-token'},
  );

  group('SubsonicClient TLS exception wrapping', () {
    test('wraps HandshakeException (TlsException) in ping as SubsonicException(isNetworkError: true)', () async {
      final client = SubsonicClient(
        server,
        httpClient: MockClient(
          (_) async => throw const HandshakeException('CERTIFICATE_VERIFY_FAILED'),
        ),
      );
      addTearDown(client.close);

      await expectLater(
        client.ping(),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 0)
              .having((e) => e.isNetworkError, 'isNetworkError', isTrue),
        ),
      );
    });

    test('wraps TlsException in uploadFile and finalizeUploadBatch as SubsonicException(isNetworkError: true)', () async {
      final client = SubsonicClient(
        server,
        httpClient: MockClient(
          (_) async => throw const TlsException('TLS handshake failed'),
        ),
      );
      addTearDown(client.close);

      await expectLater(
        client.uploadFile(filename: 'song.flac', bytes: [1, 2, 3]),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 0)
              .having((e) => e.isNetworkError, 'isNetworkError', isTrue),
        ),
      );

      await expectLater(
        client.finalizeUploadBatch(batchId: 'batch-1'),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 0)
              .having((e) => e.isNetworkError, 'isNetworkError', isTrue),
        ),
      );
    });

    test('wraps TlsException in fetchOnzokuInviteInfo as SubsonicException(isNetworkError: true)', () async {
      final mockClient = MockClient(
        (_) async => throw const HandshakeException('bad cert'),
      );
      await expectLater(
        SubsonicClient.fetchOnzokuInviteInfo(
          'https://music.example.com',
          'tok-1',
          httpClient: mockClient,
        ),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.code, 'code', 0)
              .having((e) => e.isNetworkError, 'isNetworkError', isTrue),
        ),
      );
    });
  });

  group('SubsonicClient uploadFile cancelClient header wrapping', () {
    test('wraps injected cancelClient with server customHeaders', () async {
      Map<String, String>? capturedHeaders;
      final cancelClient = MockClient((req) async {
        capturedHeaders = Map<String, String>.from(req.headers);
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'version': '1.16.1',
              'uploads': [
                {'filename': 'track.flac', 'status': 'ok'},
              ],
            },
          }),
          200,
        );
      });
      final client = SubsonicClient(
        server,
        httpClient: MockClient((_) async => throw StateError('should use cancelClient')),
      );
      addTearDown(client.close);

      await client.uploadFile(
        filename: 'track.flac',
        bytes: [1, 2, 3, 4],
        cancelClient: cancelClient,
      );
      expect(capturedHeaders?['X-Proxy-Auth'], 'proxy-token');
    });

    test('createCancellableHttpClient returns a client that can be closed cleanly', () {
      final client = SubsonicClient(server);
      addTearDown(client.close);
      final cancellable = client.createCancellableHttpClient();
      expect(cancellable, isA<http.Client>());
      cancellable.close();
    });
  });
}
