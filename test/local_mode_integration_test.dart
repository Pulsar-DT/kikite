import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/local_library/local_library_client.dart';
import 'package:kikite/core/local_library/local_library_scanner.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/persistence/secure_credential_store.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/features/lyrics/lyrics_editor_screen.dart';
import 'package:kikite/features/player/lyrics_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'helpers/fake_player_service.dart';

/// Valid 1×1 PNG payload so Flutter's image codec decodes the local cover file
/// cleanly inside widget tests.
final Uint8List _kValid1x1PngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class _StaticPlaybackNotifier extends PlaybackNotifier {
  _StaticPlaybackNotifier(this._initial);

  final PlaybackState _initial;

  @override
  PlaybackState build() => _initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late Directory libraryDir;
  late String flacPath;
  late String coverPath;
  late String lrcPath;
  late String trackId;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('kikite_local_mode_int_');
    libraryDir = Directory(p.join(tempRoot.path, 'LocalMusic'))..createSync();
    final albumDir = Directory(
      p.join(libraryDir.path, 'Local Artist', 'Local Album'),
    )..createSync(recursive: true);

    flacPath = p.join(albumDir.path, '01 - Local Anthem.flac');
    coverPath = p.join(albumDir.path, 'cover.jpg');
    lrcPath = p.join(albumDir.path, '01 - Local Anthem.lrc');
    trackId = localTrackIdForPath(flacPath);

    File(flacPath).writeAsBytesSync(
      _buildMinimalFlac(
        sampleRate: 44100,
        bitsPerSample: 16,
        totalSamples: 44100 * 195,
        comments: const <String, String>{
          'TITLE': 'Local Anthem',
          'ARTIST': 'Local Artist',
          'ALBUMARTIST': 'Local Artist',
          'ALBUM': 'Local Album',
          'GENRE': 'Indie',
          'DATE': '2024',
          'TRACKNUMBER': '1',
          'DISCNUMBER': '1',
          'REPLAYGAIN_TRACK_GAIN': '-6.50 dB',
          'REPLAYGAIN_ALBUM_GAIN': '-5.25 dB',
          'REPLAYGAIN_TRACK_PEAK': '0.950000',
          'REPLAYGAIN_ALBUM_PEAK': '0.980000',
        },
      ),
    );
    File(coverPath).writeAsBytesSync(_kValid1x1PngBytes);
    File(lrcPath).writeAsStringSync(
      '[00:01.00] First synced line\n'
      '[00:04.50] Second synced line\n',
    );
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  Future<({
    AppDatabase db,
    FakePlayerService fakePlayer,
    ProviderContainer container,
  })> createContainer() async {
    final credStore = SecureCredentialStore.inMemory();
    final db = AppDatabase(NativeDatabase.memory(), credStore);
    final fakePlayer = FakePlayerService();
    final container = ProviderContainer(
      overrides: [
        secureCredentialStoreProvider.overrideWithValue(credStore),
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fakePlayer),
      ],
    );
    return (db: db, fakePlayer: fakePlayer, container: container);
  }

  test(
    'enableLocalLibraryMode configures local profile, reachability, client, and capabilities',
    () async {
      final env = await createContainer();
      addTearDown(() async {
        env.container.dispose();
        await env.fakePlayer.dispose();
        await env.db.close();
      });

      final profile = await env.container
          .read(serversProvider.notifier)
          .enableLocalLibraryMode(name: 'My Local Library');

      expect(profile.isLocal, isTrue);
      expect(profile.isOnzoku, isFalse);

      final activeSrv = env.container.read(activeServerProvider);
      expect(activeSrv, isNotNull);
      expect(activeSrv!.isLocal, isTrue);
      expect(activeSrv.name, 'My Local Library');

      final serversState = env.container.read(serversProvider);
      expect(serversState.reachable, isTrue);
      expect(serversState.authError, isNull);

      expect(env.container.read(isDeviceOfflineProvider), isFalse);

      final client = env.container.read(subsonicClientProvider);
      expect(client, isA<LocalLibraryClient>());

      final uploadSupported = await env.container.read(
        uploadSupportedProvider.future,
      );
      expect(uploadSupported, isFalse);
    },
  );

  test(
    'adding a folder and scanAll updates localLibraryIndexProvider and trackLyricsProvider without HTTP',
    () async {
      final env = await createContainer();
      addTearDown(() async {
        env.container.dispose();
        await env.fakePlayer.dispose();
        await env.db.close();
      });

      await env.container
          .read(serversProvider.notifier)
          .enableLocalLibraryMode();

      final indexSub = env.container.listen(
        localLibraryIndexProvider,
        (_, _) {},
      );
      addTearDown(indexSub.close);

      final scanner = env.container.read(localLibraryScannerProvider);
      await scanner.addFolder(libraryDir.path, name: 'Test Music');
      final progress = await scanner.scanAll();
      await env.container.read(localLibraryIndexProvider.notifier).reload();

      expect(progress.scanning, isFalse);
      expect(progress.error, isNull);
      expect(progress.totalFiles, 1);
      expect(progress.addedOrUpdated, 1);

      final index = env.container.read(localLibraryIndexProvider);
      expect(index.folderCount, 1);
      expect(index.trackCount, 1);
      expect(index.localAudioPath(trackId), flacPath);
      expect(index.localCoverPathFor(trackId), coverPath);

      final meta = index.localTrackMetadata(trackId);
      expect(meta, isNotNull);
      expect(meta!.title, 'Local Anthem');
      expect(meta.artist, 'Local Artist');
      expect(meta.album, 'Local Album');
      expect(meta.duration, 195);
      expect(meta.coverArt, localCoverIdForPath(coverPath));
      expect(index.localCoverPathFor(meta.coverArt), coverPath);
      expect(meta.replayGain.trackGain, closeTo(-6.5, 0.001));
      expect(meta.replayGain.albumGain, closeTo(-5.25, 0.001));
      expect(meta.replayGain.trackPeak, closeTo(0.95, 0.001));
      expect(meta.replayGain.albumPeak, closeTo(0.98, 0.001));

      final lyrics = await env.container.read(
        trackLyricsProvider(trackId).future,
      );
      expect(lyrics, hasLength(1));
      expect(lyrics.first.synced, isTrue);
      expect(lyrics.first.source, 'sidecar-lrc');
      expect(lyrics.first.lines, hasLength(2));
      expect(lyrics.first.lines[0].start, 1000);
      expect(lyrics.first.lines[0].value, 'First synced line');
      expect(lyrics.first.lines[1].start, 4500);
      expect(lyrics.first.lines[1].value, 'Second synced line');
    },
  );

  testWidgets(
    'CoverArtView renders local library cover via Image.file when buildCoverArtUri returns null',
    (tester) async {
      final credStore = SecureCredentialStore.inMemory();
      final db = AppDatabase(NativeDatabase.memory(), credStore);
      final fakePlayer = FakePlayerService();
      final container = ProviderContainer(
        overrides: [
          secureCredentialStoreProvider.overrideWithValue(credStore),
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
      );
      addTearDown(() async {
        await tester.runAsync(() async {
          container.dispose();
          await fakePlayer.dispose();
          await db.close();
        });
      });

      late String coverId;
      await tester.runAsync(() async {
        await container
            .read(serversProvider.notifier)
            .enableLocalLibraryMode();
        final scanner = container.read(localLibraryScannerProvider);
        await scanner.addFolder(libraryDir.path, name: 'Test Music');
        await scanner.scanAll();
        await container.read(localLibraryIndexProvider.notifier).reload();
        coverId = container
            .read(localLibraryIndexProvider)
            .localTrackMetadata(trackId)!
            .coverArt;
      });

      final activeSrv = container.read(activeServerProvider);
      expect(activeSrv?.isLocal, isTrue);
      expect(buildCoverArtUri(activeSrv, coverId, size: 256), isNull);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Center(
                child: CoverArtView(coverIdOrUrl: coverId, size: 120),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final imageWidget = tester.widget<Image>(imageFinder);
      final provider = imageWidget.image;
      final baseProvider = provider is ResizeImage
          ? provider.imageProvider
          : provider;
      expect(baseProvider, isA<FileImage>());
      expect((baseProvider as FileImage).file.path, coverPath);
    },
  );

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    int maxAttempts = 25,
  }) async {
    for (var i = 0; i < maxAttempts; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
  }

  testWidgets(
    'LyricsEditorScreen in local mode loads sidecar .lrc, edits a line, and writes updated .lrc to disk',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final credStore = SecureCredentialStore.inMemory();
      final db = AppDatabase(NativeDatabase.memory(), credStore);
      final fakePlayer = FakePlayerService();
      final container = ProviderContainer(
        overrides: [
          secureCredentialStoreProvider.overrideWithValue(credStore),
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
      );
      addTearDown(() async {
        await tester.runAsync(() async {
          container.dispose();
          await fakePlayer.dispose();
          await db.close();
        });
      });

      await tester.runAsync(() async {
        await container
            .read(serversProvider.notifier)
            .enableLocalLibraryMode();
        final scanner = container.read(localLibraryScannerProvider);
        await scanner.addFolder(libraryDir.path, name: 'Test Music');
        await scanner.scanAll();
        await container.read(localLibraryIndexProvider.notifier).reload();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: LyricsEditorScreen(trackId: trackId),
          ),
        ),
      );

      // Let real DB + file I/O load the sidecar .lrc into the editor.
      await pumpUntilFound(tester, find.text('Local Anthem'));

      expect(find.text('Local Anthem'), findsOneWidget);
      expect(find.text('First synced line'), findsOneWidget);
      expect(find.text('Second synced line'), findsOneWidget);
      expect(find.text('Re-fetch'), findsNothing);
      expect(find.textContaining('Read-only mode'), findsNothing);

      // Switch to Plain / Raw mode and edit the first lyric line.
      await tester.tap(find.text('Plain / Raw'));
      await tester.pump();

      final rawFieldFinder = find.byWidgetPredicate(
        (w) => w is TextField && w.expands,
      );
      expect(rawFieldFinder, findsOneWidget);

      await tester.enterText(
        rawFieldFinder,
        '[00:01.00] Edited local lyric line\n'
        '[00:04.50] Second synced line\n',
      );
      await tester.pump();

      // Save updated sidecar .lrc to disk.
      await tester.tap(find.text('Save'));
      await tester.pump();
      await pumpUntilFound(
        tester,
        find.text('Saved lyrics to 01 - Local Anthem.lrc'),
      );

      expect(
        find.text('Saved lyrics to 01 - Local Anthem.lrc'),
        findsOneWidget,
      );

      final updatedDiskText = File(lrcPath).readAsStringSync();
      expect(updatedDiskText, contains('[00:01.00] Edited local lyric line'));
      expect(updatedDiskText, contains('[00:04.50] Second synced line'));

      // Verify trackLyricsProvider now serves the updated sidecar lyrics.
      final refreshedLyrics = await tester.runAsync(
        () => container.read(trackLyricsProvider(trackId).future),
      );
      expect(refreshedLyrics, isNotNull);
      expect(refreshedLyrics!, hasLength(1));
      expect(refreshedLyrics.first.lines.first.value, 'Edited local lyric line');
    },
  );

  testWidgets(
    'LyricsView in local mode enables inline edit button while hiding Onzoku Re-fetch',
    (tester) async {
      final credStore = SecureCredentialStore.inMemory();
      final db = AppDatabase(NativeDatabase.memory(), credStore);
      final fakePlayer = FakePlayerService();
      late Track scannedTrack;

      final setupContainer = ProviderContainer(
        overrides: [
          secureCredentialStoreProvider.overrideWithValue(credStore),
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
        ],
      );
      await tester.runAsync(() async {
        await setupContainer
            .read(serversProvider.notifier)
            .enableLocalLibraryMode();
        final scanner = setupContainer.read(localLibraryScannerProvider);
        await scanner.addFolder(libraryDir.path, name: 'Test Music');
        await scanner.scanAll();
        await setupContainer.read(localLibraryIndexProvider.notifier).reload();
        scannedTrack = setupContainer
            .read(localLibraryIndexProvider)
            .localTrackMetadata(trackId)!;
      });
      final activeLocalSrv = setupContainer.read(activeServerProvider)!;
      await tester.runAsync(() async {
        setupContainer.dispose();
      });

      final container = ProviderContainer(
        overrides: [
          secureCredentialStoreProvider.overrideWithValue(credStore),
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          playbackProvider.overrideWith(
            () => _StaticPlaybackNotifier(
              PlaybackState(
                queue: QueueState(
                  items: [QueueItem(uid: 'q1', track: scannedTrack)],
                  currentIndex: 0,
                ),
                playing: false,
                position: const Duration(seconds: 1),
                duration: const Duration(seconds: 195),
              ),
            ),
          ),
        ],
      );
      addTearDown(() async {
        await tester.runAsync(() async {
          container.dispose();
          await fakePlayer.dispose();
          await db.close();
        });
      });

      await tester.runAsync(() async {
        await container
            .read(serversProvider.notifier)
            .enableLocalLibraryMode(name: activeLocalSrv.name);
        await container.read(localLibraryIndexProvider.notifier).reload();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(body: LyricsView()),
          ),
        ),
      );

      await pumpUntilFound(
        tester,
        find.byKey(const Key('lyrics-inline-edit-button')),
      );

      expect(
        find.textContaining('First synced line', findRichText: true),
        findsOneWidget,
      );
      expect(find.byKey(const Key('lyrics-inline-edit-button')), findsOneWidget);
      expect(find.text('Re-fetch'), findsNothing);
    },
  );
}

