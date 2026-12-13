import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/mobile_audio_player_service.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/downloads/download_folder_service.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/downloads/download_storage.dart';
import 'package:kikite/core/mobile/mobile_wake_lock_service.dart';
import 'package:kikite/core/persistence/app_database.dart';

import '../helpers/fake_player_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const server = ServerConfig(
    id: 'srv-1',
    name: 'Test Server',
    baseUrl: 'http://127.0.0.1:4500',
    authMode: AuthMode.apiKey,
    username: 'rapid',
    credential: 'secret-key',
    isActive: true,
  );

  Track makeTrack(String id, {String suffix = 'flac'}) => Track(
    id: id,
    title: 'Track $id',
    artist: 'Artist $id',
    album: 'Album 1',
    albumId: 'al-1',
    coverArt: 'cv-$id',
    duration: 180,
    bitRate: 900,
    suffix: suffix,
    size: 1024,
  );

  group('Custom Downloads Folder & Keep Screen On Settings persistence', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('defaults are null folder and keepScreenOnWhilePlaying == false', () async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      // Trigger settings load and wait for KvSettings read to complete.
      container.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final s = container.read(settingsProvider);
      expect(s.loaded, isTrue);
      expect(s.downloadsCustomRootUri, isNull);
      expect(s.downloadsCustomRootLabel, isNull);
      expect(s.keepScreenOnWhilePlaying, isFalse);
    });

    test('persists and clears custom download folder and keepScreenOnWhilePlaying in KvSettings', () async {
      final container1 = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      container1.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      const treeUri =
          'content://com.android.externalstorage.documents/tree/primary%3AMusic';
      await container1
          .read(settingsProvider.notifier)
          .setDownloadsCustomRoot(uri: treeUri, label: 'Music');
      await container1
          .read(settingsProvider.notifier)
          .setKeepScreenOnWhilePlaying(true);

      expect(container1.read(settingsProvider).downloadsCustomRootUri, treeUri);
      expect(container1.read(settingsProvider).downloadsCustomRootLabel, 'Music');
      expect(container1.read(settingsProvider).keepScreenOnWhilePlaying, isTrue);

      final rawMap = await db.loadAllSettings();
      expect(rawMap['downloads_custom_root_uri'], treeUri);
      expect(rawMap['downloads_custom_root_label'], 'Music');
      expect(rawMap['playback.keepScreenOnWhilePlaying'], 'true');
      container1.dispose();

      // Reload into a fresh container backed by the same DB.
      final container2 = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container2.dispose);
      container2.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final reloaded = container2.read(settingsProvider);
      expect(reloaded.downloadsCustomRootUri, treeUri);
      expect(reloaded.downloadsCustomRootLabel, 'Music');
      expect(reloaded.keepScreenOnWhilePlaying, isTrue);

      // Clear custom folder back to default.
      await container2.read(settingsProvider.notifier).clearDownloadsCustomRoot();
      expect(container2.read(settingsProvider).downloadsCustomRootUri, isNull);
      expect(container2.read(settingsProvider).downloadsCustomRootLabel, isNull);
      final afterClear = await db.loadAllSettings();
      expect(afterClear.containsKey('downloads_custom_root_uri'), isFalse);
      expect(afterClear.containsKey('downloads_custom_root_label'), isFalse);
    });
  });

  group('content:// URI playback path handling', () {
    test('buildMobileAudioSource uses AudioSource.uri for content:// localPath', () {
      const safUri =
          'content://com.android.externalstorage.documents/tree/primary%3AMusic/document/primary%3AMusic%2Fsrv-1%2Ftracks%2Ft1.flac';
      final t1 = makeTrack('t1');
      final src = PlaybackTrackSource(
        uid: 'u1',
        track: t1,
        uri: safUri,
        quality: resolveEffectiveQuality(
          AudioQualityPreset.max,
          t1,
          isDownloaded: true,
        ),
        localPath: safUri,
      );

      final audioSource = buildMobileAudioSource(src, tag: 'tag-1');
      expect(audioSource, isA<ja.UriAudioSource>());
      final uriSource = audioSource as ja.UriAudioSource;
      expect(uriSource.uri.scheme, 'content');
      expect(uriSource.uri.toString(), safUri);
    });

    test('buildMobileAudioSource uses file:// scheme for regular localPath', () {
      final t2 = makeTrack('t2');
      final src = PlaybackTrackSource(
        uid: 'u2',
        track: t2,
        uri: 'file:///tmp/t2.flac',
        quality: resolveEffectiveQuality(
          AudioQualityPreset.max,
          t2,
          isDownloaded: true,
        ),
        localPath: '/tmp/t2.flac',
      );

      final audioSource = buildMobileAudioSource(src, tag: 'tag-2');
      expect(audioSource, isA<ja.UriAudioSource>());
      final uriSource = audioSource as ja.UriAudioSource;
      expect(uriSource.uri.scheme, 'file');
      expect(uriSource.uri.toFilePath(), '/tmp/t2.flac');
    });

    test('PlaybackController preserves content:// URI without Uri.file mangling', () async {
      const safDocUri =
          'content://com.android.externalstorage.documents/tree/primary%3AMusic/document/primary%3AMusic%2Ft1.flac';
      final player = FakePlayerService();
      final ctrl = PlaybackController(
        player: player,
        getServer: () => server,
        getClient: () => SubsonicClient(server),
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getLocalAudioPath: (trackId) => trackId == 't1' ? safDocUri : null,
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks([makeTrack('t1')]);

      expect(player.sources, hasLength(1));
      expect(player.sources.first.localPath, safDocUri);
      expect(player.sources.first.uri, safDocUri);
      expect(Uri.parse(player.sources.first.uri).scheme, 'content');
    });
  });

  group('SAF DownloadManager & MethodChannel storage integration', () {
    late Directory stagingRoot;
    late Directory folderA;
    late Directory folderB;
    late AppDatabase db;

    setUp(() async {
      stagingRoot = await Directory.systemTemp.createTemp('kikite_saf_stage_');
      folderA = await Directory.systemTemp.createTemp('kikite_folder_a_');
      folderB = await Directory.systemTemp.createTemp('kikite_folder_b_');
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DownloadFolderService.channel, null);
      await db.close();
      for (final d in [stagingRoot, folderA, folderB]) {
        if (d.existsSync()) {
          await d.delete(recursive: true);
        }
      }
    });

    test('downloads into SAF tree URI via staging file and stores returned content:// document URI', () async {
      final audioPayload = List<int>.generate(2048, (i) => i & 0xFF);
      const safTree =
          'content://com.android.externalstorage.documents/tree/primary%3AKikite';
      String? capturedTreeUri;
      String? capturedRelativePath;
      String? capturedTempFilePath;
      List<int>? capturedTempBytes;

      final dm = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => SubsonicClient(server),
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => safTree,
        resolveStagingRootDir: () async => stagingRoot.path,
        writeSafFile: ({
          required String treeUri,
          required String relativePath,
          required String tempFilePath,
        }) async {
          capturedTreeUri = treeUri;
          capturedRelativePath = relativePath;
          capturedTempFilePath = tempFilePath;
          capturedTempBytes = await File(tempFilePath).readAsBytes();
          return '$treeUri/document/${Uri.encodeComponent(relativePath)}';
        },
        createHttpClient: () => MockClient.streaming((req, _) async {
          return http.StreamedResponse(
            Stream<List<int>>.value(audioPayload),
            200,
            contentLength: audioPayload.length,
          );
        }),
      );
      addTearDown(dm.dispose);

      await dm.bindServer(server);
      await dm.enqueueTracks([makeTrack('saf-1', suffix: 'flac')]);

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline)) {
        final entry = dm.state.tracks['saf-1'];
        if (entry != null && entry.isCompleted) break;
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }

      final completed = dm.state.tracks['saf-1'];
      expect(completed, isNotNull);
      expect(completed!.isCompleted, isTrue);
      expect(capturedTreeUri, safTree);
      expect(capturedRelativePath, 'srv-1/tracks/saf-1.flac');
      expect(capturedTempBytes, audioPayload);
      expect(File(capturedTempFilePath!).existsSync(), isFalse);
      expect(
        completed.localPath,
        '$safTree/document/${Uri.encodeComponent('srv-1/tracks/saf-1.flac')}',
      );
    });

    test('changing download folder keeps existing track path intact and saves new tracks to new folder', () async {
      final audioPayload = List<int>.generate(1024, (i) => (i * 3) & 0xFF);
      var currentRoot = folderA.path;

      final dm = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => SubsonicClient(server),
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => currentRoot,
        createHttpClient: () => MockClient.streaming((req, _) async {
          return http.StreamedResponse(
            Stream<List<int>>.value(audioPayload),
            200,
            contentLength: audioPayload.length,
          );
        }),
      );
      addTearDown(dm.dispose);

      await dm.bindServer(server);
      await dm.enqueueTracks([makeTrack('t-a', suffix: 'mp3')]);

      Future<void> waitForTrack(String id) async {
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (DateTime.now().isBefore(deadline)) {
          if (dm.state.tracks[id]?.isCompleted == true) return;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      }

      await waitForTrack('t-a');
      final pathA = dm.state.localAudioPath('t-a')!;
      expect(pathA.startsWith(folderA.path), isTrue);
      expect(File(pathA).existsSync(), isTrue);

      // Switch folder to folderB and download a second track.
      currentRoot = folderB.path;
      await dm.enqueueTracks([makeTrack('t-b', suffix: 'mp3')]);
      await waitForTrack('t-b');

      // Existing track keeps its original path in folderA; new track is in folderB.
      expect(dm.state.localAudioPath('t-a'), pathA);
      expect(File(pathA).existsSync(), isTrue);
      final pathB = dm.state.localAudioPath('t-b')!;
      expect(pathB.startsWith(folderB.path), isTrue);
      expect(File(pathB).existsSync(), isTrue);
    });

    test('DownloadStorage.deleteFileQuietly delegates content:// URIs to kikite/storage channel', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DownloadFolderService.channel, (call) async {
            calls.add(call);
            if (call.method == 'deleteUri') return true;
            return null;
          });

      const docUri =
          'content://com.android.externalstorage.documents/document/primary%3AMusic%2Fsong.flac';
      await DownloadStorage.deleteFileQuietly(docUri);

      expect(calls, hasLength(1));
      expect(calls.first.method, 'deleteUri');
      expect(calls.first.arguments, {'uri': docUri});
    });
  });

  group('MobileWakeLockService', () {
    test('enables only when supported + enabled + playing, and disables on pause/off/dispose', () async {
      var enableCount = 0;
      var disableCount = 0;
      final svc = MobileWakeLockService(
        enableFn: () async => enableCount++,
        disableFn: () async => disableCount++,
        isSupportedOverride: true,
      );

      // Default off: playing alone does not enable.
      await svc.sync(settingEnabled: false, isPlaying: true);
      expect(svc.isActive, isFalse);
      expect(enableCount, 0);

      // Enabled but paused: does not enable.
      await svc.sync(settingEnabled: true, isPlaying: false);
      expect(svc.isActive, isFalse);
      expect(enableCount, 0);

      // Enabled + playing: enables once.
      await svc.sync(settingEnabled: true, isPlaying: true);
      expect(svc.isActive, isTrue);
      expect(enableCount, 1);

      // Repeated sync with same state is a no-op.
      await svc.sync(settingEnabled: true, isPlaying: true);
      expect(enableCount, 1);

      // Paused: disables.
      await svc.sync(settingEnabled: true, isPlaying: false);
      expect(svc.isActive, isFalse);
      expect(disableCount, 1);

      // Re-enabled, then setting turned off: disables.
      await svc.sync(settingEnabled: true, isPlaying: true);
      expect(enableCount, 2);
      await svc.sync(settingEnabled: false, isPlaying: true);
      expect(svc.isActive, isFalse);
      expect(disableCount, 2);

      // Re-enabled, then disposed: disables.
      await svc.sync(settingEnabled: true, isPlaying: true);
      expect(enableCount, 3);
      await svc.dispose();
      expect(svc.isActive, isFalse);
      expect(disableCount, 3);
    });

    test('is a no-op when unsupported (desktop/web)', () async {
      var enableCount = 0;
      final svc = MobileWakeLockService(
        enableFn: () async => enableCount++,
        disableFn: () async {},
        isSupportedOverride: false,
      );

      await svc.sync(settingEnabled: true, isPlaying: true);
      expect(svc.isActive, isFalse);
      expect(enableCount, 0);
    });
  });
}
