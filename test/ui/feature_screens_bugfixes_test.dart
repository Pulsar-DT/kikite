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
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/admin/admin_logs_view.dart';
import 'package:kikite/features/playlists/playlist_dialogs.dart';
import 'package:kikite/features/playlists/smart_playlist_dialog.dart';
import 'package:kikite/features/search/command_palette.dart';
import 'package:kikite/features/settings/player_layouts_settings_screen.dart';
import 'package:kikite/features/workspace/layout_wireframe_preview.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'http://127.0.0.1:4500',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
  isAdmin: true,
);

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.upsertServer(_testServer);
  return db;
}

class _FakeLogsClient extends SubsonicClient {
  _FakeLogsClient(this._pages)
      : super(
          _testServer,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );

  final List<OnzokuLogPage> _pages;
  int _callCount = 0;

  @override
  Future<OnzokuLogPage> getOnzokuLogs({
    String level = '',
    String query = '',
    int? after,
    int limit = 250,
  }) async {
    final idx = _callCount < _pages.length ? _callCount : _pages.length - 1;
    _callCount++;
    return _pages[idx];
  }
}

void main() {
  testWidgets(
    'SmartPlaylistDialog switches rule field types and deletes rows without dropdown assertion errors',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final fakeClient = SubsonicClient(
        _testServer,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            subsonicClientProvider.overrideWithValue(fakeClient),
            playerServiceProvider.overrideWithValue(FakePlayerService()),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.values.first, AppAccent.values.first),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () =>
                        unawaited(showSmartPlaylistDialog(context, ref)),
                    child: const Text('Open Smart Playlist'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Smart Playlist'));
      await tester.pumpAndSettle();

      // Add a second rule row.
      await tester.tap(find.text('Add rule'));
      await tester.pumpAndSettle();

      // Change first row's field from Genre (text) to Year (number).
      await tester.tap(find.text('Genre').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Year').last);
      await tester.pumpAndSettle();

      // Change first row's field from Year (number) to Starred (boolean).
      await tester.tap(find.text('Year').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Starred').last);
      await tester.pumpAndSettle();
      expect(find.text('Yes'), findsOneWidget);

      // Delete the first row; remaining row should keep its state cleanly.
      await tester.tap(find.byTooltip('Remove rule').first);
      await tester.pumpAndSettle();

      expect(find.text('Genre'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CommandPalette ignores Escape/Enter while IME composing range is active',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);

      var closed = false;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(FakePlayerService()),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.values.first, AppAccent.values.first),
            home: Scaffold(
              body: CommandPaletteDialog(onClose: () => closed = true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(find.byType(TextField));
      final ctrl = textField.controller!;
      ctrl.value = const TextEditingValue(
        text: 'nihon',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(closed, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(closed, isFalse);

      // Once composition finishes, Escape closes the palette.
      ctrl.value = const TextEditingValue(
        text: '日本',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange.empty,
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(closed, isTrue);
    },
  );

  testWidgets(
    'AdminLogsTab does not snap scroll position when user scrolled up before poll',
    (tester) async {
      final initialEntries = [
        for (var i = 1; i <= 60; i++)
          OnzokuLogLine(
            seq: i,
            time: '2026-01-01T00:00:00Z',
            level: 'INFO',
            line: 'Log entry #$i',
          ),
      ];
      final pollEntries = [
        const OnzokuLogLine(
          seq: 61,
          time: '2026-01-01T00:00:02Z',
          level: 'INFO',
          line: 'Log entry #61',
        ),
      ];
      final client = _FakeLogsClient([
        OnzokuLogPage(entries: initialEntries, next: 60, capacity: 5000),
        OnzokuLogPage(entries: pollEntries, next: 61, capacity: 5000),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(AppThemeMode.values.first, AppAccent.values.first),
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 400,
              child: AdminLogsTab(client: client),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final listView = tester.widget<ListView>(find.byType(ListView));
      final scrollCtrl = listView.controller!;
      expect(scrollCtrl.hasClients, isTrue);
      expect(scrollCtrl.position.maxScrollExtent, greaterThan(100));

      // User scrolls to the top to read older logs.
      scrollCtrl.jumpTo(0);
      await tester.pump();
      expect(scrollCtrl.offset, 0);

      // Trigger the 2-second poll timer.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      // Should remain at offset 0 instead of jumping to maxScrollExtent.
      expect(scrollCtrl.offset, 0);

      // Unmount so periodic timer is cancelled cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'PlayerLayoutsSettingsScreen renders visual card gallery without dropdown errors',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(FakePlayerService()),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.values.first, AppAccent.values.first),
            home: const PlayerLayoutsSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.byType(LayoutWireframePreview), findsWidgets);
      expect(find.text('Layouts'), findsOneWidget);
      expect(find.text('Sub-layouts (_)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'showAddToPlaylistDialog catches libraryOverviewProvider errors without crashing',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);

      var completed = false;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(_testServer),
            libraryOverviewProvider.overrideWithBuild(
              (_, _) async => throw Exception('network offline'),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(
              AppThemeMode.values.first,
              AppAccent.values.first,
            ),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      unawaited(
                        showAddToPlaylistDialog(
                          context,
                          ref,
                          songIds: const ['tr-1'],
                          itemLabel: 'Pulse',
                        ).whenComplete(() => completed = true),
                      );
                    },
                    child: const Text('Add To Playlist'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add To Playlist'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(completed, isTrue);
      expect(find.textContaining('Failed to load playlists'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
