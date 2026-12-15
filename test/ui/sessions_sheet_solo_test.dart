import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/sessions/sessions_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

class _StubSharedSessionController extends SharedSessionController {
  _StubSharedSessionController({
    required super.deviceId,
    required super.deviceName,
    this.tracks = const {},
  }) : super(
         getServer: () => null,
         getClient: () => null,
         isOnline: () => true,
         getAudioOutputs: () => const [],
         getActiveOutputId: () => '',
       );

  final Map<String, Track> tracks;

  @override
  Track? cachedTrack(String trackId) => tracks[trackId];

  @override
  Future<List<SharedSession>> refreshSessions() async => const [];
}

class _FixedSharedSessionNotifier extends SharedSessionNotifier {
  _FixedSharedSessionNotifier(this._initial);

  final SharedSessionState _initial;

  @override
  SharedSessionState build() => _initial;
}

Future<void> _openSessionsSheet(
  WidgetTester tester, {
  required SharedSessionState sessionState,
  Map<String, Track> cachedTracks = const {},
  required Future<void> Function() verify,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  final fakePlayer = FakePlayerService();
  final stubCtrl = _StubSharedSessionController(
    deviceId: sessionState.deviceId,
    deviceName: sessionState.deviceName,
    tracks: cachedTracks,
  );

  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          sharedSessionControllerProvider.overrideWithValue(stubCtrl),
          sharedSessionProvider.overrideWith(
            () => _FixedSharedSessionNotifier(sessionState),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => FilledButton(
                onPressed: () => showSessionsSheet(context, ref),
                child: const Text('Open Sessions'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open Sessions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    await verify();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  } finally {
    stubCtrl.dispose();
    await tester.runAsync(fakePlayer.dispose);
    await tester.runAsync(db.close);
  }
}

void main() {
  testWidgets(
    'displays current solo auto-started session with name, Solo badge, Playing status, and track subtitle',
    (tester) async {
      const selfDevice = SessionDevice(
        deviceId: 'dev-self',
        name: 'Studio Linux',
        platform: 'linux',
        username: 'alice',
        isOutputActive: true,
      );
      const soloSession = SharedSession(
        id: 'sess-solo-1',
        name: 'Studio Linux',
        ownerUsername: 'alice',
        joinCode: 'K7M9P2',
        queue: ['track-1'],
        currentIndex: 0,
        playing: true,
        devices: [selfDevice],
      );
      const otherSession = SharedSession(
        id: 'sess-other-2',
        name: 'Living Room',
        ownerUsername: 'bob',
        joinCode: 'Q4W8R1',
        playing: false,
        devices: [
          SessionDevice(
            deviceId: 'dev-other',
            name: 'Living Room Speaker',
            platform: 'linux',
            username: 'bob',
            isOutputActive: true,
          ),
        ],
      );
      const state = SharedSessionState(
        supported: true,
        deviceId: 'dev-self',
        deviceName: 'Studio Linux',
        session: soloSession,
        availableSessions: [soloSession, otherSession],
      );

      await _openSessionsSheet(
        tester,
        sessionState: state,
        cachedTracks: const {
          'track-1': Track(
            id: 'track-1',
            title: 'Midnight City',
            artist: 'M83',
          ),
        },
        verify: () async {
          expect(find.text('CURRENT SESSION'), findsOneWidget);
          expect(find.text('Studio Linux'), findsWidgets);
          expect(find.text('Solo'), findsOneWidget);
          expect(find.text('Playing'), findsOneWidget);
          expect(find.text('Midnight City · M83'), findsOneWidget);
          expect(
            find.text(
              'Implicit session on this device · share or join from another device anytime',
            ),
            findsOneWidget,
          );
          expect(find.text('OTHER ACTIVE SESSIONS'), findsOneWidget);
          expect(find.text('Living Room'), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'displays paused status and fallback name for unnamed solo session',
    (tester) async {
      const selfDevice = SessionDevice(
        deviceId: 'dev-self',
        name: 'Pocket Phone',
        platform: 'android',
        username: 'alice',
        isOutputActive: true,
      );
      const soloSession = SharedSession(
        id: 'sess-solo-paused',
        name: '',
        ownerUsername: 'alice',
        joinCode: 'A1B2C3',
        playing: false,
        devices: [selfDevice],
      );
      const state = SharedSessionState(
        supported: true,
        deviceId: 'dev-self',
        deviceName: 'Pocket Phone',
        session: soloSession,
      );

      await _openSessionsSheet(
        tester,
        sessionState: state,
        verify: () async {
          expect(find.text('CURRENT SESSION'), findsOneWidget);
          // Header + fallback card name both render 'Listening session'.
          expect(find.text('Listening session'), findsNWidgets(2));
          expect(find.text('Solo'), findsOneWidget);
          expect(find.text('Paused'), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'displays listener count instead of Solo for multi-device session',
    (tester) async {
      const session = SharedSession(
        id: 'sess-multi-1',
        name: 'Evening Mix',
        ownerUsername: 'alice',
        joinCode: 'M9N8B7',
        playing: true,
        devices: [
          SessionDevice(
            deviceId: 'dev-self',
            name: 'Desktop',
            platform: 'linux',
            username: 'alice',
            isOutputActive: true,
          ),
          SessionDevice(
            deviceId: 'dev-peer',
            name: 'Phone',
            platform: 'ios',
            username: 'bob',
            isOutputActive: true,
          ),
        ],
      );
      const state = SharedSessionState(
        supported: true,
        deviceId: 'dev-self',
        deviceName: 'Desktop',
        session: session,
      );

      await _openSessionsSheet(
        tester,
        sessionState: state,
        verify: () async {
          expect(find.text('CURRENT SESSION'), findsOneWidget);
          expect(find.text('Evening Mix'), findsOneWidget);
          expect(find.text('2 listeners'), findsOneWidget);
          expect(find.text('Solo'), findsNothing);
          expect(find.text('Playing'), findsOneWidget);
          expect(
            find.text(
              'Implicit session on this device · share or join from another device anytime',
            ),
            findsNothing,
          );
        },
      );
    },
  );

  testWidgets(
    'dialog renders opaque surface and cards when opened from transparent modular workspace theme',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase(NativeDatabase.memory());
      final fakePlayer = FakePlayerService();
      const selfDevice = SessionDevice(
        deviceId: 'dev-self',
        name: 'Studio Linux',
        platform: 'linux',
        username: 'alice',
        isOutputActive: true,
      );
      const soloSession = SharedSession(
        id: 'sess-transparent-dialog',
        name: 'Studio Linux',
        ownerUsername: 'alice',
        joinCode: 'K7M9P2',
        playing: true,
        devices: [selfDevice],
      );
      const state = SharedSessionState(
        supported: true,
        deviceId: 'dev-self',
        deviceName: 'Studio Linux',
        session: soloSession,
      );
      final stubCtrl = _StubSharedSessionController(
        deviceId: state.deviceId,
        deviceName: state.deviceName,
      );

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              sharedSessionControllerProvider.overrideWithValue(stubCtrl),
              sharedSessionProvider.overrideWith(
                () => _FixedSharedSessionNotifier(state),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Builder(
                builder: (rootCtx) {
                  // Simulate ModularWorkspaceScreen with WorkspaceSurfaceMode.transparent.
                  final transparentWorkspaceColors = rootCtx.colors.copyWith(
                    elevated: Colors.black.withValues(alpha: 0.16),
                    card: Colors.transparent,
                    line: Colors.white.withValues(alpha: 0.14),
                  );
                  return Theme(
                    data: Theme.of(rootCtx).copyWith(
                      extensions: [transparentWorkspaceColors],
                    ),
                    child: Scaffold(
                      body: Consumer(
                        builder: (context, ref, _) => FilledButton(
                          onPressed: () => showSessionsSheet(context, ref),
                          child: const Text('Open Sessions'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Open Sessions'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        final dialog = tester.widget<Dialog>(find.byType(Dialog));
        expect(dialog.backgroundColor, isNotNull);
        expect(dialog.backgroundColor!.a, greaterThanOrEqualTo(0.99));

        final sheetCtx = tester.element(find.text('CURRENT SESSION'));
        expect(sheetCtx.colors.elevated.a, greaterThanOrEqualTo(0.99));
        expect(sheetCtx.colors.card.a, greaterThanOrEqualTo(0.99));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      } finally {
        stubCtrl.dispose();
        await tester.runAsync(fakePlayer.dispose);
        await tester.runAsync(db.close);
      }
    },
  );

  testWidgets(
    'bottom sheet renders opaque surface and cards when opened from transparent modular workspace theme',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase(NativeDatabase.memory());
      final fakePlayer = FakePlayerService();
      const selfDevice = SessionDevice(
        deviceId: 'dev-self',
        name: 'Pocket Phone',
        platform: 'android',
        username: 'alice',
        isOutputActive: true,
      );
      const soloSession = SharedSession(
        id: 'sess-transparent-sheet',
        name: 'Pocket Phone',
        ownerUsername: 'alice',
        joinCode: 'K7M9P2',
        playing: true,
        devices: [selfDevice],
      );
      const state = SharedSessionState(
        supported: true,
        deviceId: 'dev-self',
        deviceName: 'Pocket Phone',
        session: soloSession,
      );
      final stubCtrl = _StubSharedSessionController(
        deviceId: state.deviceId,
        deviceName: state.deviceName,
      );

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              sharedSessionControllerProvider.overrideWithValue(stubCtrl),
              sharedSessionProvider.overrideWith(
                () => _FixedSharedSessionNotifier(state),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Builder(
                builder: (rootCtx) {
                  final transparentWorkspaceColors = rootCtx.colors.copyWith(
                    elevated: Colors.black.withValues(alpha: 0.16),
                    card: Colors.transparent,
                    line: Colors.white.withValues(alpha: 0.14),
                  );
                  return Theme(
                    data: Theme.of(rootCtx).copyWith(
                      extensions: [transparentWorkspaceColors],
                    ),
                    child: Scaffold(
                      body: Consumer(
                        builder: (context, ref, _) => FilledButton(
                          onPressed: () => showSessionsSheet(context, ref),
                          child: const Text('Open Sessions'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Open Sessions'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        final bottomSheet = tester.widget<BottomSheet>(
          find.byType(BottomSheet),
        );
        expect(bottomSheet.backgroundColor, isNotNull);
        expect(bottomSheet.backgroundColor!.a, greaterThanOrEqualTo(0.99));

        final sheetCtx = tester.element(find.text('CURRENT SESSION'));
        expect(sheetCtx.colors.elevated.a, greaterThanOrEqualTo(0.99));
        expect(sheetCtx.colors.card.a, greaterThanOrEqualTo(0.99));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      } finally {
        stubCtrl.dispose();
        await tester.runAsync(fakePlayer.dispose);
        await tester.runAsync(db.close);
      }
    },
  );
}
