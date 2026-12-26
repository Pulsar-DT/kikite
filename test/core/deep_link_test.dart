import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/routing/deep_link.dart';

void main() {
  group('parseDeepLinkUri', () {
    test('routes kikite://, kikitedev://, and onzoku:// links', () {
      expect(
        (parseDeepLinkUri(Uri.parse('kikite://album/al-42'))!
                as NavigateRouteDeepLink)
            .route,
        '/album/al-42',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('kikitedev://artist/ar-9'))!
                as NavigateRouteDeepLink)
            .route,
        '/artist/ar-9',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('kikite://playlist/pl-7'))!
                as NavigateRouteDeepLink)
            .route,
        '/playlist/pl-7',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('kikite://search?q=mariah+carey'))!
                as NavigateRouteDeepLink)
            .route,
        '/search?q=mariah+carey',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('kikite://library?tab=artists'))!
                as NavigateRouteDeepLink)
            .route,
        '/library?tab=artists',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('kikite://downloads'))!
                as NavigateRouteDeepLink)
            .route,
        '/downloads',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('kikite://settings'))!
                as NavigateRouteDeepLink)
            .route,
        '/settings',
      );
      expect(
        (parseDeepLinkUri(Uri.parse('onzoku://album/al-99'))!
                as NavigateRouteDeepLink)
            .route,
        '/album/al-99',
      );
      expect(
        parseDeepLinkUri(Uri.parse('dino://album/legacy-1')),
        isNull,
      );
    });

    test('parses web ?deeplink= wrapper and buildKikiteDeepLinkUri round-trip', () {
      final wrapped = Uri.parse(
        'https://music.example.com/?deeplink=kikite%3A%2F%2Falbum%2Fal-9',
      );
      expect(
        (parseDeepLinkUri(wrapped)! as NavigateRouteDeepLink).route,
        '/album/al-9',
      );
      expect(
        buildKikiteDeepLinkUri('/album/al-9').toString(),
        'kikite://album/al-9',
      );
      expect(
        buildKikiteDeepLinkUri('/downloads', dev: true).toString(),
        'kikitedev://downloads',
      );
    });

    test('parses add-server deep links into prefill payload', () {
      final action = parseDeepLinkUri(
        Uri.parse(
          'kikite://add-server?url=https%3A%2F%2Fonzoku.example.com&name=Home',
        ),
      );
      expect(action, isA<AddServerDeepLink>());
      final add = action! as AddServerDeepLink;
      expect(add.url, 'https://onzoku.example.com');
      expect(add.name, 'Home');

      final prefill = serverPrefillFromDeepLink(add);
      expect(prefill.baseUrl, 'https://onzoku.example.com');
      expect(prefill.name, 'Home');
      expect(prefill.authMode, AuthMode.token);
    });

    test('parses custom-scheme and http/https /share/<id> links', () {
      final httpsShare = parseDeepLinkUri(
        Uri.parse('https://music.example.com:8443/share/sh-99?kind=album'),
      );
      expect(httpsShare, isA<NavigateRouteDeepLink>());
      final httpsUri = Uri.parse((httpsShare! as NavigateRouteDeepLink).route);
      expect(httpsUri.path, '/share/sh-99');
      expect(httpsUri.queryParameters['kind'], 'album');
      expect(httpsUri.queryParameters['server'], 'https://music.example.com:8443');

      final schemeShare = parseDeepLinkUri(
        Uri.parse(
          'kikite://share/sh-99?server=https%3A%2F%2Fmusic.example.com&kind=playlist',
        ),
      );
      expect(schemeShare, isA<NavigateRouteDeepLink>());
      final schemeUri = Uri.parse((schemeShare! as NavigateRouteDeepLink).route);
      expect(schemeUri.path, '/share/sh-99');
      expect(schemeUri.queryParameters['kind'], 'playlist');
      expect(schemeUri.queryParameters['server'], 'https://music.example.com');
    });

    test('ignores unsupported schemes and missing add-server urls', () {
      expect(parseDeepLinkUri(Uri.parse('https://example.com/album/1')), isNull);
      expect(
        parseDeepLinkUri(Uri.parse('kikite://add-server?name=Home')),
        isNull,
      );
    });

    test('parses PlayTrackDeepLink for track and play hosts across scheme aliases', () {
      final basic = parseDeepLinkString('kikite://track/tr-42');
      expect(basic, isA<PlayTrackDeepLink>());
      final pBasic = basic! as PlayTrackDeepLink;
      expect(pBasic.trackId, 'tr-42');
      expect(pBasic.positionMs, isNull);
      expect(pBasic.autoPlay, isTrue);

      final withPos = parseDeepLinkString(
        'kikite://track/tr-42?positionMs=45000&autoPlay=1',
      );
      expect(withPos, isA<PlayTrackDeepLink>());
      final pPos = withPos! as PlayTrackDeepLink;
      expect(pPos.trackId, 'tr-42');
      expect(pPos.positionMs, 45000);
      expect(pPos.autoPlay, isTrue);

      final pausedZero = parseDeepLinkString(
        'onzoku://track/tr-99?positionMs=12000&autoPlay=0',
      );
      expect(pausedZero, isA<PlayTrackDeepLink>());
      final pZero = pausedZero! as PlayTrackDeepLink;
      expect(pZero.trackId, 'tr-99');
      expect(pZero.positionMs, 12000);
      expect(pZero.autoPlay, isFalse);

      final pausedFalse = parseDeepLinkString(
        'kikitedev://play?trackId=tr-7&positionMs=5000&autoPlay=false',
      );
      expect(pausedFalse, isA<PlayTrackDeepLink>());
      final pFalse = pausedFalse! as PlayTrackDeepLink;
      expect(pFalse.trackId, 'tr-7');
      expect(pFalse.positionMs, 5000);
      expect(pFalse.autoPlay, isFalse);

      final negativeClamped = parseDeepLinkString(
        'onzokudev://play?trackId=tr-8&positionMs=-500',
      );
      expect(negativeClamped, isA<PlayTrackDeepLink>());
      final pNeg = negativeClamped! as PlayTrackDeepLink;
      expect(pNeg.trackId, 'tr-8');
      expect(pNeg.positionMs, 0);
      expect(pNeg.autoPlay, isTrue);
    });

    test('rejects empty or path-traversal PlayTrackDeepLink URIs', () {
      expect(parseDeepLinkString('kikite://track/'), isNull);
      expect(parseDeepLinkString('kikite://track'), isNull);
      expect(parseDeepLinkString('kikite://play'), isNull);
      expect(parseDeepLinkString('kikite://play?trackId='), isNull);
      expect(parseDeepLinkString('kikite://track/..'), isNull);
      expect(parseDeepLinkString('kikite://track/.'), isNull);
      expect(parseDeepLinkString('kikite://track/../secret'), isNull);
      expect(parseDeepLinkString('kikite://track/a/b'), isNull);
      expect(parseDeepLinkString('kikite://track/%2E%2E'), isNull);
      expect(parseDeepLinkString('kikite://track/a%2Fb'), isNull);
      expect(parseDeepLinkString('kikite://play?trackId=..%2Fsecret'), isNull);
    });

    test('parses AcceptInviteDeepLink from custom schemes and http/https URLs', () {
      final kikiteLink = parseDeepLinkUri(
        Uri.parse(
          'kikite://invite?server=https%3A%2F%2Fmusic.example.com&token=tok_abc123',
        ),
      );
      expect(kikiteLink, isA<AcceptInviteDeepLink>());
      final kInvite = kikiteLink! as AcceptInviteDeepLink;
      expect(kInvite.token, 'tok_abc123');
      expect(kInvite.server, 'https://music.example.com');
      expect(
        inviteRouteForDeepLink(kInvite),
        '/invite/tok_abc123?server=https%3A%2F%2Fmusic.example.com',
      );

      final onzokuLink = parseDeepLinkUri(
        Uri.parse(
          'onzoku://invite?server=https%3A%2F%2Fonzoku.example.com%3A4533&token=tok_xyz',
        ),
      );
      expect(onzokuLink, isA<AcceptInviteDeepLink>());
      final oInvite = onzokuLink! as AcceptInviteDeepLink;
      expect(oInvite.token, 'tok_xyz');
      expect(oInvite.server, 'https://onzoku.example.com:4533');

      final httpsLink = parseDeepLinkUri(
        Uri.parse('https://music.example.com:8443/invite/tok_web99'),
      );
      expect(httpsLink, isA<AcceptInviteDeepLink>());
      final wInvite = httpsLink! as AcceptInviteDeepLink;
      expect(wInvite.token, 'tok_web99');
      expect(wInvite.server, 'https://music.example.com:8443');

      final built = buildKikiteInviteDeepLinkUri(
        token: 'tok_abc123',
        serverUrl: 'https://music.example.com',
      );
      expect(
        built.toString(),
        'kikite://invite?server=https%3A%2F%2Fmusic.example.com&token=tok_abc123',
      );
      final roundTrip = parseDeepLinkUri(built) as AcceptInviteDeepLink?;
      expect(roundTrip?.token, 'tok_abc123');
      expect(roundTrip?.server, 'https://music.example.com');

      // Invalid / path-traversal tokens rejected
      expect(parseDeepLinkString('kikite://invite'), isNull);
      expect(parseDeepLinkString('kikite://invite?token='), isNull);
      expect(parseDeepLinkString('kikite://invite/..'), isNull);
      expect(parseDeepLinkString('https://music.example.com/invite/..'), isNull);
    });

    test('parses /pair/<code> from HTTPS universal links and custom schemes', () {
      final httpsPair = parseDeepLinkUri(
        Uri.parse('https://music.example.com/pair/abcd-1234'),
      );
      expect(httpsPair, isA<NavigateRouteDeepLink>());
      expect((httpsPair! as NavigateRouteDeepLink).route, '/pair/ABCD-1234');

      final httpsPairQuery = parseDeepLinkUri(
        Uri.parse(
          'https://music.example.com:8443/pair/wxyz-9876?source=qr',
        ),
      );
      expect(httpsPairQuery, isA<NavigateRouteDeepLink>());
      final httpsUri = Uri.parse(
        (httpsPairQuery! as NavigateRouteDeepLink).route,
      );
      expect(httpsUri.path, '/pair/WXYZ-9876');
      expect(httpsUri.queryParameters['source'], 'qr');

      final kikitePair = parseDeepLinkUri(
        Uri.parse('kikite://pair/abcd-1234'),
      );
      expect(kikitePair, isA<NavigateRouteDeepLink>());
      expect((kikitePair! as NavigateRouteDeepLink).route, '/pair/ABCD-1234');

      final onzokuQueryPair = parseDeepLinkUri(
        Uri.parse('onzoku://pair?code=ab12-cd34&from=tv'),
      );
      expect(onzokuQueryPair, isA<NavigateRouteDeepLink>());
      final onzokuUri = Uri.parse(
        (onzokuQueryPair! as NavigateRouteDeepLink).route,
      );
      expect(onzokuUri.path, '/pair/AB12-CD34');
      expect(onzokuUri.queryParameters['from'], 'tv');
      expect(onzokuUri.queryParameters.containsKey('code'), isFalse);

      // Invalid / path-traversal codes rejected
      expect(parseDeepLinkString('kikite://pair'), isNull);
      expect(parseDeepLinkString('kikite://pair/'), isNull);
      expect(parseDeepLinkString('kikite://pair/..'), isNull);
      expect(parseDeepLinkString('kikite://pair/a/b'), isNull);
      expect(parseDeepLinkString('https://music.example.com/pair/..'), isNull);
      expect(parseDeepLinkString('https://music.example.com/pair/x'), isNull);
    });

    test('single-encodes +, =, and % in /share/:id and /invite/:token routes', () {
      // Raw share ID containing '+', '=', and '%': "sh+1=2%3"
      // In a URL path segment, '%' must be written as '%25'.
      final httpsShare = parseDeepLinkUri(
        Uri.parse('https://music.example.com:8443/share/sh+1=2%253?kind=album'),
      );
      expect(httpsShare, isA<NavigateRouteDeepLink>());
      final httpsRoute = (httpsShare! as NavigateRouteDeepLink).route;
      expect(httpsRoute, startsWith('/share/sh%2B1%3D2%253?'));
      expect(httpsRoute, isNot(contains('%252B')));
      expect(httpsRoute, isNot(contains('%253D')));
      expect(httpsRoute, isNot(contains('%2525')));
      final httpsParsed = Uri.parse(httpsRoute);
      expect(httpsParsed.pathSegments, ['share', 'sh+1=2%3']);
      expect(httpsParsed.queryParameters['kind'], 'album');
      expect(
        httpsParsed.queryParameters['server'],
        'https://music.example.com:8443',
      );

      final schemeShare = parseDeepLinkUri(
        Uri.parse(
          'kikite://share/sh+1=2%253?server=https%3A%2F%2Fmusic.example.com',
        ),
      );
      expect(schemeShare, isA<NavigateRouteDeepLink>());
      final schemeRoute = (schemeShare! as NavigateRouteDeepLink).route;
      expect(
        schemeRoute,
        '/share/sh%2B1%3D2%253?server=https%3A%2F%2Fmusic.example.com',
      );
      expect(Uri.parse(schemeRoute).pathSegments, ['share', 'sh+1=2%3']);

      const invite = AcceptInviteDeepLink(
        token: 'tok+a=b%c',
        server: 'https://music.example.com',
      );
      final inviteRoute = inviteRouteForDeepLink(invite);
      expect(
        inviteRoute,
        '/invite/tok%2Ba%3Db%25c?server=https%3A%2F%2Fmusic.example.com',
      );
      expect(inviteRoute, isNot(contains('%252B')));
      expect(inviteRoute, isNot(contains('%253D')));
      expect(inviteRoute, isNot(contains('%2525')));
      expect(Uri.parse(inviteRoute).pathSegments, ['invite', 'tok+a=b%c']);
    });
  });
}