// ---------------------------------------------------------------------------
// Synthetic minimal FLAC builder with Vorbis comments (including ReplayGain)
// ---------------------------------------------------------------------------

Uint8List _buildMinimalFlac({
  required int sampleRate,
  required int bitsPerSample,
  required int totalSamples,
  required Map<String, String> comments,
}) {
  final out = BytesBuilder();
  out.add(ascii.encode('fLaC'));

  final streamInfo = Uint8List(34);
  streamInfo[0] = 0x10;
  streamInfo[2] = 0x10;
  const channelsMinus1 = 1;
  final bpsMinus1 = bitsPerSample - 1;
  streamInfo[10] = (sampleRate >> 12) & 0xFF;
  streamInfo[11] = (sampleRate >> 4) & 0xFF;
  streamInfo[12] =
      ((sampleRate & 0x0F) << 4) |
      ((channelsMinus1 & 0x07) << 1) |
      ((bpsMinus1 >> 4) & 0x01);
  streamInfo[13] = ((bpsMinus1 & 0x0F) << 4) | ((totalSamples >> 32) & 0x0F);
  streamInfo[14] = (totalSamples >> 24) & 0xFF;
  streamInfo[15] = (totalSamples >> 16) & 0xFF;
  streamInfo[16] = (totalSamples >> 8) & 0xFF;
  streamInfo[17] = totalSamples & 0xFF;
  _addFlacBlock(out, type: 0, isLast: false, payload: streamInfo);

  final vc = BytesBuilder();
  final vendor = utf8.encode('kikite-test');
  vc.add(_uint32LE(vendor.length));
  vc.add(vendor);
  vc.add(_uint32LE(comments.length));
  for (final entry in comments.entries) {
    final kv = utf8.encode('${entry.key}=${entry.value}');
    vc.add(_uint32LE(kv.length));
    vc.add(kv);
  }
  _addFlacBlock(out, type: 4, isLast: true, payload: vc.toBytes());

  return out.toBytes();
}

void _addFlacBlock(
  BytesBuilder out, {
  required int type,
  required bool isLast,
  required Uint8List payload,
}) {
  final header = Uint8List(4);
  header[0] = (isLast ? 0x80 : 0x00) | (type & 0x7F);
  header[1] = (payload.length >> 16) & 0xFF;
  header[2] = (payload.length >> 8) & 0xFF;
  header[3] = payload.length & 0xFF;
  out.add(header);
  out.add(payload);
}

Uint8List _uint32LE(int v) => Uint8List.fromList(<int>[
  v & 0xFF,
  (v >> 8) & 0xFF,
  (v >> 16) & 0xFF,
  (v >> 24) & 0xFF,
]);
