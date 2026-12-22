import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/desktop/window_controls.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/persistence/secure_credential_store.dart';
import 'package:kikite/core/tagger/musicbrainz_tagger_listener.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/onzoku/onzoku_manager_screen.dart';
import 'package:kikite/features/settings/sections/tagging_settings_section.dart';
import 'package:kikite/features/settings/settings_screen.dart';
import 'package:kikite/shared/desktop_window_chrome.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _windowChannel = MethodChannel('kikite/window');

const _onzokuServer = ServerConfig(
  id: 'srv-onzoku-mb',
  name: 'Onzoku Studio',
  baseUrl: 'https://onzoku.example.com',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
  serverType: 'onzoku',
  onzokuVersion: '1.3.0',
);

class _FakeMusicBrainzTaggerListener implements MusicBrainzTaggerListener {
  final StreamController<MusicBrainzTaggerEvent> _controller =
      StreamController<MusicBrainzTaggerEvent>.broadcast();
  final StreamController<MusicBrainzOAuthRedirect> _oauthController =
      StreamController<MusicBrainzOAuthRedirect>.broadcast();

  bool _running = false;
  int? _port;
  bool disposed = false;
  int startCalls = 0;
  int stopCalls = 0;
  final List<({Map<String, String> fields, String path, int? taggerPort})>
  registeredSeeds = [];

  @override
  bool get isRunning => _running;

  @override
  int? get boundPort => _port;

  @override
  Stream<MusicBrainzTaggerEvent> get events => _controller.stream;

  @override
  Stream<MusicBrainzOAuthRedirect> get oauthRedirects =>
      _oauthController.stream;

  void emitEvent(MusicBrainzTaggerEvent event) {
    _controller.add(event);
  }

  @override
  Future<int> start({int port = MusicBrainzTaggerListener.defaultPort}) async {
    startCalls++;
    _running = true;
    _port = port;
    return port;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _running = false;
    _port = null;
  }

  @override
  Uri? registerOneShotSeedPost(
    Map<String, String> fields, {
    String path = '/release/add',
    int? taggerPort,
  }) {
    if (!_running || _port == null) return null;
    registeredSeeds.add((
      fields: Map<String, String>.from(fields),
      path: path,
      taggerPort: taggerPort,
    ));
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: _port,
      path: '/seed',
      queryParameters: {'token': 'fake-${registeredSeeds.length}'},
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await stop();
    if (!_controller.isClosed) {
      await _controller.close();
    }
    if (!_oauthController.isClosed) {
      await _oauthController.close();
    }
  }
}

class _FakeTaggerClient extends SubsonicClient {
  _FakeTaggerClient(super.server, this.initialQueue)
    : super(httpClient: MockClient((_) async => http.Response('{}', 200)));

  final List<TaggerQueueItem> initialQueue;
  final List<({String queueId, String? releaseId, String? recordingId})>
  attachCalls = [];

  @override
  Future<TaggerStatus> getTaggerStatus() async => const TaggerStatus(
    installed: true,
    pythonAvailable: true,
    fpcalcAvailable: true,
  );

  @override
  Future<List<TaggerQueueItem>> getTaggerQueue() async => initialQueue;

