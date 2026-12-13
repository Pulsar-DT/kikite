import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/logging/app_logger.dart';
import 'package:kikite/core/routing/deep_link.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';
import 'package:kikite/features/upload/upload_sheet.dart';

void main() {
  group('kikite://session/<CODE> deep links', () {
    test('parses kikite:// and onzoku:// session links with optional server', () {
      final a = parseDeepLinkUri(Uri.parse('kikite://session/k7m9p2'));
      expect(a, isA<JoinSessionDeepLink>());
      final joinA = a! as JoinSessionDeepLink;
      expect(joinA.code, 'K7M9P2');
      expect(joinA.server, isNull);

      final b = parseDeepLinkUri(
        Uri.parse(
          'onzoku://session/ab12cd?server=https%3A%2F%2Fmusic.example.com',
        ),
      );
      expect(b, isA<JoinSessionDeepLink>());
      final joinB = b! as JoinSessionDeepLink;
      expect(joinB.code, 'AB12CD');
      expect(joinB.server, 'https://music.example.com');

      final c = parseDeepLinkUri(
        Uri.parse('kikitedev://session?code=xy98zw'),
      );
      expect(c, isA<JoinSessionDeepLink>());
      expect((c! as JoinSessionDeepLink).code, 'XY98ZW');
    });

    test('rejects missing/invalid session codes and unsafe server URLs', () {
      expect(parseDeepLinkUri(Uri.parse('kikite://session/')), isNull);
      expect(parseDeepLinkUri(Uri.parse('kikite://session/..')), isNull);
      expect(parseDeepLinkUri(Uri.parse('kikite://session/ab')), isNull);

      final withBadServer = parseDeepLinkUri(
        Uri.parse('kikite://session/K7M9P2?server=javascript:alert(1)'),
      );
      expect(withBadServer, isA<JoinSessionDeepLink>());
      expect((withBadServer! as JoinSessionDeepLink).server, isNull);
    });

    test('buildKikiteSessionDeepLinkUri round-trips cleanly', () {
      final simple = buildKikiteSessionDeepLinkUri('k7m9p2');
      expect(simple.toString(), 'kikite://session/K7M9P2');
      final parsedSimple = parseDeepLinkUri(simple)! as JoinSessionDeepLink;
      expect(parsedSimple.code, 'K7M9P2');
      expect(parsedSimple.server, isNull);

      final withSrv = buildKikiteSessionDeepLinkUri(
        'k7m9p2',
        serverUrl: 'https://onzoku.example.com',
      );
      final parsedWithSrv = parseDeepLinkUri(withSrv)! as JoinSessionDeepLink;
      expect(parsedWithSrv.code, 'K7M9P2');
      expect(parsedWithSrv.server, 'https://onzoku.example.com');
    });
  });

  group('kikite://add-server with apiKey & username', () {
    test('parses apiKey and user query parameters and builds AuthMode.apiKey prefill', () {
      final uri = buildKikiteAddServerDeepLinkUri(
        url: 'https://music.example.com',
        name: 'Home Onzoku',
        apiKey: 'ozk_secret_12345',
        username: 'alice',
      );
      expect(uri.scheme, 'kikite');
      expect(uri.host, 'add-server');

      final action = parseDeepLinkUri(uri);
      expect(action, isA<AddServerDeepLink>());
      final add = action! as AddServerDeepLink;
      expect(add.url, 'https://music.example.com');
      expect(add.name, 'Home Onzoku');
      expect(add.apiKey, 'ozk_secret_12345');
      expect(add.username, 'alice');
      expect(add.hasApiKey, isTrue);

      final prefill = serverPrefillFromDeepLink(add);
      expect(prefill.baseUrl, 'https://music.example.com');
      expect(prefill.name, 'Home Onzoku');
      expect(prefill.authMode, AuthMode.apiKey);
      expect(prefill.credential, 'ozk_secret_12345');
      expect(prefill.username, 'alice');

      // Ensure apiKey is always redacted in diagnostic logs.
      final redacted = AppLogger.redactUri(uri);
      expect(redacted, isNot(contains('ozk_secret_12345')));
      expect(redacted, contains('REDACTED'));
    });

    test('parses add-server without apiKey as AuthMode.token', () {
      final action = parseDeepLinkUri(
        Uri.parse(
          'kikite://add-server?url=https%3A%2F%2Fmusic.example.com&name=Home&user=bob',
        ),
      );
      expect(action, isA<AddServerDeepLink>());
      final add = action! as AddServerDeepLink;
      expect(add.hasApiKey, isFalse);
      expect(add.apiKey, isNull);
      expect(add.username, 'bob');

      final prefill = serverPrefillFromDeepLink(add);
      expect(prefill.authMode, AuthMode.token);
      expect(prefill.credential, isEmpty);
      expect(prefill.username, 'bob');
    });
  });

  group('SessionGuestAccess & SharedSession model', () {
    test('parses guestAccess wire values and defaults to listenOnly', () {
      expect(SessionGuestAccess.fromWire(''), SessionGuestAccess.listenOnly);
      expect(
        SessionGuestAccess.fromWire('listen_only'),
        SessionGuestAccess.listenOnly,
      );
      expect(
        SessionGuestAccess.fromWire('listen'),
        SessionGuestAccess.listenOnly,
      );
      expect(
        SessionGuestAccess.fromWire('control'),
        SessionGuestAccess.control,
      );
      expect(
        SessionGuestAccess.fromWire('full_queue'),
        SessionGuestAccess.fullQueue,
      );
      expect(
        SessionGuestAccess.fromWire('full'),
        SessionGuestAccess.fullQueue,
      );

      final sess = SharedSession.fromJson(const {
        'id': 's1',
        'name': 'Living Room',
        'ownerUsername': 'alice',
        'joinCode': 'K7M9P2',
        'allowOthers': true,
        'guestAccess': 'full_queue',
      });
      expect(sess.guestAccess, SessionGuestAccess.fullQueue);
      expect(
        sess.copyWith(guestAccess: SessionGuestAccess.control).guestAccess,
        SessionGuestAccess.control,
      );
    });
  });

  group('Share-to-server import filename & stream URI helpers', () {
    test('formats <trackNumber> - <artist> - <title>.<suffix> and sanitizes characters', () {
      expect(
        buildShareUploadFilename(
          const Track(
            id: 't1',
            title: 'Paranoid / Android?',
            artist: 'Radio:head',
            track: 2,
            suffix: 'flac',
          ),
          const {},
        ),
        '02 - Radio_head - Paranoid _ Android_.flac',
      );

      expect(
        buildShareUploadFilename(
          const Track(
            id: 't2',
            title: 'Midnight',
            artist: 'M83',
            suffix: '.mp3',
          ),
          const {},
        ),
        'M83 - Midnight.mp3',
      );

      expect(
        buildShareUploadFilename(
          const Track(id: 't3', title: 'Untitled', track: 11),
          const {'content-type': 'audio/ogg'},
        ),
        '11 - Untitled.ogg',
      );
    });

    test('buildPublicShareStreamUri constructs shareStream.view URL with optional password', () {
      final uri = buildPublicShareStreamUri(
        'https://remote.example.com',
        'sh-42',
        'tr-9',
        password: 'secret',
      );
      expect(uri, isNotNull);
      expect(uri!.path, '/rest/shareStream.view');
      expect(uri.queryParameters['shareId'], 'sh-42');
      expect(uri.queryParameters['id'], 'tr-9');
      expect(uri.queryParameters['pass'], 'secret');
    });
  });
}
