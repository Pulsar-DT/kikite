import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cache/audio_stream_cache.dart';
import 'package:kikite/core/desktop/desktop_coordinator.dart';
import 'package:kikite/core/desktop/desktop_media_controls.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';
import 'package:kikite/core/desktop/linux_sni_tray.dart';
import 'package:kikite/core/desktop/mpris_service.dart';
import 'package:kikite/core/desktop/wake_lock_service.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/sessions/session_sse_watchdog.dart';
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

class _RecordingMediaControls implements DesktopMediaControls {
  final List<MprisPlayerSnapshot> snapshots = [];

  @override
  Future<void> start() async {}

  @override
  Future<void> updateSnapshot(
    MprisPlayerSnapshot snapshot, {
    bool seeked = false,
  }) async {
    snapshots.add(snapshot);
  }

  @override
  Future<void> dispose() async {}
}

class _NoopWakeLock extends DesktopWakeLockService {
  @override
  Future<void> setActive(bool active) async {}

  @override
  Future<void> dispose() async {}
}

class _NoopDiscordRpc extends DiscordRpcService {
  @override
  Future<void> update({
    required DiscordRpcConfig config,
    required Track? track,
    required bool playing,
    required Duration position,
    required Duration duration,
    String? artUrl,
    DiscordSessionInfo? session,
  }) async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioStreamCache active-track LRU protection', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'kikite_lru_protect_test_',
      );
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('never evicts protected active key and reclaims once unprotected', () async {
      var clock = DateTime.utc(2026, 1, 1, 12, 0, 0);
      DateTime nextTick() {
        clock = clock.add(const Duration(seconds: 10));
        return clock;
      }

      final client = MockClient.streaming((request, _) async {
        final bytes = Uint8List(100);
        return http.StreamedResponse(
          Stream<List<int>>.value(bytes),
          200,
          contentLength: bytes.length,
          headers: {'content-type': 'audio/ogg'},
        );
      });

      final cache = AudioStreamCache(
        maxBytes: 250, // fits 2 x 100B
        overrideDir: tempDir,
        client: client,
        now: nextTick,
        touchThrottle: Duration.zero,
      );
      addTearDown(cache.dispose);

      final keyA = AudioStreamCache.computeCacheKey(
        serverId: 'srv',
        trackId: 'A',
        format: 'opus',
        maxBitRate: 192,
      );
      final keyB = AudioStreamCache.computeCacheKey(
        serverId: 'srv',
        trackId: 'B',
        format: 'opus',
        maxBitRate: 192,
      );
      final keyC = AudioStreamCache.computeCacheKey(
        serverId: 'srv',
        trackId: 'C',
        format: 'opus',
        maxBitRate: 192,
      );

      final pathA = await cache.prefetch(
        keyA,
        Uri.parse('https://music.example.com/rest/stream.view?id=A'),
        fileExtension: 'opus',
      );
      final pathB = await cache.prefetch(
        keyB,
        Uri.parse('https://music.example.com/rest/stream.view?id=B'),
        fileExtension: 'opus',
      );
      expect(pathA, isNotNull);
      expect(pathB, isNotNull);

      // Protect A (the oldest/LRU entry) as currently playing.
      cache.setProtectedKeys({keyA});

      // Prefetch C -> total 300 > 250. Normally A would be evicted as LRU,
      // but because A is protected, B must be evicted instead!
      final pathC = await cache.prefetch(
        keyC,
        Uri.parse('https://music.example.com/rest/stream.view?id=C'),
        fileExtension: 'opus',
      );
      expect(pathC, isNotNull);
      expect(File(pathA!).existsSync(), isTrue);
      expect(cache.getCachedPathSync(keyA), equals(pathA));
      expect(File(pathB!).existsSync(), isFalse);
      expect(cache.getCachedPathSync(keyB), isNull);
      expect(File(pathC!).existsSync(), isTrue);

      // Lower maxBytes below A's size: A still survives while protected, C is evicted.
      cache.setMaxBytes(50);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(File(pathA).existsSync(), isTrue);
      expect(File(pathC).existsSync(), isFalse);
      expect(await cache.entryCount(), 1);

      // Unprotect A -> pending over-budget bytes are immediately reclaimed.
      cache.setProtectedKeys(const {});
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(await cache.entryCount(), 0);
      expect(File(pathA).existsSync(), isFalse);
    });

    test('PlaybackController keeps current track cache key protected', () async {
      final protectedHistory = <Set<String>>[];
      const server = ServerConfig(
        id: 'srv-1',
        name: 'Server',
        baseUrl: 'http://127.0.0.1:4533',
        authMode: AuthMode.apiKey,
        username: 'alice',
        credential: 'secret',
        isActive: true,
      );
      final fakePlayer = FakePlayerService();
      final ctrl = PlaybackController(
        player: fakePlayer,
        getServer: () => server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.opus192,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
        setProtectedAudioCacheKeys: (keys) => protectedHistory.add(Set.of(keys)),
      );
      addTearDown(ctrl.dispose);

      const t1 = Track(id: 't1', title: 'One', artist: 'Artist', duration: 120);
      const t2 = Track(id: 't2', title: 'Two', artist: 'Artist', duration: 120);

      await ctrl.playTracks([t1, t2]);

      final expectedT1 = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 't1',
        format: 'opus',
        maxBitRate: 192,
      );
      expect(protectedHistory, isNotEmpty);
      expect(protectedHistory.last, contains(expectedT1));

      await ctrl.next();
      final expectedT2 = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 't2',
        format: 'opus',
        maxBitRate: 192,
      );
      expect(protectedHistory.last, contains(expectedT2));
      expect(protectedHistory.last, isNot(contains(expectedT1)));
    });
  });

  group('DownloadManager transcode profile consistency', () {
    late Directory tempRoot;
    late AppDatabase db;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('kikite_dl_prof_test_');
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('persists and executes mobileServerProfile consistently when off Wi-Fi', () async {
      const server = ServerConfig(
        id: 'srv-1',
        name: 'Test Server',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        username: 'alice',
        credential: 'secret',
        isActive: true,
      );
      const wifiProfile = TranscodeProfileSelection(
        id: 'prof-opus-256',
        format: 'opus',
        bitRate: 256,
      );
      const mobileProfile = TranscodeProfileSelection(
        id: 'prof-aac-96',
        format: 'aac',
        bitRate: 96,
      );
      const track = Track(
        id: 'tr-1',
        title: 'Cellular Track',
        artist: 'Artist',
        suffix: 'flac',
        bitRate: 1000,
        duration: 180,
      );

      final capturedUris = <Uri>[];
      final downloadDone = Completer<void>();
      final httpClient = MockClient.streaming((req, _) async {
        capturedUris.add(req.url);
        final payload = Uint8List.fromList(List<int>.filled(64, 0x33));
        return http.StreamedResponse(
          Stream<List<int>>.value(payload),
          200,
          contentLength: payload.length,
          headers: {'content-type': 'audio/aac'},
        );
      });
      final subsonicClient = SubsonicClient(server, httpClient: httpClient);

      final dm = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => subsonicClient,
        getQualityPreset: () => AudioQualityPreset.max,
        getServerTranscodeProfile: () => wifiProfile,
        getMobileServerTranscodeProfile: () => mobileProfile,
        wifiOnlyDownloads: false,
        isOnWifi: () async => false,
        resolveRootDir: () async => tempRoot.path,
        createHttpClient: () => httpClient,
        onStateChanged: (state) {
          if (state.tracks['tr-1']?.isCompleted == true &&
              !downloadDone.isCompleted) {
            downloadDone.complete();
          }
        },
      );
      addTearDown(dm.dispose);

      await dm.bindServer(server);
      await dm.enqueueTracks([track]);
      await downloadDone.future.timeout(const Duration(seconds: 5));

      final entry = dm.state.tracks['tr-1']!;
      expect(entry.qualityPreset, mobileProfile.encode());
      expect(entry.format, 'aac');
      expect(entry.bitRate, 96);
      expect(entry.localPath, endsWith('.m4a'));
      expect(File(entry.localPath).existsSync(), isTrue);

      final streamReq = capturedUris.firstWhere(
        (u) => u.path.contains('stream'),
      );
      expect(streamReq.queryParameters['format'], 'aac');
      expect(streamReq.queryParameters['maxBitRate'], '96');
    });

    test('uses serverProfile consistently when on Wi-Fi', () async {
      const server = ServerConfig(
        id: 'srv-1',
        name: 'Test Server',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        username: 'alice',
        credential: 'secret',
        isActive: true,
      );
      const wifiProfile = TranscodeProfileSelection(
        id: 'prof-opus-256',
        format: 'opus',
        bitRate: 256,
      );
      const mobileProfile = TranscodeProfileSelection(
        id: 'prof-aac-96',
        format: 'aac',
        bitRate: 96,
      );
      const track = Track(
        id: 'tr-2',
        title: 'WiFi Track',
        artist: 'Artist',
        suffix: 'flac',
        bitRate: 1000,
        duration: 180,
      );

      final capturedUris = <Uri>[];
      final downloadDone = Completer<void>();
      final httpClient = MockClient.streaming((req, _) async {
        capturedUris.add(req.url);
        final payload = Uint8List.fromList(List<int>.filled(64, 0x44));
        return http.StreamedResponse(
          Stream<List<int>>.value(payload),
          200,
          contentLength: payload.length,
          headers: {'content-type': 'audio/ogg'},
        );
      });
      final subsonicClient = SubsonicClient(server, httpClient: httpClient);

      final dm = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => subsonicClient,
        getQualityPreset: () => AudioQualityPreset.max,
        getServerTranscodeProfile: () => wifiProfile,
        getMobileServerTranscodeProfile: () => mobileProfile,
        wifiOnlyDownloads: false,
        isOnWifi: () async => true,
        resolveRootDir: () async => tempRoot.path,
        createHttpClient: () => httpClient,
        onStateChanged: (state) {
          if (state.tracks['tr-2']?.isCompleted == true &&
              !downloadDone.isCompleted) {
            downloadDone.complete();
          }
        },
      );
      addTearDown(dm.dispose);

      await dm.bindServer(server);
      await dm.enqueueTracks([track]);
      await downloadDone.future.timeout(const Duration(seconds: 5));

      final entry = dm.state.tracks['tr-2']!;
      expect(entry.qualityPreset, wifiProfile.encode());
      expect(entry.format, 'opus');
      expect(entry.bitRate, 256);
      expect(entry.localPath, endsWith('.opus'));

      final streamReq = capturedUris.firstWhere(
        (u) => u.path.contains('stream'),
      );
      expect(streamReq.queryParameters['format'], 'opus');
      expect(streamReq.queryParameters['maxBitRate'], '256');
    });
  });

  group('SseInactivityWatchdog', () {
    test('fires TimeoutException on silence, resets on activity, and stops on dispose', () async {
      final fired = <TimeoutException>[];
      final watchdog = SseInactivityWatchdog(
        timeout: const Duration(milliseconds: 120),
        onTimeout: fired.add,
      );
      addTearDown(watchdog.dispose);

      watchdog.reset();
      expect(watchdog.isActive, isTrue);

      // Keep resetting before deadline so it does not fire.
      await Future<void>.delayed(const Duration(milliseconds: 70));
      watchdog.reset();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(fired, isEmpty);

      // Let it go silent past the 120ms timeout.
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(fired, hasLength(1));
      expect(fired.first.duration, const Duration(milliseconds: 120));

      // Dispose prevents further timeouts.
      watchdog.reset();
      watchdog.dispose();
      expect(watchdog.isActive, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(fired, hasLength(1));
    });

    test('is a no-op when timeout is null or zero', () async {
      var called = false;
      final wNull = SseInactivityWatchdog(
        timeout: null,
        onTimeout: (_) => called = true,
      );
      wNull.reset();
      expect(wNull.isActive, isFalse);

      final wZero = SseInactivityWatchdog(
        timeout: Duration.zero,
        onTimeout: (_) => called = true,
      );
      wZero.reset();
      expect(wZero.isActive, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(called, isFalse);
    });
  });

  group('LinuxSniTrayService menu layout, state updates, and events', () {
    test('exports SNI properties, updates DBusMenu layout, and dispatches actions', () async {
      final events = <String>[];
      final sni = LinuxSniTrayService(
        iconName: 'kikite',
        iconThemePath: '/tmp/icons',
        handlers: LinuxSniTrayHandlers(
          onPlayPause: () async => events.add('playPause'),
          onPrevious: () async => events.add('previous'),
          onNext: () async => events.add('next'),
          onToggleFavorite: () async => events.add('toggleFavorite'),
          onToggleWindow: () async => events.add('toggleWindow'),
          onQuit: () async => events.add('quit'),
        ),
      );
      addTearDown(sni.dispose);

      final itemObj = sni.createItemDBusObjectForTesting();
      final menuObj = sni.createMenuDBusObjectForTesting();

      // Check StatusNotifierItem properties
      final idResp = await itemObj.getProperty(
        LinuxSniTrayService.itemInterface,
        'Id',
      );
      expect(idResp, isA<DBusGetPropertyResponse>());
      expect(
        ((idResp as DBusGetPropertyResponse).returnValues.first as DBusVariant)
            .value,
        const DBusString('kikite'),
      );

      final menuPathResp = await itemObj.getProperty(
        LinuxSniTrayService.itemInterface,
        'Menu',
      );
      expect(
        ((menuPathResp as DBusGetPropertyResponse).returnValues.first
                as DBusVariant)
            .value,
        DBusObjectPath(LinuxSniTrayService.menuObjectPath),
      );

      // Update state -> playing starred track, hidden window
      expect(sni.revision, 1);
      await sni.updateState(
        const LinuxSniTrayState(
          nowPlaying: 'Midnight City — M83',
          hasTrack: true,
          playing: true,
          isStarred: true,
          canStar: true,
          windowVisible: false,
        ),
      );
      expect(sni.revision, 2);

      // Verify GetLayout returns revision + all expected menu items
      final layoutResp = await menuObj.handleMethodCall(
        DBusMethodCall(
          sender: ':1.99',
          interface: LinuxSniTrayService.menuInterface,
          name: 'GetLayout',
          values: [
            const DBusInt32(0),
            const DBusInt32(-1),
            DBusArray.string(const []),
          ],
        ),
      );
      expect(layoutResp, isA<DBusMethodSuccessResponse>());
      final vals = (layoutResp as DBusMethodSuccessResponse).returnValues;
      expect((vals[0] as DBusUint32).value, 2);
      final rootStruct = vals[1] as DBusStruct;
      final children = (rootStruct.children[2] as DBusArray).children;

      Map<int, Map<String, DBusValue>> extractById(List<DBusValue> nodes) {
        final out = <int, Map<String, DBusValue>>{};
        for (final node in nodes) {
          final inner = (node as DBusVariant).value as DBusStruct;
          final id = (inner.children[0] as DBusInt32).value;
          final dict = (inner.children[1] as DBusDict).children;
          out[id] = {
            for (final entry in dict.entries)
              (entry.key as DBusString).value:
                  (entry.value as DBusVariant).value,
          };
        }
        return out;
      }

      final byId = extractById(children);
      expect(
        byId[LinuxSniTrayService.menuIdNowPlaying]?['label'],
        const DBusString('Midnight City — M83'),
      );
      expect(
        byId[LinuxSniTrayService.menuIdNowPlaying]?['enabled'],
        const DBusBoolean(false),
      );
      expect(
        byId[LinuxSniTrayService.menuIdPlayPause]?['label'],
        const DBusString('Pause'),
      );
      expect(
        byId[LinuxSniTrayService.menuIdPrevious]?['label'],
        const DBusString('Previous Track'),
      );
      expect(
        byId[LinuxSniTrayService.menuIdNext]?['label'],
        const DBusString('Next Track'),
      );
      expect(
        byId[LinuxSniTrayService.menuIdToggleFavorite]?['label'],
        const DBusString('Remove from Favorites'),
      );
      expect(
        byId[LinuxSniTrayService.menuIdShowHide]?['label'],
        const DBusString('Show Kikite'),
      );
      expect(
        byId[LinuxSniTrayService.menuIdQuit]?['label'],
        const DBusString('Quit'),
      );

      // Dispatch clicks via DBusMenu Event & SNI Activate/SecondaryActivate
      Future<void> clickMenu(int id) async {
        final res = await menuObj.handleMethodCall(
          DBusMethodCall(
            sender: ':1.99',
            interface: LinuxSniTrayService.menuInterface,
            name: 'Event',
            values: [
              DBusInt32(id),
              const DBusString('clicked'),
              const DBusVariant(DBusString('')),
              const DBusUint32(0),
            ],
          ),
        );
        expect(res, isA<DBusMethodSuccessResponse>());
      }

      await clickMenu(LinuxSniTrayService.menuIdPlayPause);
      await clickMenu(LinuxSniTrayService.menuIdPrevious);
      await clickMenu(LinuxSniTrayService.menuIdNext);
      await clickMenu(LinuxSniTrayService.menuIdToggleFavorite);
      await clickMenu(LinuxSniTrayService.menuIdShowHide);
      await clickMenu(LinuxSniTrayService.menuIdQuit);

      await itemObj.handleMethodCall(
        DBusMethodCall(
          sender: ':1.99',
          interface: LinuxSniTrayService.itemInterface,
          name: 'Activate',
          values: const [DBusInt32(0), DBusInt32(0)],
        ),
      );
      await itemObj.handleMethodCall(
        DBusMethodCall(
          sender: ':1.99',
          interface: LinuxSniTrayService.itemInterface,
          name: 'SecondaryActivate',
          values: const [DBusInt32(0), DBusInt32(0)],
        ),
      );

      expect(events, [
        'playPause',
        'previous',
        'next',
        'toggleFavorite',
        'toggleWindow',
        'quit',
        'toggleWindow',
        'playPause',
      ]);
    });
  });

  group('DesktopIntegrationCoordinator offline cover & ChannelDesktopMediaControls', () {
    test('falls back to local downloaded cover art when offline / without server', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'kikite_desktop_cover_test_',
      );
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      final localCover = File(p.join(tempDir.path, 'cover.jpg'));
      await localCover.writeAsBytes(const [0xFF, 0xD8, 0xFF, 0xD9]);

      final fakePlayer = FakePlayerService();
      final ctrl = PlaybackController(
        player: fakePlayer,
        getServer: () => null,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
        getLocalAudioPath: (id) =>
            id == 'tr-off' ? p.join(tempDir.path, 'tr-off.flac') : null,
      );
      addTearDown(ctrl.dispose);

      final recordingMedia = _RecordingMediaControls();
      final coordinator = DesktopIntegrationCoordinator(
        controller: ctrl,
        getActiveServer: () => null, // Offline / no active server
        getLocalCoverPath: (track) =>
            track.id == 'tr-off' ? localCover.path : null,
        mediaControls: recordingMedia,
        wakeLock: _NoopWakeLock(),
        discordRpc: _NoopDiscordRpc(),
        enabled: true,
      );
      addTearDown(coordinator.dispose);

      await coordinator.start();
      const offlineTrack = Track(
        id: 'tr-off',
        title: 'Offline Song',
        artist: 'Offline Artist',
        coverArt: 'cv-off',
        duration: 200,
      );
      await ctrl.playTrack(offlineTrack);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final withTrack = recordingMedia.snapshots
          .where((s) => s.track?.id == 'tr-off')
          .toList();
      expect(withTrack, isNotEmpty);
      expect(withTrack.last.artUrl, Uri.file(localCover.path).toString());
    });

    test('ChannelDesktopMediaControls handles shuffle, repeat, and favorite callbacks', () async {
      const channel = MethodChannel(ChannelDesktopMediaControls.channelName);
      final outgoing = <(String, Object?)>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            outgoing.add((call.method, call.arguments));
            return true;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      bool? receivedShuffle;
      RepeatMode? receivedRepeat;
      var favoriteCount = 0;

      final controls = ChannelDesktopMediaControls(
        isSupportedOverride: true,
        handlers: MprisCommandHandlers(
          onPlay: () async {},
          onPause: () async {},
          onPlayPause: () async {},
          onStop: () async {},
          onNext: () async {},
          onPrevious: () async {},
          onSeekBy: (_) async {},
          onSetPosition: (_) async {},
          onSetVolume: (_) async {},
          onSetShuffle: (v) async => receivedShuffle = v,
          onSetLoopStatus: (m) async => receivedRepeat = m,
          onToggleFavorite: () async => favoriteCount++,
        ),
      );
      addTearDown(controls.dispose);

      await controls.start();
      await controls.updateSnapshot(
        const MprisPlayerSnapshot(
          track: Track(
            id: 't1',
            title: 'Song',
            artist: 'Artist',
            starred: '2026-01-01T00:00:00Z',
          ),
          playing: true,
          shuffled: true,
          repeatMode: RepeatMode.all,
        ),
      );

      final updateCall = outgoing.firstWhere((c) => c.$1 == 'updateMetadata');
      final payload = Map<String, dynamic>.from(updateCall.$2! as Map);
      expect(payload['shuffled'], isTrue);
      expect(payload['repeatMode'], 'Playlist');
      expect(payload['isStarred'], isTrue);

      const codec = StandardMethodCodec();
      Future<void> sendNative(String method, Object? arg) =>
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .handlePlatformMessage(
                channel.name,
                codec.encodeMethodCall(MethodCall(method, arg)),
                (_) {},
              );

      await sendNative('setShuffle', true);
      await sendNative('setRepeatMode', 'Track');
      await sendNative('toggleFavorite', null);

      expect(receivedShuffle, isTrue);
      expect(receivedRepeat, RepeatMode.one);
      expect(favoriteCount, 1);
    });
  });
}
