import 'dart:async';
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

    test(
      'overlapping login() calls do not close or clobber the newer login resources',
      () async {
        final store = SecureCredentialStore.inMemory();
        final mockHttp = MockClient((req) async {
          if (req.url.path == '/oauth2/token') {
            return http.Response(
              jsonEncode({
                'access_token': 'second-access',
                'refresh_token': 'second-refresh',
                'expires_in': 3600,
              }),
              200,
            );
          }
          if (req.url.path == '/oauth2/userinfo') {
            return http.Response(jsonEncode({'username': 'second_user'}), 200);
          }
          return http.Response('', 200);
        });

        final receivers = <_FakeOAuthReceiver>[];
        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
          ephemeralReceiverFactory: () async {
            final r = _FakeOAuthReceiver(receivers.length + 1);
            receivers.add(r);
            return r;
          },
        );
        addTearDown(service.dispose);

        final firstLaunched = Completer<void>();
        final firstFuture = service.login(
          launchUri: (uri) async {
            if (!firstLaunched.isCompleted) firstLaunched.complete();
            return true;
          },
        );
        // Attach error handler early so cancellation doesn't become unhandled.
        final firstErrorFuture = firstFuture.then<Object?>(
          (_) => null,
          onError: (Object e) => e,
        );

        await firstLaunched.future;
        expect(receivers.length, 1);

        // Start a second overlapping login while the first is awaiting redirect.
        final secondState = await service.login(
          launchUri: (uri) async {
            final stateParam = uri.queryParameters['state']!;
            // Deliver redirect to the second receiver after yielding so the
            // first login's finally block has had a chance to run.
            await Future<void>.delayed(const Duration(milliseconds: 10));
            expect(receivers[1].closed, isFalse);
            receivers[1].deliver(
              MusicBrainzOAuthRedirect(
                code: 'second-code',
                state: stateParam,
              ),
            );
            return true;
          },
        );

        expect(await firstErrorFuture, isA<MusicBrainzOAuthException>());
        expect(receivers.length, 2);
        expect(receivers[0].closed, isTrue);
        expect(receivers[1].closed, isTrue);
        expect(secondState.isLoggedIn, isTrue);
        expect(secondState.username, 'second_user');
      },
    );

    test(
      'getValidAccessToken returns null cleanly on refresh network or JSON errors',
      () async {
        final store = SecureCredentialStore.inMemory();
        await store.write(
          'musicbrainz_oauth_v1',
          jsonEncode({
            'refreshToken': 'refresh-1',
            'accessToken': 'expired-access',
            'accessTokenExpiresAtMs': 1000,
            'scopes': kMusicBrainzOAuthScopes,
            'username': 'rain_mb',
            'customClientId': '',
            'customClientSecret': '',
          }),
        );

        var mode = 'network';
        final mockHttp = MockClient((req) async {
          if (mode == 'network') {
            throw http.ClientException('connection reset');
          }
          return http.Response('not-valid-json{{{', 200);
        });

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
          now: () => DateTime.fromMillisecondsSinceEpoch(999999),
        );
        addTearDown(service.dispose);

        expect(await service.getValidAccessToken(), isNull);
        // Transient network error preserves the refresh token.
        expect(service.state.hasRefreshToken, isTrue);

        mode = 'bad_json';
        expect(await service.getValidAccessToken(), isNull);
        expect(service.state.hasRefreshToken, isTrue);
      },
    );

    test(
      'defers waitForRedirect until after launchUri succeeds and does not leak errors on launch failure',
      () async {
        final store = SecureCredentialStore.inMemory();
        final receivers = <_FakeOAuthReceiver>[];
        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: MockClient((_) async => http.Response('', 200)),
          defaultClientId: 'kikite-test-client',
          ephemeralReceiverFactory: () async {
            final r = _FakeOAuthReceiver(receivers.length + 1);
            receivers.add(r);
            return r;
          },
        );
        addTearDown(service.dispose);

        // 1) launchUri returns false
        await expectLater(
          service.login(launchUri: (_) async => false),
          throwsA(isA<MusicBrainzOAuthException>()),
        );
        expect(receivers.length, 1);
        expect(receivers[0].waitForRedirectCalls, 0);
        expect(receivers[0].closed, isTrue);

        // 2) launchUri throws
        await expectLater(
          service.login(launchUri: (_) async => throw Exception('launch boom')),
          throwsA(isA<MusicBrainzOAuthException>()),
        );
        expect(receivers.length, 2);
        expect(receivers[1].waitForRedirectCalls, 0);
        expect(receivers[1].closed, isTrue);

        // 3) cancellation during launchUri skips waitForRedirect
        final launchStarted = Completer<void>();
        final releaseLaunch = Completer<bool>();
        final cancelledFuture = service.login(
          launchUri: (_) {
            launchStarted.complete();
            return releaseLaunch.future;
          },
        );
        final cancelledError = cancelledFuture.then<Object?>(
          (_) => null,
          onError: (Object e) => e,
        );

        await launchStarted.future;
        // Start a second login (which increments _loginGeneration and cancels).
        final secondFuture = service.login(launchUri: (_) async => false);
        await expectLater(
          secondFuture,
          throwsA(isA<MusicBrainzOAuthException>()),
        );
        releaseLaunch.complete(true);
        expect(await cancelledError, isA<MusicBrainzOAuthException>());
        expect(receivers[2].waitForRedirectCalls, 0);
        expect(receivers[2].closed, isTrue);
      },
    );

    test(
      'dispose() completes in-flight activeListener login promptly instead of hanging',
      () async {
        if (!MusicBrainzTaggerListener.isSupported) return;

        final store = SecureCredentialStore.inMemory();
        final listener = createMusicBrainzTaggerListener();
        addTearDown(listener.dispose);
        await listener.start(port: 0);

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: MockClient((_) async => http.Response('', 200)),
          defaultClientId: 'kikite-test-client',
        );

        final launched = Completer<void>();
        final loginFuture = service.login(
          activeListener: listener,
          timeout: const Duration(minutes: 3),
          launchUri: (_) async {
            launched.complete();
            return true;
          },
        );
        final loginErrorFuture = loginFuture.then<Object?>(
          (_) => null,
          onError: (Object e) => e,
        );

        await launched.future;
        await service.dispose();

        final err = await loginErrorFuture.timeout(const Duration(seconds: 2));
        expect(err, isA<MusicBrainzOAuthException>());
      },
    );

    test(
      'logout(forceLocalOnError: true) clears local tokens on transport exception while forceLocalOnError: false throws and preserves tokens',
      () async {
        final store = SecureCredentialStore.inMemory();
        await store.write(
          'musicbrainz_oauth_v1',
          jsonEncode({
            'refreshToken': 'refresh-1',
            'accessToken': 'access-1',
            'accessTokenExpiresAtMs': 9999999999999,
            'scopes': kMusicBrainzOAuthScopes,
            'username': 'rain_mb',
            'customClientId': '',
            'customClientSecret': '',
          }),
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path == '/oauth2/revoke') {
            throw http.ClientException('network unreachable');
          }
          return http.Response('', 200);
        });

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
        );
        addTearDown(service.dispose);
        await service.load();
        expect(service.state.isLoggedIn, isTrue);

        // forceLocalOnError: false -> throws MusicBrainzOAuthException, sets lastError, keeps tokens.
        await expectLater(
          service.logout(forceLocalOnError: false),
          throwsA(isA<MusicBrainzOAuthException>()),
        );
        expect(service.state.isLoggedIn, isTrue);
        expect(service.state.isLoggingOut, isFalse);
        expect(service.state.lastError, isNotNull);
        expect(service.state.lastError, isNotEmpty);

        // forceLocalOnError: true -> swallows transport error and clears local tokens.
        await service.logout(forceLocalOnError: true);
        expect(service.state.isLoggedIn, isFalse);
        expect(service.state.hasRefreshToken, isFalse);
        expect(service.state.username, isEmpty);
        expect(service.state.isLoggingOut, isFalse);
        expect(await service.getValidAccessToken(), isNull);
      },
    );

    test(
      'login failure during userinfo fetch does not mutate existing tokens or state',
      () async {
        final store = SecureCredentialStore.inMemory();
        await store.write(
          'musicbrainz_oauth_v1',
          jsonEncode({
            'refreshToken': 'existing-refresh',
            'accessToken': 'existing-access',
            'accessTokenExpiresAtMs': 9999999999999,
            'scopes': kMusicBrainzOAuthScopes,
            'username': 'existing_user',
            'customClientId': '',
            'customClientSecret': '',
          }),
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path == '/oauth2/token') {
            return http.Response(
              jsonEncode({
                'access_token': 'new-access',
                'refresh_token': 'new-refresh',
                'expires_in': 3600,
              }),
              200,
            );
          }
          if (req.url.path == '/oauth2/userinfo') {
            return http.Response(
              jsonEncode({'error': 'server_error'}),
              500,
            );
          }
          return http.Response('', 200);
        });

        final receivers = <_FakeOAuthReceiver>[];
        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
          now: () => DateTime.fromMillisecondsSinceEpoch(1000),
          ephemeralReceiverFactory: () async {
            final r = _FakeOAuthReceiver(receivers.length + 1);
            receivers.add(r);
            return r;
          },
        );
        addTearDown(service.dispose);
        await service.load();

        await expectLater(
          service.login(
            launchUri: (uri) async {
              final stateParam = uri.queryParameters['state']!;
              receivers.last.deliver(
                MusicBrainzOAuthRedirect(code: 'code-1', state: stateParam),
              );
              return true;
            },
          ),
          throwsA(isA<MusicBrainzOAuthException>()),
        );

        // Existing session tokens and username must remain intact.
        expect(service.state.isLoggedIn, isTrue);
        expect(service.state.username, 'existing_user');
        expect(await service.getValidAccessToken(), 'existing-access');

        // Persisted store must still hold the original tokens.
        final raw = await store.read('musicbrainz_oauth_v1');
        final persisted = jsonDecode(raw!) as Map<String, dynamic>;
        expect(persisted['accessToken'], 'existing-access');
        expect(persisted['refreshToken'], 'existing-refresh');
      },
    );

    test(
      'logout() prevents an in-flight token refresh from resurrecting the session',
      () async {
        final store = SecureCredentialStore.inMemory();
        await store.write(
          'musicbrainz_oauth_v1',
          jsonEncode({
            'refreshToken': 'refresh-1',
            'accessToken': 'expired-access',
            'accessTokenExpiresAtMs': 1000,
            'scopes': kMusicBrainzOAuthScopes,
            'username': 'rain_mb',
            'customClientId': '',
            'customClientSecret': '',
          }),
        );

        final refreshStarted = Completer<void>();
        final releaseRefresh = Completer<http.Response>();

        final mockHttp = MockClient((req) async {
          if (req.url.path == '/oauth2/token') {
            if (!refreshStarted.isCompleted) refreshStarted.complete();
            return releaseRefresh.future;
          }
          if (req.url.path == '/oauth2/revoke') {
            return http.Response('', 200);
          }
          return http.Response('', 404);
        });

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: mockHttp,
          defaultClientId: 'kikite-test-client',
          now: () => DateTime.fromMillisecondsSinceEpoch(999999),
        );
        addTearDown(service.dispose);
        await service.load();

        // Start an expired-token refresh.
        final refreshFuture = service.getValidAccessToken();
        await refreshStarted.future;

        // Logout while refresh is in flight.
        await service.logout();
        expect(service.state.isLoggedIn, isFalse);

        // Now complete the in-flight refresh with fresh tokens.
        releaseRefresh.complete(
          http.Response(
            jsonEncode({
              'access_token': 'resurrected-access',
              'refresh_token': 'resurrected-refresh',
              'expires_in': 3600,
            }),
            200,
          ),
        );

        // Stale refresh must discard its response and return null.
        expect(await refreshFuture, isNull);
        expect(service.state.isLoggedIn, isFalse);
        expect(service.state.hasRefreshToken, isFalse);
        expect(await service.getValidAccessToken(), isNull);

        // Persisted store must remain cleared.
        final raw = await store.read('musicbrainz_oauth_v1');
        final persisted = jsonDecode(raw!) as Map<String, dynamic>;
        expect(persisted['accessToken'], isEmpty);
        expect(persisted['refreshToken'], isEmpty);
      },
    );

    test(
      'login() after dispose() throws cancelled without launching browser or creating receiver',
      () async {
        final store = SecureCredentialStore.inMemory();
        var receiverCreated = false;
        var browserLaunched = false;

        final service = MusicBrainzOAuthService(
          credentialStore: store,
          httpClient: MockClient((_) async => http.Response('', 200)),
          defaultClientId: 'kikite-test-client',
          ephemeralReceiverFactory: () async {
            receiverCreated = true;
            return _FakeOAuthReceiver(1);
          },
        );
        await service.dispose();

        await expectLater(
          service.login(
            launchUri: (_) async {
              browserLaunched = true;
              return true;
            },
          ),
          throwsA(isA<MusicBrainzOAuthException>()),
        );
        expect(receiverCreated, isFalse);
        expect(browserLaunched, isFalse);
      },
    );
  });
}

class _FakeOAuthReceiver implements MusicBrainzOAuthCallbackReceiver {
  _FakeOAuthReceiver(this.id);

  final int id;
  final Completer<MusicBrainzOAuthRedirect> _completer =
      Completer<MusicBrainzOAuthRedirect>();
  bool closed = false;
  int waitForRedirectCalls = 0;

  int get port => 40000 + id;

  @override
  Uri get redirectUri => Uri.parse('http://127.0.0.1:$port/auth');

  void deliver(MusicBrainzOAuthRedirect redirect) {
    if (!_completer.isCompleted) {
      _completer.complete(redirect);
    }
  }

  @override
  Future<MusicBrainzOAuthRedirect> waitForRedirect({
    Duration timeout = const Duration(minutes: 3),
  }) {
    waitForRedirectCalls++;
    return _completer.future.timeout(timeout);
  }

  @override
  Future<void> close() async {
    closed = true;
    if (!_completer.isCompleted) {
      _completer.future.ignore();
      _completer.completeError(const MusicBrainzOAuthException('cancelled'));
    }
  }
}
