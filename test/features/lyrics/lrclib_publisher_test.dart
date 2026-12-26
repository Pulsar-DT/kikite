import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/features/lyrics/lrclib_publisher.dart';
import 'package:kikite/features/lyrics/lyrics_export.dart';

LyricsExportPayload _payload({
  String synced = '[00:01.00] hello',
  String plain = 'hello',
  String yaml = '',
}) => LyricsExportPayload(
  trackId: 't1',
  trackTitle: 'Track',
  artistName: 'Artist',
  albumName: 'Album',
  durationSeconds: 120,
  plainLyrics: plain,
  syncedLyrics: synced,
  taggedLrc: '',
  lyricsfileYaml: yaml,
  hasLineSync: synced.isNotEmpty,
  hasWordSync: yaml.isNotEmpty,
);

void main() {
  test('publish solves challenge and submits synced lyrics', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/request-challenge') {
        return http.Response(
          jsonEncode({'prefix': 'abc', 'target': 'F' * 64}),
          200,
        );
      }
      expect(request.headers['X-Publish-Token'], startsWith('abc:'));
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['trackName'], 'Track');
      expect(body['syncedLyrics'], '[00:01.00] hello');
      expect(body.containsKey('lyricsfile'), isFalse);
      return http.Response('', 201);
    });
    final publisher = LrclibPublisher(client: client);
    expect(await publisher.publish(_payload()), 'Published to LRCLIB.');
    expect(requests.length, 2);
  });

  test('publish prefers lyricsfile when word sync exists', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/request-challenge') {
        return http.Response(
          jsonEncode({'prefix': 'abc', 'target': 'F' * 64}),
          200,
        );
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['lyricsfile'], isNotNull);
      expect(body.containsKey('syncedLyrics'), isFalse);
      return http.Response('', 201);
    });
    await LrclibPublisher(client: client).publish(
      _payload(synced: '', yaml: 'version: "1.0"'),
    );
  });

  test('publish surfaces server error message', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/request-challenge') {
        return http.Response(
          jsonEncode({'prefix': 'abc', 'target': 'F' * 64}),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'name': 'IncorrectPublishTokenError',
          'message': 'The provided publish token is incorrect',
          'statusCode': 400,
        }),
        400,
      );
    });
    await expectLater(
      LrclibPublisher(client: client).publish(_payload()),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('IncorrectPublishTokenError'),
        ),
      ),
    );
  });

  test('publish rejects empty lyrics', () async {
    final client = MockClient((_) async => http.Response('', 201));
    await expectLater(
      LrclibPublisher(client: client).publish(_payload(synced: '', plain: '')),
      throwsA(isA<Exception>()),
    );
  });

  group('solveLrclibPow validation & limits', () {
    test('rejects targets that are not 64 hex chars or are all zeros', () {
      final invalidTargets = [
        '',
        'abcd',
        'F' * 63,
        'F' * 65,
        'F' * 128,
        'G' * 64,
        '0' * 64,
      ];
      for (final target in invalidTargets) {
        expect(
          () => solveLrclibPow(
            prefix: 'abc',
            target: target,
            invalidTargetMessage: 'invalid target',
          ),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('invalid target'),
            ),
          ),
          reason: 'Target "$target" must be rejected',
        );
      }
    });

    test('throws clear exception when maxIterations cap is exceeded', () {
      // Near-impossible target (only last bit set) with tiny iteration cap
      final hardTarget = '${'0' * 63}1';
      expect(
        () => solveLrclibPow(
          prefix: 'abc',
          target: hardTarget,
          invalidTargetMessage: 'invalid target',
          maxIterations: 10,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('exceeded 10 iterations'),
          ),
        ),
      );
    });

    test('throws clear exception when maxDuration cap is exceeded', () {
      final hardTarget = '${'0' * 63}1';
      expect(
        () => solveLrclibPow(
          prefix: 'abc',
          target: hardTarget,
          invalidTargetMessage: 'invalid target',
          maxIterations: 1000000,
          maxDuration: Duration.zero,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('timed out'),
          ),
        ),
      );
    });
  });
}