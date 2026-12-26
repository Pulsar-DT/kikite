import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/downloads/download_storage.dart';
import 'package:kikite/core/local_library/local_library_scanner.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/persistence/secure_credential_store.dart';
import 'package:path/path.dart' as p;

Track _makeTrack(String id, {String suffix = 'flac'}) => Track(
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

void main() {
  late Directory tempRoot;
  late AppDatabase db;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('kikite_r1_fixes_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('DownloadManager Round 1 fixes', () {
    const server = ServerConfig(
      id: 'srv-1',
      name: 'Test Server',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      username: 'user',
      credential: 'key',
      isActive: true,
    );

    test(
      'does not spin-loop when client is null and preserves isPaused on updateCachedLyrics',
      () async {
        var clientChecks = 0;
        final manager = DownloadManager(
          db: db,
          getServer: () => server,
          getClient: () {
            clientChecks++;
            return null;
          },
          getQualityPreset: () => AudioQualityPreset.max,
          resolveRootDir: () async => tempRoot.path,
        );
        addTearDown(manager.dispose);

        await manager.bindServer(server);
        await manager.enqueueTracks([_makeTrack('t-spin')]);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        // Without the fix this would spin thousands of microtasks in 100ms.
        expect(clientChecks, lessThan(20));
        expect(manager.state.tracks['t-spin']?.status, DownloadTaskStatus.queued);

        await manager.pauseAll();
        expect(manager.state.isPaused, isTrue);

        await manager.updateCachedLyrics('t-spin', const [
          StructuredLyrics(
            displayArtist: 'Artist',
            displayTitle: 'Track',
            lang: 'en',
            synced: false,
            lines: [LyricLine(value: 'Hello world')],
          ),
        ]);
        expect(manager.state.isPaused, isTrue);
        expect(manager.state.tracks['t-spin']?.hasLyrics, isTrue);
      },
    );

    test(
      'pauseAll followed concurrently by resumeAll while cancelling does not deadlock',
      () async {
        final firstReqStarted = Completer<void>();
        final holdFirstReq = Completer<void>();
        var requestCount = 0;

        final mockServer = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(() => mockServer.close(force: true));

        unawaited(
          mockServer.forEach((req) async {
            requestCount++;
            if (requestCount == 1) {
              req.response.statusCode = HttpStatus.ok;
              req.response.contentLength = 1024;
              req.response.add(List<int>.filled(64, 1));
              await req.response.flush();
              if (!firstReqStarted.isCompleted) firstReqStarted.complete();
              await holdFirstReq.future;
              try {
                await req.response.close();
              } catch (_) {}
            } else {
              req.response.statusCode = HttpStatus.ok;
              final bytes = List<int>.filled(256, 7);
              req.response.contentLength = bytes.length;
              req.response.add(bytes);
              await req.response.close();
            }
          }),
        );

        final srv = ServerConfig(
          id: 'srv-pause',
          name: 'Pause Server',
          baseUrl: 'http://127.0.0.1:${mockServer.port}',
          authMode: AuthMode.apiKey,
          username: 'user',
          credential: 'key',
          isActive: true,
        );
        final subsonicClient = SubsonicClient(
          srv,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );

        final manager = DownloadManager(
          db: db,
          getServer: () => srv,
          getClient: () => subsonicClient,
          getQualityPreset: () => AudioQualityPreset.max,
          resolveRootDir: () async => tempRoot.path,
        );
        addTearDown(manager.dispose);

        await manager.bindServer(srv);
        await manager.enqueueTracks([_makeTrack('t-resume')]);
        await firstReqStarted.future.timeout(const Duration(seconds: 5));

        final pauseFuture = manager.pauseAll();
        // Call resumeAll before pauseAll finishes awaiting the cancelled transfer.
        final resumeFuture = manager.resumeAll();
        if (!holdFirstReq.isCompleted) holdFirstReq.complete();
        await Future.wait([pauseFuture, resumeFuture]);

        // Wait for the transfer to re-pump and complete.
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (DateTime.now().isBefore(deadline)) {
          if (manager.state.isTrackDownloaded('t-resume')) break;
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }

        expect(manager.state.isPaused, isFalse);
        expect(manager.state.isTrackDownloaded('t-resume'), isTrue);
      },
    );

    test(
      'invalid streamUrl refreshes state to failed and throwing isOnWifi falls back safely',
      () async {
        const badServer = ServerConfig(
          id: 'srv-bad',
          name: 'Bad Server',
          baseUrl: 'http://[::1', // invalid URI -> buildStreamUri returns null
          authMode: AuthMode.apiKey,
          username: 'user',
          credential: 'key',
          isActive: true,
        );
        final subsonicClient = SubsonicClient(
          badServer,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );

        final manager = DownloadManager(
          db: db,
          getServer: () => badServer,
          getClient: () => subsonicClient,
          getQualityPreset: () => AudioQualityPreset.max,
          getMobileServerTranscodeProfile: () =>
              const TranscodeProfileSelection(
                id: 'mp3-128',
                format: 'mp3',
                bitRate: 128,
              ),
          isOnWifi: () async => throw StateError('connectivity failed'),
          resolveRootDir: () async => tempRoot.path,
        );
        addTearDown(manager.dispose);

        await manager.bindServer(badServer);
        await manager.enqueueTracks([_makeTrack('t-bad-url')]);

        final deadline = DateTime.now().add(const Duration(seconds: 3));
        while (DateTime.now().isBefore(deadline)) {
          if (manager.state.tracks['t-bad-url']?.status ==
              DownloadTaskStatus.failed) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }

        expect(
          manager.state.tracks['t-bad-url']?.status,
          DownloadTaskStatus.failed,
        );
        expect(manager.state.tracks['t-bad-url']?.format, 'mp3');
      },
    );
  });

  group('DownloadStorage Round 1 fixes', () {
    test(
      'mismatched HTTP 206 Content-Range deletes .part and retries full download',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        final fullPayload = List<int>.generate(64, (i) => (i + 10) & 0xFF);
        var requests = 0;
        var sawRetryWithoutRange = false;
        unawaited(
          server.forEach((req) async {
            requests++;
            final range = req.headers.value(HttpHeaders.rangeHeader);
            if (requests == 1 && range != null) {
              // Malformed/mismatched Content-Range (starts at 0 instead of 20)
              req.response.statusCode = HttpStatus.partialContent;
              req.response.headers.set(
                HttpHeaders.contentRangeHeader,
                'bytes 0-${fullPayload.length - 1}/${fullPayload.length}',
              );
              req.response.contentLength = fullPayload.length;
              req.response.add(fullPayload);
            } else {
              if (range == null) sawRetryWithoutRange = true;
              req.response.statusCode = HttpStatus.ok;
              req.response.contentLength = fullPayload.length;
              req.response.add(fullPayload);
            }
            await req.response.close();
          }),
        );

        final finalPath = p.join(tempRoot.path, 'mismatch.flac');
        final partFile = File('$finalPath.part');
        await partFile.writeAsBytes(List<int>.filled(20, 0xAA), flush: true);

        final client = http.Client();
        addTearDown(client.close);
        final res = await DownloadStorage.downloadToFile(
          client: client,
          uri: Uri.parse('http://127.0.0.1:${server.port}/stream'),
          finalPath: finalPath,
          cancelToken: DownloadTransferCancelToken(),
        );

        expect(requests, 2);
        expect(sawRetryWithoutRange, isTrue);
        expect(res.bytes, fullPayload.length);
        expect(File(finalPath).readAsBytesSync(), fullPayload);
        expect(partFile.existsSync(), isFalse);
      },
    );
  });

  group('AppDatabase local playlist & disabled folder Round 1 fixes', () {
    test(
      'compacts playlist positions after orphaned entry pruning and removes strictly by 0-based index',
      () async {
        await db.upsertLocalFolder(
          LocalFoldersCompanion.insert(
            id: 'f-1',
            name: 'Folder 1',
            path: '/music/f1',
          ),
        );
        for (final id in ['t0', 't1', 't2', 't3']) {
          await db.upsertLocalTrack(
            LocalTracksCompanion.insert(
              id: id,
              folderId: 'f-1',
              filePath: '/music/f1/$id.mp3',
              title: 'Track $id',
              durationSec: const Value(100),
            ),
          );
        }
        await db.upsertLocalPlaylist(
          LocalPlaylistsCompanion.insert(id: 'pl-1', name: 'My Playlist'),
        );
        await db.replaceLocalPlaylistEntries('pl-1', ['t0', 't1', 't2', 't3']);

        // Delete t0 -> orphaned entry removed and remaining positions compacted to 0, 1, 2.
        await db.deleteLocalTrack('t0');
        final entriesAfterDelete = await db.loadLocalPlaylistEntries('pl-1');
        expect(entriesAfterDelete.map((e) => e.trackId).toList(), [
          't1',
          't2',
          't3',
        ]);
        expect(entriesAfterDelete.map((e) => e.position).toList(), [0, 1, 2]);

        // Even if non-contiguous positions exist, removeLocalPlaylistEntryPositions
        // removes strictly by 0-based index (not by stored position column).
        await db.customStatement(
          'UPDATE local_playlist_entries SET position = position + 10 WHERE playlist_id = ?',
          ['pl-1'],
        );
        await db.customStatement(
          'UPDATE local_playlist_entries SET position = position - 9 WHERE playlist_id = ?',
          ['pl-1'],
        );
        // Now rows are: idx 0 (pos 1, t1), idx 1 (pos 2, t2), idx 2 (pos 3, t3).
        // Removing 0-based index 1 should remove ONLY t2, leaving t1 and t3!
        await db.removeLocalPlaylistEntryPositions('pl-1', [1]);
        final remaining = await db.loadLocalPlaylistEntries('pl-1');
        expect(remaining.map((e) => e.trackId).toList(), ['t1', 't3']);
        expect(remaining.map((e) => e.position).toList(), [0, 1]);
      },
    );

    test(
      'loadLocalPlaylistTracks and loadLocalPlaylistSummaries exclude disabled folders',
      () async {
        await db.upsertLocalFolder(
          LocalFoldersCompanion.insert(
            id: 'f-enabled',
            name: 'Enabled',
            path: '/music/enabled',
          ),
        );
        await db.upsertLocalFolder(
          LocalFoldersCompanion.insert(
            id: 'f-disabled',
            name: 'Disabled',
            path: '/music/disabled',
            enabled: const Value(false),
          ),
        );
        await db.upsertLocalTrack(
          LocalTracksCompanion.insert(
            id: 't-dis',
            folderId: 'f-disabled',
            filePath: '/music/disabled/a.mp3',
            title: 'Disabled Track',
            durationSec: const Value(200),
            coverId: const Value('lc_disabled'),
          ),
        );
        await db.upsertLocalTrack(
          LocalTracksCompanion.insert(
            id: 't-en',
            folderId: 'f-enabled',
            filePath: '/music/enabled/b.mp3',
            title: 'Enabled Track',
            durationSec: const Value(120),
            coverId: const Value('lc_enabled'),
          ),
        );
        await db.upsertLocalPlaylist(
          LocalPlaylistsCompanion.insert(id: 'pl-mix', name: 'Mixed'),
        );
        await db.replaceLocalPlaylistEntries('pl-mix', ['t-dis', 't-en']);

        final tracks = await db.loadLocalPlaylistTracks('pl-mix');
        expect(tracks.map((t) => t.id).toList(), ['t-en']);

        final summaries = await db.loadLocalPlaylistSummaries();
        expect(summaries['pl-mix']?.songCount, 1);
        expect(summaries['pl-mix']?.durationSec, 120);
        expect(summaries['pl-mix']?.coverId, 'lc_enabled');
      },
    );

    test(
      'removeLocalPlaylistEntryPositions maps visible indices when disabled folders are present',
      () async {
        await db.upsertLocalFolder(
          LocalFoldersCompanion.insert(
            id: 'f-en',
            name: 'Enabled',
            path: '/music/en',
          ),
        );
        await db.upsertLocalFolder(
          LocalFoldersCompanion.insert(
            id: 'f-dis',
            name: 'Disabled',
            path: '/music/dis',
            enabled: const Value(false),
          ),
        );
        for (final entry in [
          ('t-dis-1', 'f-dis', '/music/dis/1.mp3'),
          ('t-en-1', 'f-en', '/music/en/1.mp3'),
          ('t-dis-2', 'f-dis', '/music/dis/2.mp3'),
          ('t-en-2', 'f-en', '/music/en/2.mp3'),
          ('t-en-3', 'f-en', '/music/en/3.mp3'),
        ]) {
          await db.upsertLocalTrack(
            LocalTracksCompanion.insert(
              id: entry.$1,
              folderId: entry.$2,
              filePath: entry.$3,
              title: entry.$1,
            ),
          );
        }
        await db.upsertLocalPlaylist(
          LocalPlaylistsCompanion.insert(id: 'pl-dis', name: 'Mixed'),
        );
        await db.replaceLocalPlaylistEntries('pl-dis', [
          't-dis-1',
          't-en-1',
          't-dis-2',
          't-en-2',
          't-en-3',
        ]);

        // Visible tracks are [t-en-1 (0), t-en-2 (1), t-en-3 (2)].
        // Removing visible indices 0 and 2 must remove t-en-1 and t-en-3 while
        // preserving disabled-folder entries t-dis-1 and t-dis-2.
        await db.removeLocalPlaylistEntryPositions('pl-dis', [0, 2]);

        final afterVisibleRemove = await db.loadLocalPlaylistEntries('pl-dis');
        expect(
          afterVisibleRemove.map((e) => e.trackId).toList(),
          ['t-dis-1', 't-dis-2', 't-en-2'],
        );
        expect(
          afterVisibleRemove.map((e) => e.position).toList(),
          [0, 1, 2],
        );
        final visibleAfter = await db.loadLocalPlaylistTracks('pl-dis');
        expect(visibleAfter.map((t) => t.id).toList(), ['t-en-2']);

        // With includeDisabledFolders: true, index 0 removes t-dis-1.
        await db.removeLocalPlaylistEntryPositions(
          'pl-dis',
          [0],
          includeDisabledFolders: true,
        );
        final afterIncludeDisabled = await db.loadLocalPlaylistEntries('pl-dis');
        expect(
          afterIncludeDisabled.map((e) => e.trackId).toList(),
          ['t-dis-2', 't-en-2'],
        );
        expect(
          afterIncludeDisabled.map((e) => e.position).toList(),
          [0, 1],
        );
      },
    );
  });

  group('LocalLibraryScanner Round 1 fixes', () {
    test(
      'queues concurrent scanFolder requests and prunes unreferenced cover cache files',
      () async {
        final dirA = Directory(p.join(tempRoot.path, 'folderA'))..createSync();
        final dirB = Directory(p.join(tempRoot.path, 'folderB'))..createSync();
        final coverCacheDir = Directory(p.join(tempRoot.path, 'local_cover_cache'))
          ..createSync();

        File(p.join(dirA.path, 'a.mp3')).writeAsBytesSync([0xFF, 0xFB, 0x90, 0x00]);
        File(p.join(dirB.path, 'b.mp3')).writeAsBytesSync([0xFF, 0xFB, 0x90, 0x00]);
        final staleCover = File(p.join(coverCacheDir.path, 'lc_stale.jpg'))
          ..writeAsBytesSync([1, 2, 3, 4]);

        final scanner = LocalLibraryScanner(
          db,
          coverCacheDirPath: coverCacheDir.path,
        );
        final folderA = await scanner.addFolder(dirA.path, name: 'A');
        final folderB = await scanner.addFolder(dirB.path, name: 'B');

        final scanAFuture = scanner.scanFolder(folderA);
        final scanBFuture = scanner.scanFolder(folderB);
        await Future.wait([scanAFuture, scanBFuture]);

        final tracks = await db.loadLocalTracks();
        expect(tracks.length, 2);
        expect(staleCover.existsSync(), isFalse);

        // Recreate a cover cache file, then verify clearLocalLibrary prunes it.
        final orphanCover = File(p.join(coverCacheDir.path, 'lc_orphan.jpg'))
          ..writeAsBytesSync([5, 6, 7, 8]);
        await scanner.clearLocalLibrary();
        expect(await db.loadLocalTracks(includeDisabledFolders: true), isEmpty);
        expect(orphanCover.existsSync(), isFalse);
      },
    );
  });

  group('SecureCredentialStore atomic overwrite Round 1 fix', () {
    test('overwrites existing vault atomically without losing secrets', () async {
      final vaultDir = Directory(p.join(tempRoot.path, 'vault'));
      final store = createDefaultSecureCredentialStore(overrideDir: vaultDir);
      await store.write('srv-a', 'secret-1');
      await store.write('srv-a', 'secret-2');
      await store.write('srv-b', 'secret-b');

      // Re-open fresh instance against the same directory.
      final reloaded = createDefaultSecureCredentialStore(overrideDir: vaultDir);
      expect(await reloaded.read('srv-a'), 'secret-2');
      expect(await reloaded.read('srv-b'), 'secret-b');
    });
  });
}
