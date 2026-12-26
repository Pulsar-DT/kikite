import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/qr_code_widget.dart';
import 'package:kikite/features/settings/sections/discord_settings_section.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _onzokuServer = ServerConfig(
  id: 'srv-onzoku',
  name: 'Onzoku',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  serverType: 'onzoku',
  onzokuVersion: '1.2.0',
);

const _subsonicServer = ServerConfig(
  id: 'srv-subsonic',
  name: 'Subsonic',
  baseUrl: 'https://subsonic.example.com',
  authMode: AuthMode.token,
  username: 'alice',
  credential: 'pass',
  isActive: true,
  serverType: 'subsonic',
  onzokuVersion: '',
);

class _FakeDiscordClient extends SubsonicClient {
  _FakeDiscordClient(
    super.server, {
    OnzokuDiscordPresenceConfig? initialConfig,
    List<OnzokuDiscordQrSession>? qrResponses,
    this.qrPollError,
  }) : _config = initialConfig ?? const OnzokuDiscordPresenceConfig(),
       _qrResponses = qrResponses ?? const [],
       super(
         httpClient: MockClient((_) async => http.Response('{}', 200)),
       );

  OnzokuDiscordPresenceConfig _config;
  final List<OnzokuDiscordQrSession> _qrResponses;
  final Object? qrPollError;
  int _qrIndex = 0;

  int updateCalls = 0;
  int deleteCalls = 0;
  int startQrCalls = 0;
  int pollQrCalls = 0;
  int cancelQrCalls = 0;
  String? lastSavedToken;
  bool? lastEnabledArg;

  @override
  Future<OnzokuDiscordPresenceConfig> getOnzokuDiscordPresence() async =>
      _config;

  @override
  Future<OnzokuDiscordPresenceConfig> updateOnzokuDiscordPresence({
    bool? enabled,
    String? token,
    bool clearToken = false,
    bool? showSessionParty,
    bool? showWhenPaused,
    int? displayType,
    int? activityType,
    bool? showTimestamps,
    String? imagePriority,
    String? clientId,
  }) async {
    updateCalls++;
    lastEnabledArg = enabled;
    if (token != null) lastSavedToken = token;
    _config = _config.copyWith(
      enabled: enabled ?? _config.enabled,
      hasToken: clearToken ? false : (token != null ? true : _config.hasToken),
      showSessionParty: showSessionParty ?? _config.showSessionParty,
      showWhenPaused: showWhenPaused ?? _config.showWhenPaused,
      displayType: displayType ?? _config.displayType,
      activityType: activityType ?? _config.activityType,
      showTimestamps: showTimestamps ?? _config.showTimestamps,
      imagePriority: imagePriority ?? _config.imagePriority,
      clientId: clientId ?? _config.clientId,
      status: (enabled ?? _config.enabled)
          ? ((token != null || _config.hasToken) ? 'connected' : 'idle')
          : 'disabled',
    );
    return _config;
  }

  @override
  Future<void> deleteOnzokuDiscordPresence() async {
    deleteCalls++;
    _config = _config.copyWith(
      enabled: false,
      hasToken: false,
      status: 'disabled',
    );
  }

  @override
  Future<OnzokuDiscordQrSession> startOnzokuDiscordQrLogin() async {
    startQrCalls++;
    if (_qrResponses.isNotEmpty) {
      return _qrResponses.first;
    }
    return const OnzokuDiscordQrSession(
      sessionId: 'qr-sess-1',
      qrUrl: 'https://discord.com/ra/test-qr-token',
      status: 'pending',
    );
  }

  @override
  Future<OnzokuDiscordQrSession> getOnzokuDiscordQrStatus(
    String sessionId,
  ) async {
    pollQrCalls++;
    if (qrPollError != null) {
      throw qrPollError!;
    }
    if (_qrResponses.length > 1) {
      _qrIndex = (_qrIndex + 1).clamp(0, _qrResponses.length - 1);
      return _qrResponses[_qrIndex];
    }
    return const OnzokuDiscordQrSession(
      sessionId: 'qr-sess-1',
      qrUrl: 'https://discord.com/ra/test-qr-token',
      status: 'pending',
    );
  }