  @override
  Future<({TaggerQueueItem item, TaggerCandidate? candidate})>
  attachTaggerCandidate({
    required String queueId,
    String? releaseId,
    String? recordingId,
    TaggerCandidate? candidate,
  }) async {
    attachCalls.add((
      queueId: queueId,
      releaseId: releaseId,
      recordingId: recordingId,
    ));
    final original = initialQueue.firstWhere((q) => q.id == queueId);
    final attachedCandidate = TaggerCandidate(
      id: releaseId ?? recordingId ?? 'cand-mb',
      dataSource: 'MusicBrainz',
      album: 'Attached Release',
      artist: 'Attached Artist',
      year: 2025,
      confidence: 96,
      tracks: const [
        TaggerTrackMatch(
          sourcePath: '/uploads/track1.flac',
          before: TaggerTrackTags(
            filename: 'track1.flac',
            title: 'Old Title',
          ),
          after: TaggerTrackTags(
            filename: 'track1.flac',
            title: 'Attached Track',
            artist: 'Attached Artist',
            album: 'Attached Release',
          ),
        ),
      ],
    );
    final updated = TaggerQueueItem(
      id: original.id,
      status: 'pending_review',
      label: original.label,
      files: original.files,
      currentTags: original.currentTags,
      candidates: [attachedCandidate],
      selectedCandidateId: attachedCandidate.id,
    );
    return (item: updated, candidate: attachedCandidate);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> windowCalls;

  setUp(() {
    windowCalls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, (call) async {
          windowCalls.add(call.method);
          if (call.method == 'isMaximized') return false;
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, null);
  });

  group('Desktop Custom Title Bar on Settings & Onzoku Manager', () {
    testWidgets(
      'SettingsScreen renders draggable title bar and window controls when custom title bar is enabled',
      (tester) async {
        if (!DesktopWindow.isSupported) return;

        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await container
            .read(settingsProvider.notifier)
            .setDesktopCustomTitleBar(true);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('desktop_standalone_title_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('desktop_window_drag_area')),
          findsOneWidget,
        );
        expect(find.byType(DesktopWindowButtons), findsOneWidget);
        expect(
          find.byKey(const ValueKey('desktop_window_minimize')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('desktop_window_maximize')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('desktop_window_close')),
          findsOneWidget,
        );

        // Window control buttons must sit flush against the right edge of the
        // 1280px window, not stranded near the middle by a Flexible+Spacer split.
        final titleBarRect = tester.getRect(
          find.byKey(const ValueKey('desktop_standalone_title_bar')),
        );
        final closeBtnRect = tester.getRect(
          find.byKey(const ValueKey('desktop_window_close')),
        );
        expect(titleBarRect.right, closeTo(1280.0, 0.5));
        expect(closeBtnRect.right, closeTo(titleBarRect.right, 0.5));

        // Dragging the Settings title bar invokes native startDrag.
        await tester.drag(
          find.byKey(const ValueKey('desktop_window_drag_area')),
          const Offset(40, 10),
        );
        await tester.pumpAndSettle();
        expect(windowCalls, contains('startDrag'));

        // Clicking Close button invokes native close.
        await tester.tap(find.byKey(const ValueKey('desktop_window_close')));
        await tester.pumpAndSettle();
        expect(windowCalls, contains('close'));
      },
    );

    testWidgets(
      'OnzokuManagerScreen renders draggable title bar and window controls when custom title bar is enabled',
      (tester) async {
        if (!DesktopWindow.isSupported) return;

        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        final fakeClient = _FakeTaggerClient(_onzokuServer, const []);
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            subsonicClientProvider.overrideWithValue(fakeClient),
            uploadSupportedProvider.overrideWith((_) async => false),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const OnzokuManagerScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await container
            .read(settingsProvider.notifier)
            .setDesktopCustomTitleBar(true);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('desktop_standalone_title_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('desktop_window_drag_area')),
          findsOneWidget,
        );
        expect(find.byType(DesktopWindowButtons), findsOneWidget);
      },
    );
  });

  group('Tagging UI MusicBrainz Release Seeding & Browser Tagger Integration', () {
    testWidgets(
      'seeds MusicBrainz release editor, enables browser Tagger listener, and attaches incoming MBID to targeted item',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 950);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await db.upsertServer(_onzokuServer);
        final fakePlayer = FakePlayerService();
        addTearDown(db.close);
        addTearDown(fakePlayer.dispose);

        const queue = [
          TaggerQueueItem(
            id: 'q1',
            status: 'pending_review',
            label: 'First Album',
            files: ['/uploads/01.flac'],
            currentTags: [
              TaggerTrackTags(
                filename: '01.flac',
                title: 'Track One',
                artist: 'Artist One',
                album: 'First Album',
                year: 2023,
                track: 1,
                duration: 210,
              ),
            ],
          ),
          TaggerQueueItem(
            id: 'q2',
            status: 'pending_review',
            label: 'Second Album',
            files: ['/uploads/02.flac'],
            currentTags: [
              TaggerTrackTags(
                filename: '02.flac',
                title: 'Track Two',
                artist: 'Artist Two',
                album: 'Second Album',
                year: 2024,
                track: 1,
                duration: 195,
              ),
            ],
          ),
        ];

        final fakeClient = _FakeTaggerClient(_onzokuServer, queue);
        final fakeListener = _FakeMusicBrainzTaggerListener();
        final launchedUris = <Uri>[];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              secureCredentialStoreProvider.overrideWithValue(
                SecureCredentialStore.inMemory(),
              ),
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              subsonicClientProvider.overrideWithValue(fakeClient),
              uploadSupportedProvider.overrideWith((_) async => false),
              enableDesktopIntegrationsProvider.overrideWithValue(false),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: TaggingSettingsSection(
                    listenerFactory: () => fakeListener,
                    urlLauncher: (uri) async {
                      launchedUris.add(uri);
                      return true;
                    },
                    browserIntegrationSupportedOverride: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // MusicBrainz Account card should be rendered alongside Browser Integration.
        expect(find.byKey(const Key('tagger-mb-account-card')), findsOneWidget);

        // 1. Click "Add to MusicBrainz…" on q1 before enabling listener.
        //    Must ALWAYS use POST via an ephemeral loopback seed form (never GET).
        await tester.tap(find.byKey(const Key('tagger-add-to-mb-q1')));
        await tester.pumpAndSettle();

        expect(launchedUris, hasLength(1));
        expect(launchedUris.first.host, '127.0.0.1');
        expect(launchedUris.first.path, '/seed');
        expect(launchedUris.first.queryParameters['token'], isNotEmpty);
        // Advance past the ephemeral seed server's TTL so its timer & socket close cleanly.
        await tester.pump(const Duration(minutes: 2, seconds: 1));

        // 2. Toggle MusicBrainz Browser Integration ON.
        await tester.tap(find.byKey(const Key('tagger-mb-listener-switch')));
        await tester.pumpAndSettle();

        expect(fakeListener.startCalls, 1);
        expect(find.text('Listening :8000'), findsOneWidget);

        // 3. Switch browser Tagger target to q2.
        await tester.tap(find.byKey(const Key('tagger-target-q2')));
        await tester.pumpAndSettle();

        // Clicking "Add to MusicBrainz…" now routes POST seed via active listener with tport=8000.
        await tester.tap(find.byKey(const Key('tagger-add-to-mb-q2')));
        await tester.pumpAndSettle();
        expect(launchedUris, hasLength(2));
        expect(fakeListener.registeredSeeds, hasLength(1));
        expect(fakeListener.registeredSeeds.single.path, '/release/add');
        expect(fakeListener.registeredSeeds.single.taggerPort, 8000);
        expect(
          fakeListener.registeredSeeds.single.fields['name'],
          'Second Album',
        );
        expect(
          fakeListener.registeredSeeds.single.fields['artist_credit.names.0.artist.name'],
          'Artist Two',
        );

        // Single-track item also offers "Add Recording…" (/recording/create).
        await tester.tap(find.byKey(const Key('tagger-add-recording-mb-q2')));
        await tester.pumpAndSettle();
        expect(fakeListener.registeredSeeds, hasLength(2));
        expect(fakeListener.registeredSeeds.last.path, '/recording/create');
        expect(fakeListener.registeredSeeds.last.taggerPort, 8000);
        expect(
          fakeListener.registeredSeeds.last.fields['edit-recording.name'],
          'Track Two',
        );

        // 4. Simulate incoming MusicBrainz [Tagger] callback for a release UUID.
        const mbReleaseId = '11111111-2222-3333-4444-555555555555';
        fakeListener.emitEvent(
          MusicBrainzTaggerEvent(
            kind: MusicBrainzTaggerEventKind.release,
            id: mbReleaseId,
            receivedAt: DateTime(2026),
          ),
        );
        await tester.pumpAndSettle();

        expect(fakeClient.attachCalls, hasLength(1));
        expect(fakeClient.attachCalls.single.queueId, 'q2');
        expect(fakeClient.attachCalls.single.releaseId, mbReleaseId);
        expect(find.textContaining('Attached Release'), findsWidgets);

        // 5. Disposing the section stops & disposes the loopback listener.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(fakeListener.disposed, isTrue);
      },
    );
  });
}
