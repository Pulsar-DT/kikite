import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/shell.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/admin/admin_sonic_view.dart';
import 'package:kikite/features/admin/admin_tagger_view.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/sessions/sessions_sheet.dart';
import 'package:kikite/features/settings/qr_code_widget.dart';
import 'package:kikite/features/settings/sections/appearance_settings_section.dart';
import 'package:kikite/features/shares/shares_sheet.dart';
import 'package:kikite/features/workspace/layout_editor_inspector.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:kikite/main.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
  onzokuVersion: '1.0.0',
);

class _StubSharedSessionController extends SharedSessionController {
  _StubSharedSessionController({
    required super.deviceId,
    required super.deviceName,
  }) : super(
         getServer: () => _testServer,
         getClient: () => null,
         isOnline: () => true,
         getAudioOutputs: () => const [],
         getActiveOutputId: () => '',
       );

  @override
  Future<List<SharedSession>> refreshSessions() async => const [];
}

class _FixedSharedSessionNotifier extends SharedSessionNotifier {
  _FixedSharedSessionNotifier(this._initial);

  final SharedSessionState _initial;

  @override
  SharedSessionState build() => _initial;
}

Future<AppDatabase> _seedServerDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

void main() {
  group('Layout Editor draft, undo/redo, save-as, discard, and keyboard shortcuts', () {
    testWidgets(
      'style/bucket mutations stay in draft, support undo/redo, never corrupt original on Save As or Discard',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
        );
        addTearDown(container.dispose);

        final router = GoRouter(
          initialLocation: '/editor',
          routes: [
            GoRoute(
              path: '/editor',
              builder: (_, _) => const Scaffold(
                body: ModularWorkspaceScreen(
                  editingPresetId: 'saved:preset_console',
                  initialEditMode: true,
                ),
              ),
            ),
            GoRoute(
              path: '/settings',
              builder: (_, _) => const Scaffold(body: Text('Settings')),
            ),
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: Text('Home')),
            ),
          ],
        );
        addTearDown(router.dispose);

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

        final origPreset = container
            .read(workspaceLayoutProvider)
            .savedPresetById('saved:preset_console')!;
        expect(origPreset.layoutFor(WorkspaceAspectBucket.landscape).allowOverlap, isFalse);

        // Switch desktop side panel to Canvas tab and toggle Allow Overlapping Tiles.
        await tester.tap(find.text('Canvas'));
        await tester.pumpAndSettle();

        final overlapSwitch = find.byKey(const Key('layout-allow-overlap-switch'));
        await tester.scrollUntilVisible(
          overlapSwitch,
          200,
          scrollable: find
              .descendant(
                of: find.byType(LayoutEditorSidePanel),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(find.text('Allow overlapping tiles'));
        await tester.pumpAndSettle();

        // Original saved preset in provider MUST NOT be mutated yet!
        final afterTogglePreset = container
            .read(workspaceLayoutProvider)
            .savedPresetById('saved:preset_console')!;
        expect(
          afterTogglePreset.layoutFor(WorkspaceAspectBucket.landscape).allowOverlap,
          isFalse,
        );

        // Undo & Redo work for bucket/style draft changes.
        await tester.tap(find.byTooltip('Undo (Ctrl+Z)'));
        await tester.pumpAndSettle();
        final undoBtn = tester.widget<IconButton>(
          find.ancestor(
            of: find.byTooltip('Undo (Ctrl+Z)'),
            matching: find.byType(IconButton),
          ),
        );
        expect(undoBtn.onPressed, isNull);

        await tester.tap(find.byTooltip('Redo (Ctrl+Shift+Z)'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<IconButton>(
                find.ancestor(
                  of: find.byTooltip('Undo (Ctrl+Z)'),
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed,
          isNotNull,
        );

        // Save As creates a new preset with the draft changes without changing original.
        await tester.tap(find.byTooltip('More options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save As…'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Console Overlap Copy');
        await tester.tap(find.text('Save As'));
        await tester.pumpAndSettle();

        final stateAfterSaveAs = container.read(workspaceLayoutProvider);
        final origAfterSaveAs = stateAfterSaveAs.savedPresetById('saved:preset_console')!;
        expect(
          origAfterSaveAs.layoutFor(WorkspaceAspectBucket.landscape).allowOverlap,
          isFalse,
        );
        final copyPreset = stateAfterSaveAs.savedPresets
            .where((p) => p.name == 'Console Overlap Copy')
            .single;
        expect(
          copyPreset.layoutFor(WorkspaceAspectBucket.landscape).allowOverlap,
          isTrue,
        );

        // Now modify draft again on the copy, then click Back and Discard.
        await tester.scrollUntilVisible(
          overlapSwitch,
          200,
          scrollable: find
              .descendant(
                of: find.byType(LayoutEditorSidePanel),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(find.text('Allow overlapping tiles'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Unsaved changes'), findsOneWidget);
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();

        final copyAfterDiscard = container
            .read(workspaceLayoutProvider)
            .savedPresetById(copyPreset.id)!;
        expect(
          copyAfterDiscard.layoutFor(WorkspaceAspectBucket.landscape).allowOverlap,
          isTrue,
        );
      },
    );

    testWidgets(
      'keyboard shortcuts: Arrow nudges, Shift+Arrow resizes, Ctrl+D duplicates, Ctrl+S saves, ignored when text input focused',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
        );
        addTearDown(container.dispose);

        // Seed a clean editable layout with a single small tile so nudging,
        // resizing, and duplicating all have plenty of free grid space.
        final custom = container.read(workspaceLayoutProvider.notifier).createLayoutPreset(
          name: 'Shortcut Test',
          buckets: {
            for (final b in WorkspaceAspectBucket.values)
              b: const WorkspaceBucketLayout(
                preset: WorkspacePreset.custom,
                tiles: [
                  WorkspaceTile(
                    id: 'tile_1',
                    type: WorkspaceModuleType.artwork,
                    col: 1,
                    row: 1,
                    colSpan: 2,
                    rowSpan: 2,
                  ),
                ],
              ),
          },
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: ModularWorkspaceScreen(
                  editingPresetId: custom.id,
                  initialEditMode: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select tile_1.
        await tester.tap(find.byKey(const ValueKey('tile_tile_1')));
        await tester.pumpAndSettle();

        // Nudge right with ArrowRight.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();

        // Resize wider with Shift+ArrowRight.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();

        // Duplicate with Ctrl+D.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        // Save with Ctrl+S.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        final saved = container
            .read(workspaceLayoutProvider)
            .savedPresetById(custom.id)!
            .layoutFor(WorkspaceAspectBucket.landscape);
        expect(saved.tiles.length, 2);
        final movedTile = saved.tiles.firstWhere((t) => t.id == 'tile_1');
        expect(movedTile.col, 2);
        expect(movedTile.colSpan, 3);

        // Open Save As dialog (focusing a TextField) and ensure Ctrl+D / Arrow
        // do NOT duplicate or nudge while a text input is focused.
        await tester.tap(find.byTooltip('More options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save As…'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextField).last);
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        final afterFocusedShortcut = container
            .read(workspaceLayoutProvider)
            .savedPresetById(custom.id)!
            .layoutFor(WorkspaceAspectBucket.landscape);
        expect(afterFocusedShortcut.tiles.length, 2);
      },
    );
  });

  group('Stale Onzoku links fixed', () {
    testWidgets('AdminTaggerTab and AdminSonicTab route to /onzoku?tab=tagging and /onzoku?tab=sonic', (tester) async {
      final navigated = <String>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: AdminTaggerTab(
                      client: client,
                      status: const TaggerStatus(
                        installed: true,
                        pythonAvailable: true,
                        fpcalcAvailable: true,
                      ),
                      onRefresh: () async {},
                    ),
                  ),
                  Expanded(
                    child: AdminSonicTab(
                      client: client,
                      status: const OnzokuSonicStatus(
                        installed: true,
                        pythonAvailable: true,
                        ffmpegAvailable: true,
                        enabled: true,
                        autoAnalyze: true,
                        running: false,
                        analyzed: 10,
                        total: 20,
                        workers: 2,
                        maxWorkers: 8,
                      ),
                      onRefresh: () async {},
                    ),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: '/onzoku',
            builder: (_, state) {
              navigated.add(state.uri.toString());
              return Scaffold(body: Text('Onzoku:${state.uri.queryParameters['tab']}'));
            },
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp.router(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Open Tagging'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(AdminTaggerTab),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('Onzoku Manager → Tagging'), findsOneWidget);

      await tester.ensureVisible(find.text('Open Tagging'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Tagging'));
      await tester.pumpAndSettle();
      expect(find.text('Onzoku:tagging'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Open Sonic'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(AdminSonicTab),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('Onzoku Manager → Sonic'), findsOneWidget);

      await tester.ensureVisible(find.text('Open Sonic'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Sonic'));
      await tester.pumpAndSettle();
      expect(find.text('Onzoku:sonic'), findsOneWidget);
      expect(navigated, ['/onzoku?tab=tagging', '/onzoku?tab=sonic']);
    });
  });

  group('Mobile & narrow desktop shell/dialog polish + QR sharing', () {
    testWidgets(
      'AppShell shows Listening Stats title on mobile /stats and expands collapsed sidebar on narrow desktop',
      (tester) async {
        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
            ],
            child: const KikiteApp(enableSplash: false),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to /stats via the Listening Stats card on Home.
        await tester.ensureVisible(find.text('Listening Stats').first);
        await tester.tap(find.text('Listening Stats').first);
        await tester.pumpAndSettle();

        // Mobile AppBar title is 'Listening Stats', NOT 'Home', and has Back button.
        expect(find.text('Listening Stats'), findsWidgets);
        expect(find.byTooltip('Back'), findsAtLeastNWidgets(1));

        // Resize to narrow desktop (900px) and open right panel to trigger autoCollapseSidebar.
        tester.view.physicalSize = const Size(900, 800);
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Show Queue & Lyrics panel (Q)'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Expand sidebar'), findsOneWidget);
        expect(find.byTooltip('Hide Queue & Lyrics panel (Q)'), findsOneWidget);

        // Clicking Expand sidebar closes the competing right panel and expands sidebar.
        await tester.tap(find.byTooltip('Expand sidebar'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Collapse sidebar'), findsOneWidget);
        expect(find.byTooltip('Show Queue & Lyrics panel (Q)'), findsOneWidget);
      },
    );

    testWidgets(
      'SessionsSheet handles 360px mobile width without overflow and toggles QR code',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);
        final stubCtrl = _StubSharedSessionController(
          deviceId: 'dev-1',
          deviceName: 'Phone',
        );
        addTearDown(stubCtrl.dispose);

        const sessionState = SharedSessionState(
          supported: true,
          deviceId: 'dev-1',
          deviceName: 'Phone',
          session: SharedSession(
            id: 's1',
            name: 'Phone',
            ownerUsername: 'alice',
            allowOthers: true,
            joinCode: 'ABC123',
            guestAccess: SessionGuestAccess.listenOnly,
            devices: [
              SessionDevice(
                deviceId: 'dev-1',
                name: 'Phone',
                username: 'alice',
                isOutputActive: true,
              ),
            ],
          ),
        );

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
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('ABC123'), findsOneWidget);
        expect(find.text('Listen only'), findsOneWidget);
        expect(find.text('QR'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('QR'));
        await tester.pumpAndSettle();
        expect(find.byType(QrCodeWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LyricsOptionsDialog renders cleanly on 320px screen without squeezing offset readout',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              trackLyricsProvider('t1').overrideWith((_) async => const []),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => FilledButton(
                    onPressed: () =>
                        showLyricsOptionsDialog(context, ref, trackId: 't1'),
                    child: const Text('Options'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Options'));
        await tester.pumpAndSettle();

        expect(find.text('+0ms'), findsOneWidget);
        expect(find.text('-1s'), findsOneWidget);
        expect(find.text('-100ms'), findsOneWidget);
        expect(find.text('+100ms'), findsOneWidget);
        expect(find.text('+1s'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('SharesManagerDialog opens QrCodeWidget dialog for public shares', (tester) async {
      final db = await _seedServerDb();
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('getShares.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'shares': {
                    'share': [
                      {
                        'id': 'sh-1',
                        'url': 'https://music.example.com/share/sh-1',
                        'description': 'Summer Mix',
                        'visitCount': 3,
                        'entry': [
                          {'id': 't1', 'title': 'Song 1'},
                        ],
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            subsonicClientProvider.overrideWithValue(client),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => FilledButton(
                  onPressed: () => showSharesManagerDialog(context, ref),
                  child: const Text('Shares'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shares'));
      await tester.pumpAndSettle();

      expect(find.text('Summer Mix'), findsOneWidget);
      await tester.tap(find.byTooltip('Show QR code'));
      await tester.pumpAndSettle();

      final qr = tester.widget<QrCodeWidget>(find.byType(QrCodeWidget));
      expect(qr.data, 'https://music.example.com/share/sh-1?kind=track');
    });
  });

  group('Auto Light/Dark System Theme Pair', () {
    testWidgets(
      'AppearanceSettingsSection configures system pair and KikiteApp switches automatically on OS brightness change',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KikiteApp(enableSplash: false),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Settings -> Appearance.
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();

        // Enable Follow system light/dark and pick AMOLED for Dark mode theme.
        expect(find.text('Follow system light/dark'), findsOneWidget);
        await tester.tap(find.text('Follow system light/dark'));
        await tester.pumpAndSettle();

        expect(find.text('Light mode theme'), findsOneWidget);
        expect(find.text('Dark mode theme'), findsOneWidget);

        await tester.tap(find.text('AMOLED'));
        await tester.pumpAndSettle();

        // In Light OS mode -> Light theme is active.
        final lightCtx = tester.element(find.byType(AppearanceSettingsSection));
        expect(lightCtx.colors.isLight, isTrue);

        // Switch OS brightness to Dark -> AMOLED dark theme becomes active automatically.
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();

        final darkCtx = tester.element(find.byType(AppearanceSettingsSection));
        expect(darkCtx.colors.isLight, isFalse);
        expect(darkCtx.colors.bg, const Color(0xFF000000));
      },
    );
  });

  group('Transparent window player overlay isolation', () {
    testWidgets(
      'AppShell hides behind expanded and fullscreen player when desktopWindowTransparent is enabled',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KikiteApp(enableSplash: false),
          ),
        );
        await tester.pumpAndSettle();

        // Seed a playing track so ExpandedPlayerOverlay stays open.
        container
            .read(playbackProvider.notifier)
            .state = container.read(playbackProvider).copyWith(
          queue: container.read(playbackProvider).queue.copyWith(
            items: const [
              QueueItem(
                uid: 'q-1',
                track: Track(
                  id: 'tr-1',
                  title: 'Glass Song',
                  artist: 'Artist',
                  album: 'Album',
                  duration: 180,
                ),
              ),
            ],
            currentIndex: 0,
          ),
        );
        await tester.pump();

        // Enable desktop transparent window.
        await tester.runAsync(
          () => container
              .read(settingsProvider.notifier)
              .setDesktopWindowTransparent(true),
        );
        await tester.pump();

        Visibility shellVisibility() => tester.widget<Visibility>(
          find
              .descendant(
                of: find.byType(AppShell, skipOffstage: false),
                matching: find.byType(Visibility, skipOffstage: false),
                skipOffstage: false,
              )
              .first,
        );

        // Mini mode: shell is visible and onstage.
        expect(find.byType(AppShell), findsOneWidget);
        expect(shellVisibility().visible, isTrue);

        // Expanded player mode: shell is offstaged/hidden behind the translucent player.
        container.read(playerSurfaceProvider.notifier).openExpanded();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(AppShell), findsNothing);
        expect(shellVisibility().visible, isFalse);

        // Fullscreen player mode: shell remains offstaged/hidden.
        container.read(playerSurfaceProvider.notifier).openFullscreen();
        await tester.pump();
        expect(find.byType(AppShell), findsNothing);
        expect(shellVisibility().visible, isFalse);

        // Collapsing back to mini restores the shell onstage.
        container.read(playerSurfaceProvider.notifier).collapseToMini();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AppShell), findsOneWidget);
        expect(shellVisibility().visible, isTrue);

        // With transparent window disabled, shell stays visible behind overlay.
        await tester.runAsync(
          () => container
              .read(settingsProvider.notifier)
              .setDesktopWindowTransparent(false),
        );
        await tester.pump();
        container.read(playerSurfaceProvider.notifier).openExpanded();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(AppShell), findsOneWidget);
        expect(shellVisibility().visible, isTrue);
        container.read(playerSurfaceProvider.notifier).collapseToMini();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      },
    );

    test(
      'resolveWorkspaceTheme scales solid backdrop alpha by translucent base.bg.a',
      () {
        final opaqueBase = AppColors.from(AppThemeMode.dark, AppAccent.teal);
        final translucentBase = opaqueBase.withWindowOpacity(0.50);
        const palette = AmbiencePalette(
          Color(0xFF336699),
          Color(0xFF112233),
        );

        final staticOpaque = resolveWorkspaceTheme(
          base: opaqueBase,
          style: const WorkspaceStyleConfig(
            bgMode: WorkspaceBgMode.staticColor,
            bgHex: '#203040',
          ),
          palette: palette,
        );
        final staticTranslucent = resolveWorkspaceTheme(
          base: translucentBase,
          style: const WorkspaceStyleConfig(
            bgMode: WorkspaceBgMode.staticColor,
            bgHex: '#203040',
          ),
          palette: palette,
        );
        expect(staticOpaque.solidBackgroundColor!.a, closeTo(1.0, 0.01));
        expect(staticTranslucent.solidBackgroundColor!.a, closeTo(0.50, 0.02));

        final coverTranslucent = resolveWorkspaceTheme(
          base: translucentBase,
          style: const WorkspaceStyleConfig(
            bgMode: WorkspaceBgMode.coverDominant,
          ),
          palette: palette,
        );
        expect(coverTranslucent.solidBackgroundColor!.a, closeTo(0.50, 0.02));
      },
    );

    testWidgets(
      'ExpandedPlayerOverlay paints opaque Material base over underlying route when window is opaque with modular theme + ambience',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await _seedServerDb();
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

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
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const ExpandedPlayerOverlay(),
            ),
          ),
        );
        await tester.pump();

        container.read(playbackProvider.notifier).state = container
            .read(playbackProvider)
            .copyWith(
              queue: container.read(playbackProvider).queue.copyWith(
                items: const [
                  QueueItem(
                    uid: 'q-mobile',
                    track: Track(
                      id: 'tr-mobile',
                      title: 'Opaque Backdrop Track',
                      artist: 'Artist',
                      album: 'Album',
                      duration: 180,
                    ),
                  ),
                ],
                currentIndex: 0,
              ),
            );
        // Default modular preset ('immersive' / 'saved:preset_immersive') with
        // WorkspaceBgMode.theme + AmbienceStyle.blur must still paint an opaque
        // outer Material fill so underlying UI cannot bleed through on Android.
        await tester.runAsync(() async {
          await container
              .read(settingsProvider.notifier)
              .setExpandedPlayerLayout('saved:preset_immersive');
          await container
              .read(settingsProvider.notifier)
              .setAmbienceStyle(AmbienceStyle.blur);
        });
        await tester.pump();

        final overlayMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(ExpandedPlayerOverlay),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(overlayMaterial.color, isNotNull);
        expect(overlayMaterial.color!.a, closeTo(1.0, 0.001));
      },
    );
  });
}