  @override
  Future<void> cancelOnzokuDiscordQrLogin(String sessionId) async {
    cancelQrCalls++;
  }
}

void main() {
  group('DiscordSettingsSection', () {
    testWidgets(
      'renders server and local sections for Onzoku, hides server section for non-Onzoku',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeDiscordClient(_onzokuServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(fakeClient),
              activeServerProvider.overrideWithValue(_onzokuServer),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(child: DiscordSettingsSection()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('SERVER-SIDE DISCORD PRESENCE (ALL DEVICES)'),
          findsOneWidget,
        );
        expect(
          find.text('DESKTOP RICH PRESENCE (LOCAL IPC)'),
          findsOneWidget,
        );

        // Non-Onzoku server hides server-side Discord section.
        await db.close();
        final dbSub = AppDatabase(NativeDatabase.memory());
        await dbSub.upsertServer(_subsonicServer);
        final subClient = _FakeDiscordClient(_subsonicServer);
        addTearDown(dbSub.close);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(dbSub),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(subClient),
              activeServerProvider.overrideWithValue(_subsonicServer),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(child: DiscordSettingsSection()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('SERVER-SIDE DISCORD PRESENCE (ALL DEVICES)'),
          findsNothing,
        );
        expect(
          find.text('DESKTOP RICH PRESENCE (LOCAL IPC)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'local IPC toggle reveals and updates local RPC options',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeDiscordClient(_onzokuServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            subsonicClientProvider.overrideWithValue(fakeClient),
            activeServerProvider.overrideWithValue(_onzokuServer),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: DiscordSettingsSection(showServer: false, showLocal: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Discord Rich Presence'), findsOneWidget);
        expect(find.text('Show when paused'), findsNothing);

        await tester.tap(find.text('Discord Rich Presence'));
        await tester.pumpAndSettle();

        expect(container.read(settingsProvider).discordRpcEnabled, isTrue);
        expect(find.text('Show when paused'), findsOneWidget);
        expect(find.text('Show timestamps'), findsOneWidget);
        expect(find.text('Discord status display'), findsOneWidget);
        expect(find.text('Activity type'), findsOneWidget);
        expect(find.text('Cover art source'), findsOneWidget);
        expect(find.text('Discord Client ID'), findsOneWidget);

        await tester.tap(find.text('Show when paused'));
        await tester.pumpAndSettle();
        expect(container.read(settingsProvider).discordShowWhenPaused, isFalse);
      },
    );

    testWidgets(
      'server RPC toggle, manual token save/disconnect, and help snippet work',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeDiscordClient(_onzokuServer);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(fakeClient),
              activeServerProvider.overrideWithValue(_onzokuServer),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: DiscordSettingsSection(showServer: true, showLocal: false),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Disabled'), findsOneWidget);
        expect(find.text('Sign in with Discord QR'), findsNothing);

        // Toggle server-side Discord Presence ON
        await tester.tap(
          find.byKey(const Key('settings-server-discord-enabled-switch')),
        );
        await tester.pumpAndSettle();

        expect(fakeClient.updateCalls, 1);
        expect(fakeClient.lastEnabledArg, isTrue);
        expect(find.text('Sign in with Discord QR'), findsOneWidget);
        expect(
          find.byKey(const Key('settings-server-discord-token-field')),
          findsOneWidget,
        );

        // Expand token help
        await tester.tap(find.text('How to get your token'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('settings-server-discord-copy-snippet-button')),
          findsOneWidget,
        );

        // Save manual token (including Bearer prefix sanitization)
        await tester.enterText(
          find.byKey(const Key('settings-server-discord-token-field')),
          'Bearer my-secret-discord-token-123456',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        expect(fakeClient.lastSavedToken, 'my-secret-discord-token-123456');
        expect(find.text('Connected'), findsOneWidget);
        expect(find.text('Token saved (encrypted)'), findsOneWidget);
        expect(find.text('Reconnect with Discord QR'), findsOneWidget);
        expect(find.text('Disconnect'), findsOneWidget);

        // Disconnect removes token and disables presence
        await tester.tap(find.text('Disconnect'));
        await tester.pumpAndSettle();
        expect(fakeClient.deleteCalls, 1);
        expect(find.text('Disabled'), findsOneWidget);
        expect(find.text('Token saved (encrypted)'), findsNothing);
      },
    );

    testWidgets(
      'QR login dialog renders QR code, handles expired retry, and cancels active session on close',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeDiscordClient(
          _onzokuServer,
          initialConfig: const OnzokuDiscordPresenceConfig(
            enabled: true,
            status: 'idle',
          ),
          qrResponses: const [
            OnzokuDiscordQrSession(
              sessionId: 'qr-1',
              qrUrl: 'https://discord.com/ra/qr-1',
              status: 'pending',
            ),
            OnzokuDiscordQrSession(
              sessionId: 'qr-1',
              qrUrl: '',
              status: 'expired',
            ),
          ],
        );
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(fakeClient),
              activeServerProvider.overrideWithValue(_onzokuServer),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: DiscordSettingsSection(showServer: true, showLocal: false),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('settings-server-discord-qr-button')),
        );
        await tester.pump();
        await tester.pump();

        expect(fakeClient.startQrCalls, 1);
        expect(find.byType(QrCodeWidget), findsOneWidget);
        expect(find.text('Scan with the Discord mobile app'), findsOneWidget);

        // Advance 2s timer to trigger poll -> expired state
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(
          find.text('QR code expired. Generate a new one to try again.'),
          findsOneWidget,
        );
        expect(find.text('Try again'), findsOneWidget);

        // Retry starts a fresh session
        await tester.tap(find.text('Try again'));
        await tester.pump();
        await tester.pump();
        expect(fakeClient.startQrCalls, 2);
        expect(find.byType(QrCodeWidget), findsOneWidget);

        // Cancel closes dialog and cancels active QR session
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(fakeClient.cancelQrCalls, 1);
      },
    );

    testWidgets(
      'QR login dialog stops polling immediately on terminal server error (code 70)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeDiscordClient(
          _onzokuServer,
          initialConfig: const OnzokuDiscordPresenceConfig(
            enabled: true,
            status: 'idle',
          ),
          qrPollError: const SubsonicException(
            code: 70,
            message: 'QR session not found',
          ),
        );
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(fakeClient),
              activeServerProvider.overrideWithValue(_onzokuServer),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: DiscordSettingsSection(
                    showServer: true,
                    showLocal: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('settings-server-discord-qr-button')),
        );
        await tester.pump();
        await tester.pump();

        // First poll hits code 70 -> cancels poll timer immediately.
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(fakeClient.pollQrCalls, 1);
        expect(find.text('QR session not found'), findsOneWidget);

        // Advancing further does not continue polling.
        await tester.pump(const Duration(seconds: 10));
        await tester.pump();
        expect(fakeClient.pollQrCalls, 1);
      },
    );

    testWidgets(
      'QR login dialog stops polling after consecutive transient errors',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeDiscordClient(
          _onzokuServer,
          initialConfig: const OnzokuDiscordPresenceConfig(
            enabled: true,
            status: 'idle',
          ),
          qrPollError: const SubsonicException(
            code: 0,
            message: 'Temporary network glitch',
            isNetworkError: true,
          ),
        );
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(fakeClient),
              activeServerProvider.overrideWithValue(_onzokuServer),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: DiscordSettingsSection(
                    showServer: true,
                    showLocal: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('settings-server-discord-qr-button')),
        );
        await tester.pump();
        await tester.pump();

        // Advance through 3 consecutive transient failures (6s).
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(seconds: 2));
          await tester.pump();
        }
        expect(fakeClient.pollQrCalls, 3);

        // Advancing further does not poll past the consecutive-error cap.
        await tester.pump(const Duration(seconds: 10));
        await tester.pump();
        expect(fakeClient.pollQrCalls, 3);
      },
    );
  });
}
