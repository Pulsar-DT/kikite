import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/router.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/web/web_settings.dart';
import 'package:kikite/features/auth/invite_accept_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('InviteAcceptScreen', () {
    testWidgets(
      'prompts for Server URL when missing and loads invite info after Continue',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final mockClient = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/invite/info')) {
            return http.Response(
              jsonEncode({
                'ok': true,
                'invite': {
                  'username': 'newuser',
                  'email': 'newuser@example.com',
                  'kind': 'invite',
                  'serverName': 'Onzoku Home',
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                playerServiceProvider.overrideWithValue(fakePlayer),
              ],
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const InviteAcceptScreen(token: 'tok-missing-url'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Invite link unavailable'), findsOneWidget);
          expect(
            find.textContaining('Server URL is missing from this invite link'),
            findsOneWidget,
          );

          await tester.enterText(
            find.widgetWithText(TextField, 'Server URL'),
            'https://music.example.com',
          );
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();

          expect(find.text('Set up your account'), findsOneWidget);
          expect(find.text('Assigned account: newuser'), findsOneWidget);
        }, () => mockClient);
      },
    );

    testWidgets(
      'shows error state when invite lookup fails with invalid/expired token',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final mockClient = MockClient((req) async {
          return http.Response(
            jsonEncode({'error': 'Invite token expired or already used'}),
            410,
          );
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                playerServiceProvider.overrideWithValue(fakePlayer),
              ],
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const InviteAcceptScreen(
                  token: 'expired-tok',
                  serverUrl: 'https://music.example.com',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Invite link unavailable'), findsOneWidget);
          expect(
            find.text('Invite token expired or already used'),
            findsOneWidget,
          );
          expect(find.text('Retry'), findsOneWidget);
          expect(find.text('Go to Kikite'), findsOneWidget);
        }, () => mockClient);
      },
    );

    testWidgets(
      'validates username, password, and password confirmation before submitting',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        var acceptCalls = 0;
        final mockClient = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/invite/info')) {
            return http.Response(
              jsonEncode({
                'invite': {
                  'username': 'alice',
                  'email': 'alice@example.com',
                  'kind': 'invite',
                  'serverName': 'Onzoku',
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/invite/accept')) {
            acceptCalls++;
            return http.Response(
              jsonEncode({'error': 'Password does not meet server policy'}),
              400,
            );
          }
          return http.Response('{}', 404);
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                playerServiceProvider.overrideWithValue(fakePlayer),
              ],
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const InviteAcceptScreen(
                  token: 'valid-tok',
                  serverUrl: 'https://music.example.com',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Empty username validation
          await tester.enterText(
            find.widgetWithText(TextField, 'Username'),
            '   ',
          );
          await tester.tap(find.text('Complete setup & sign in'));
          await tester.pumpAndSettle();
          expect(find.text('Username cannot be empty.'), findsOneWidget);
          expect(acceptCalls, 0);

          // Restore username, leave password empty
          await tester.enterText(
            find.widgetWithText(TextField, 'Username'),
            'alice',
          );
          await tester.tap(find.text('Complete setup & sign in'));
          await tester.pumpAndSettle();
          expect(find.text('Please enter a new password.'), findsOneWidget);
          expect(acceptCalls, 0);

          // Mismatched passwords
          await tester.enterText(
            find.widgetWithText(TextField, 'New password'),
            'hunter22',
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'Confirm password'),
            'different',
          );
          await tester.tap(find.text('Complete setup & sign in'));
          await tester.pumpAndSettle();
          expect(find.text('Passwords do not match.'), findsOneWidget);
          expect(acceptCalls, 0);

          // Matching passwords, server rejects with 400 error
          await tester.enterText(
            find.widgetWithText(TextField, 'Confirm password'),
            'hunter22',
          );
          await tester.tap(find.text('Complete setup & sign in'));
          await tester.pumpAndSettle();
          expect(acceptCalls, 1);
          expect(
            find.text('Password does not meet server policy'),
            findsOneWidget,
          );
        }, () => mockClient);
      },
    );

    testWidgets(
      'redeems invite successfully, saves server credentials, and navigates home',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        Map<String, dynamic>? capturedAcceptBody;
        final mockClient = MockClient((req) async {
          if (req.url.path.endsWith('/rest/onzoku/invite/info')) {
            return http.Response(
              jsonEncode({
                'invite': {
                  'username': 'tempuser',
                  'email': 'temp@example.com',
                  'kind': 'invite',
                  'serverName': 'Onzoku Cloud',
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/invite/accept')) {
            capturedAcceptBody =
                jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'account': {
                  'username': 'rain',
                  'email': 'rain@example.com',
                  'adminRole': false,
                  'settingsRole': true,
                },
              }),
              200,
            );
          }
          // Any post-connect probe calls (e.g. ping / serverInfo / libraries)
          return http.Response(
            jsonEncode({
              'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
            }),
            200,
          );
        });

        final router = GoRouter(
          initialLocation: '/invite/good-tok',
          routes: [
            GoRoute(
              path: '/invite/:token',
              builder: (_, state) => InviteAcceptScreen(
                token: state.pathParameters['token']!,
                serverUrl: 'https://music.example.com',
              ),
            ),
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: Text('Signed In Home')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await http.runWithClient(() async {
          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp.router(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                routerConfig: router,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(
            find.widgetWithText(TextField, 'Username'),
            'rain',
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'Email (optional)'),
            'rain@example.com',
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'New password'),
            'correct-horse-battery',
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'Confirm password'),
            'correct-horse-battery',
          );
          await tester.tap(find.text('Complete setup & sign in'));
          await tester.pumpAndSettle();

          expect(capturedAcceptBody, {
            'token': 'good-tok',
            'password': 'correct-horse-battery',
            'newUsername': 'rain',
            'email': 'rain@example.com',
          });
          expect(find.text('Signed In Home'), findsOneWidget);

          final servers = await db.loadServers();
          expect(servers.length, 1);
          expect(servers.first.username, 'rain');
          expect(servers.first.name, 'Onzoku Cloud');
          expect(servers.first.baseUrl, 'https://music.example.com');
        }, () => mockClient);
      },
    );

    testWidgets(
      'ignores widget.serverUrl and disables manual URL editing when serverLock is true',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final requestedHosts = <String>[];
        final mockClient = MockClient((req) async {
          requestedHosts.add(req.url.host);
          return http.Response(
            jsonEncode({
              'invite': {
                'username': 'lockeduser',
                'email': '',
                'kind': 'invite',
                'serverName': 'Locked Server',
              },
            }),
            200,
          );
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                playerServiceProvider.overrideWithValue(fakePlayer),
                webSettingsProvider.overrideWithValue(
                  const WebRuntimeSettings(
                    serverUrl: 'https://locked.example.com',
                    serverLock: true,
                  ),
                ),
              ],
              child: MaterialApp(
                theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
                home: const InviteAcceptScreen(
                  token: 'locked-tok',
                  serverUrl: 'https://evil.attacker.com',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(requestedHosts, ['locked.example.com']);
          expect(find.text('Assigned account: lockeduser'), findsOneWidget);
        }, () => mockClient);
      },
    );

    test('sanitizeInviteServerParam allows only http/https with non-empty host and empty userInfo', () {
      expect(
        sanitizeInviteServerParam('https://music.example.com:4100'),
        'https://music.example.com:4100',
      );
      expect(
        sanitizeInviteServerParam('  http://192.168.1.5:4100/sub  '),
        'http://192.168.1.5:4100/sub',
      );
      expect(sanitizeInviteServerParam(null), isNull);
      expect(sanitizeInviteServerParam(''), isNull);
      expect(sanitizeInviteServerParam('javascript:alert(1)'), isNull);
      expect(sanitizeInviteServerParam('file:///etc/passwd'), isNull);
      expect(sanitizeInviteServerParam('ftp://music.example.com'), isNull);
      expect(sanitizeInviteServerParam('https://'), isNull);
      expect(
        sanitizeInviteServerParam('https://user:pass@music.example.com'),
        isNull,
      );
    });
  });
}
