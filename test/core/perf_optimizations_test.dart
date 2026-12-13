import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('DownloadsState O(1) precomputation', () {
    test('indexes cover paths by coverArt, track.id, and al-albumId and memoizes lists', () {
      final now = DateTime(2026, 12, 13, 12, 0);
      final t1 = const Track(
        id: 'tr-1',
        title: 'First',
        albumId: 'alb-1',
        coverArt: 'cv-1',
      );
      final t2 = const Track(
        id: 'tr-2',
        title: 'Second',
        albumId: 'alb-2',
        coverArt: 'cv-2',
      );
      final state = DownloadsState.precomputed(
        serverId: 'srv-1',
        tracks: {
          'tr-1': OfflineTrackEntry(
            track: t1,
            status: DownloadTaskStatus.completed,
            localPath: '/nonexistent/tr-1.flac',
            coverPath: '/nonexistent/cv-1.img',
            lyricsJson: null,
            qualityPreset: 'max',
            format: 'flac',
            bitRate: 900,
            fileBytes: 12345,
            bytesReceived: 12345,
            totalBytes: 12345,
            addedAt: now,
            lastPlayedAt: now,
          ),
          'tr-2': OfflineTrackEntry(
            track: t2,
            status: DownloadTaskStatus.downloading,
            localPath: '/nonexistent/tr-2.flac',
            coverPath: null,
            lyricsJson: null,
            qualityPreset: 'max',
            format: 'flac',
            bitRate: 900,
            fileBytes: 0,
            bytesReceived: 500,
            totalBytes: 1000,
            addedAt: now.add(const Duration(seconds: 1)),
            lastPlayedAt: now,
          ),
        },
      );

      expect(state.tracks['tr-1']!.isCompleted, isTrue);
      expect(state.localCoverPathFor('cv-1'), '/nonexistent/cv-1.img');
      expect(state.localCoverPathFor('tr-1'), '/nonexistent/cv-1.img');
      expect(state.localCoverPathFor('al-alb-1'), '/nonexistent/cv-1.img');
      expect(state.localCoverPathFor('cv-missing'), isNull);

      expect(identical(state.allList, state.allList), isTrue);
      expect(identical(state.completedTracks, state.completedTracks), isTrue);
      expect(identical(state.activeTransfers, state.activeTransfers), isTrue);
      expect(state.completedTracks, hasLength(1));
      expect(state.activeTransfers, hasLength(1));
      expect(state.totalCompletedBytes, 12345);

      final flagged = state.copyWithFlags(waitingForWifi: true);
      expect(flagged.waitingForWifi, isTrue);
      expect(identical(flagged.coverPathByKey, state.coverPathByKey), isTrue);
    });
  });

  group('AppDatabase batched download operations', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('upsertDownloadedTracks, resetInterruptedDownloads, hasCoverPathReference, and deleteDownloadedTracks', () async {
      await db.upsertDownloadedTracks([
        DownloadedTracksCompanion.insert(
          serverId: 's1',
          trackId: 't1',
          title: 'One',
          trackJson: '{}',
          status: const Value('downloading'),
          coverPath: const Value('/tmp/c1.img'),
        ),
        DownloadedTracksCompanion.insert(
          serverId: 's1',
          trackId: 't2',
          title: 'Two',
          trackJson: '{}',
          status: const Value('completed'),
          coverPath: const Value('/tmp/c1.img'),
        ),
      ]);

      final resetCount = await db.resetInterruptedDownloads('s1');
      expect(resetCount, 1);
      final t1Row = await db.getDownloadedTrack('s1', 't1');
      expect(t1Row?.status, 'queued');

      expect(await db.hasCoverPathReference('s1', '/tmp/c1.img'), isTrue);
      expect(await db.hasCoverPathReference('s1', '/tmp/other.img'), isFalse);

      await db.deleteDownloadedTracks('s1', ['t1', 't2']);
      expect(await db.loadDownloadedTracks('s1'), isEmpty);
      expect(await db.hasCoverPathReference('s1', '/tmp/c1.img'), isFalse);
    });
  });

  group('QueueState.hasUpNext & large queue GET sync cap', () {
    test('hasUpNext reflects remaining items in O(1)', () {
      final engine = QueueEngine();
      final tracks = [
        const Track(id: 'a', title: 'A'),
        const Track(id: 'b', title: 'B'),
      ];
      final q0 = engine.replaceQueue(tracks, startIndex: 0);
      expect(q0.hasUpNext, isTrue);
      final q1 = engine.replaceQueue(tracks, startIndex: 1);
      expect(q1.hasUpNext, isFalse);
      expect(const QueueState().hasUpNext, isFalse);
    });

    test('syncQueueToServer caps GET payload to 500 tracks centered on currentIndex', () async {
      const server = ServerConfig(
        id: 'srv-get',
        name: 'Classic Server',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        username: 'u',
        credential: 'k',
      );
      List<String> sentIds = const [];
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/rest/savePlayQueue.view')) {
          sentIds = req.url.queryParametersAll['id'] ?? const [];
          return http.Response(
            jsonEncode({'subsonic-response': {'status': 'ok'}}),
            200,
          );
        }
        return http.Response(
          jsonEncode({'subsonic-response': {'status': 'ok'}}),
          200,
        );
      });
      final client = SubsonicClient(
        server,
        httpClient: mockHttp,
        preferFormPost: false,
      );
      addTearDown(client.close);

      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final ctrl = PlaybackController(
        player: fakePlayer,
        getServer: () => server,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getIndexBasedQueueEnabled: () => false,
      );
      addTearDown(ctrl.dispose);

      final tracks = [
        for (var i = 0; i < 800; i++) Track(id: 't-$i', title: 'Track $i'),
      ];
      await ctrl.playTracks(tracks, startIndex: 400);
      final ok = await ctrl.syncQueueToServer(force: true);

      expect(ok, isTrue);
      expect(sentIds, hasLength(500));
      expect(sentIds.first, 't-150');
      expect(sentIds.last, 't-649');
      expect(sentIds.contains('t-400'), isTrue);
    });
  });
}
