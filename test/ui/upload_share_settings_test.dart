import 'dart:io';

import 'package:drift/native.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/desktop/update_service.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/desktop_settings_section.dart';
import 'package:kikite/features/settings/settings_screen.dart';
import 'package:kikite/features/upload/upload_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

class _FakeDesktopUpdateNotifier extends DesktopUpdateNotifier {
  _FakeDesktopUpdateNotifier(this._initialState);

  final DesktopUpdateUiState _initialState;

  @override
  DesktopUpdateUiState build() => _initialState;
}

void main() {
  group('Desktop drag-and-drop upload collection', () {
    test(
      'collectUploadableItemsFromDroppedFiles handles files, directories, archives, filtering & deduplication',
      () async {
        final tmp = await Directory.systemTemp.createTemp('kikite_drop_test_');
        try {
          final singleTrack = File('${tmp.path}/single.flac')
            ..writeAsBytesSync([1, 2, 3]);
          final archive = File('${tmp.path}/album.zip')
            ..writeAsBytesSync([4, 5]);
          final unsupported = File('${tmp.path}/notes.txt')
            ..writeAsStringSync('ignore me');

          final albumDir = Directory('${tmp.path}/My Album')..createSync();
          File('${albumDir.path}/01.mp3').writeAsBytesSync([6, 7]);
          File('${albumDir.path}/cover.jpg').writeAsBytesSync([8, 9]);
          File('${albumDir.path}/readme.md').writeAsStringSync('ignore');

          final items = await collectUploadableItemsFromDroppedFiles([
            XFile(singleTrack.path),
            XFile(singleTrack.path), // duplicate
            XFile(archive.path),
            XFile(unsupported.path),
            XFile(albumDir.path),
          ]);

          expect(
            items.map((i) => i.relativePath ?? i.filename).toList(),
            equals([
              'single.flac',
              'album.zip',
              'My Album/01.mp3',
              'My Album/cover.jpg',
            ]),
          );
          expect(items.first.sizeBytes, 3);
        } finally {
          await tmp.delete(recursive: true);
        }
      },
    );
  });

  group('Settings About links & downloaded update reveal', () {
    testWidgets('Settings About section displays GitHub, Releases, and Report an Issue links', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Filter directly to the About section so it's immediately visible.
      await tester.enterText(find.byType(TextField), 'github');
      await tester.pumpAndSettle();

      expect(find.text('GitHub Repository'), findsOneWidget);
      expect(find.text('Releases'), findsOneWidget);
      expect(find.text('Report an Issue'), findsOneWidget);
    });

    testWidgets(
      'DesktopSettingsSection shows Open download and Show in folder when update is downloaded',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        const downloadedState = DesktopUpdateUiState(
          checkResult: DesktopUpdateCheckResult(
            status: DesktopUpdateStatus.updateAvailable,
            currentVersion: '1.0.0',
            release: DesktopReleaseInfo(
              tagName: 'v1.1.0',
              version: '1.1.0',
              htmlUrl: 'https://github.com/Pulsar-DT/kikite/releases/tag/v1.1.0',
              releaseNotes: 'Bug fixes',
              assets: [],
            ),
          ),
          downloadedFilePath: '/tmp/kikite_update_123/kikite-v1.1.0-linux-x64.AppImage',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              desktopUpdateProvider.overrideWith(
                () => _FakeDesktopUpdateNotifier(downloadedState),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: DesktopSettingsSection(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ready: kikite-v1.1.0-linux-x64.AppImage'), findsOneWidget);
        expect(find.text('Open download'), findsOneWidget);
        expect(find.text('Show in folder'), findsOneWidget);
      },
    );
  });
}
