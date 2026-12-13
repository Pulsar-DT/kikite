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
  });
}
