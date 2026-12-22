import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/persistence/secure_credential_store.dart';
import 'package:kikite/core/tagger/musicbrainz_oauth_service.dart';
import 'package:kikite/core/tagger/musicbrainz_tagger_listener.dart';

void main() {
  group('MusicBrainzOAuthService (Picard parity)', () {
    test('computes RFC 7636 S256 PKCE code challenge accurately', () {
      // RFC 7636 Appendix B test vector.
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      expect(
        computePkceCodeChallenge(verifier),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );
    });

    test(
      'completes full PKCE OAuth2 login via active loopback listener, persists tokens, rotates refresh token, and revokes on logout',
      () async {
        if (!MusicBrainzTaggerListener.isSupported) return;

        final store = SecureCredentialStore.inMemory();
        final listener = createMusicBrainzTaggerListener();
        addTearDown(listener.dispose);
        final port = await listener.start(port: 0);

        final now = DateTime(2026, 12, 21, 18, 0);
        var currentNow = now;
        var tokenExchangeCalls = 0;
        var refreshCalls = 0;
        var revokeCalls = 0;
        String? lastTokenGrantType;
        String? lastCodeVerifier;
        String? lastRevokedToken;

        final mockHttp = MockClient((req) async {
          if (req.url.path == '/oauth2/token') {
            final body = Uri.splitQueryString(req.body);
            lastTokenGrantType = body['grant_type'];
            if (body['grant_type'] == 'authorization_code') {
              tokenExchangeCalls++;
              lastCodeVerifier = body['code_verifier'];
              expect(body['client_id'], 'kikite-test-client');
              expect(body['redirect_uri'], 'http://127.0.0.1:$port/auth');
              expect(body['code'], 'mb-auth-code-123');
              return http.Response(
                jsonEncode({
                  'access_token': 'access-token-1',
                  'refresh_token': 'refresh-token-1',
                  'expires_in': 3600,
                  'token_type': 'Bearer',
                }),
                200,
              );
            }
            if (body['grant_type'] == 'refresh_token') {
              refreshCalls++;
              expect(body['refresh_token'], 'refresh-token-1');
              return http.Response(
                jsonEncode({
                  'access_token': 'access-token-2',
                  'refresh_token': 'refresh-token-2',
                  'expires_in': 3600,
                  'token_type': 'Bearer',
                }),
                200,
              );
            }
          }
          if (req.url.path == '/oauth2/userinfo') {
            expect(req.headers['Authorization'], 'Bearer access-token-1');
            return http.Response(
              jsonEncode({'sub': 'fallback-sub', 'username': 'rain_mb'}),
              200,
            );
          }
          if (req.url.path == '/oauth2/revoke') {
            revokeCalls++;
            final body = Uri.splitQueryString(req.body);
            lastRevokedToken = body['token'];
            return http.Response('', 200);
          }
          return http.Response('not found', 404);
        });

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
          now: () => currentNow,
        );
        addTearDown(service.dispose);

        Uri? openedAuthUri;
        final loggedInState = await service.login(
          activeListener: listener,
          launchUri: (uri) async {
            openedAuthUri = uri;
            // Simulate browser completing login and redirecting to 127.0.0.1:<port>/auth
            final state = uri.queryParameters['state']!;
            final redirectUri = Uri.parse(uri.queryParameters['redirect_uri']!)
                .replace(
                  queryParameters: {
                    'state': state,
                    'code': 'mb-auth-code-123',
                  },
                );
            final cbResp = await http.get(redirectUri);
            expect(cbResp.statusCode, 200);
            return true;
          },
        );

        expect(openedAuthUri?.host, 'metabrainz.org');
        expect(openedAuthUri?.path, '/oauth2/authorize');
        expect(openedAuthUri?.queryParameters['code_challenge_method'], 'S256');
        expect(openedAuthUri?.queryParameters['access_type'], 'offline');
        expect(openedAuthUri?.queryParameters['scope'], kMusicBrainzOAuthScopes);
        expect(
          computePkceCodeChallenge(lastCodeVerifier!),
          openedAuthUri?.queryParameters['code_challenge'],
        );
        expect(tokenExchangeCalls, 1);
        expect(lastTokenGrantType, 'authorization_code');
        expect(loggedInState.isLoggedIn, isTrue);
        expect(loggedInState.username, 'rain_mb');

        // Fresh token is returned without refreshing.
        expect(await service.getValidAccessToken(), 'access-token-1');
        expect(refreshCalls, 0);

        // Reloading into a new service instance restores persisted login.
        final reloaded = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
          now: () => currentNow,
        );
        addTearDown(reloaded.dispose);
        final restoredState = await reloaded.load();
        expect(restoredState.isLoggedIn, isTrue);
        expect(restoredState.username, 'rain_mb');

        // Advance time past expiry -> refreshes and persists rotated refresh token.
        currentNow = now.add(const Duration(hours: 2));
        expect(await reloaded.getValidAccessToken(), 'access-token-2');
        expect(refreshCalls, 1);

        // Logging out revokes the rotated refresh token on MetaBrainz.
        await reloaded.logout();
        expect(revokeCalls, 1);
        expect(lastRevokedToken, 'refresh-token-2');
        expect(reloaded.state.isLoggedIn, isFalse);
        expect(reloaded.state.username, isEmpty);
      },
    );

    test(
      'runs ephemeral loopback receiver when no active tagger listener is running',
      () async {
        if (!MusicBrainzTaggerListener.isSupported) return;

        final store = SecureCredentialStore.inMemory();
        final mockHttp = MockClient((req) async {
          if (req.url.path == '/oauth2/token') {
            return http.Response(
              jsonEncode({
                'access_token': 'ephemeral-access',
                'refresh_token': 'ephemeral-refresh',
                'expires_in': 3600,
              }),
              200,
            );
          }
          if (req.url.path == '/oauth2/userinfo') {
            return http.Response(jsonEncode({'sub': 'sub_only_user'}), 200);
          }
          return http.Response('', 200);
        });

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
        );
        addTearDown(service.dispose);

        await service.saveCustomClientCredentials(
          clientId: 'custom-installed-id',
        );

        final state = await service.login(
          launchUri: (uri) async {
            final stateParam = uri.queryParameters['state']!;
            final redirectUri = Uri.parse(uri.queryParameters['redirect_uri']!)
                .replace(
                  queryParameters: {
                    'state': stateParam,
                    'code': 'ephemeral-code',
                  },
                );
            expect(redirectUri.host, '127.0.0.1');
            expect(redirectUri.path, '/auth');
            final resp = await http.get(redirectUri);
            expect(resp.statusCode, 200);
            return true;
          },
        );

        expect(state.isLoggedIn, isTrue);
        expect(state.username, 'sub_only_user');
      },
    );
  });
}
