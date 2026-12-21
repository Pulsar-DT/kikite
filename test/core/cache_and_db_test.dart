import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/cache/server_cache.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/persistence/secure_credential_store.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ServerCache', () {
    test('namespaces keys per server, expires on TTL, and evicts LRU', () {
      var now = DateTime(2026, 12, 6, 12, 0);
      final cache = ServerCache(
        defaultTtl: const Duration(minutes: 5),
        maxEntries: 2,
        clock: () => now,
      );

      cache.set('s1', 'album', 'Alpha');
      cache.set('s2', 'album', 'Beta');
      expect(cache.get<String>('s1', 'album'), 'Alpha');
      expect(cache.get<String>('s2', 'album'), 'Beta');

      cache.set('s1', 'other', 'Gamma');
      expect(cache.get<String>('s1', 'album'), isNull);
      expect(cache.get<String>('s2', 'album'), 'Beta');

      now = now.add(const Duration(minutes: 6));
      expect(cache.get<String>('s2', 'album'), isNull);

      cache.set('s1', 'k1', 1);
      cache.set('s2', 'k1', 2);
      cache.invalidateServer('s1');
      expect(cache.get<int>('s1', 'k1'), isNull);
      expect(cache.get<int>('s2', 'k1'), 2);
    });
  });

  group('AppDatabase (Drift)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('persists multiple servers and switches active cleanly', () async {
      await db.upsertServer(
        const ServerConfig(
          id: 's1',
          name: 'Home Onzoku',
          baseUrl: 'http://127.0.0.1:4500',
          authMode: AuthMode.apiKey,
          credential: 'k1',
          isAdmin: true,
          serverType: 'Onzoku',
          onzokuVersion: '1',
          extensions: [OpenSubsonicExtension(name: 'onzoku/v1', versions: [1])],
        ),
      );
      await db.upsertServer(
        const ServerConfig(
          id: 's2',
          name: 'Remote',
          baseUrl: 'https://music.example.com',
          authMode: AuthMode.token,
          username: 'alice',
          credential: 'pw',
        ),
      );
      await db.setActiveServer('s2');

      final loaded = await db.loadServers();
      expect(loaded, hasLength(2));
      final home = loaded.firstWhere((s) => s.id == 's1');
      final remote = loaded.firstWhere((s) => s.id == 's2');
      expect(home.isActive, isFalse);
      expect(home.canOpenAdmin, isTrue);
      expect(remote.isActive, isTrue);

      await db.deleteServer('s2');
      expect(await db.loadServers(), hasLength(1));
    });

    test('caps app_logs ring buffer at maxEntries', () async {
      for (var i = 0; i < 6; i++) {
        await db.insertAppLog('warn', 'msg-$i', maxEntries: 3);
      }
      final rows = await db.loadAppLogs();
      expect(rows, hasLength(3));
      expect(rows.first.message, 'msg-5');
      expect(rows.last.message, 'msg-3');
    });

    test('persists, updates, deletes, and clears UiCacheEntries by server', () async {
      expect(await db.readUiCache('s1', 'homeFeed'), isNull);

      await db.writeUiCache('s1', 'homeFeed', '{"v":1}');
      await db.writeUiCache('s1', 'quickPicks', '["p1"]');
      await db.writeUiCache('s1::sort=newest', 'libraryOverview', '{"albums":[]}');
      await db.writeUiCache('s2', 'homeFeed', '{"v":9}');
      await db.writeUiCache('s2::sort=newest', 'libraryOverview', '{"albums":["a"]}');

      final initial = await db.readUiCache('s1', 'homeFeed');
      expect(initial, isNotNull);
      expect(initial!.payloadJson, '{"v":1}');

      // Upsert overwrites existing payload.
      await db.writeUiCache('s1', 'homeFeed', '{"v":2}');
      expect((await db.readUiCache('s1', 'homeFeed'))?.payloadJson, '{"v":2}');

      // Single-key delete only removes that scope/key pair.
      await db.deleteUiCache('s1', 'quickPicks');
      expect(await db.readUiCache('s1', 'quickPicks'), isNull);
      expect((await db.readUiCache('s1', 'homeFeed'))?.payloadJson, '{"v":2}');

      // Server clear removes exact server scope and `serverId::*` sub-scopes only.
      await db.clearUiCacheForServer('s1');
      expect(await db.readUiCache('s1', 'homeFeed'), isNull);
      expect(await db.readUiCache('s1::sort=newest', 'libraryOverview'), isNull);
      expect((await db.readUiCache('s2', 'homeFeed'))?.payloadJson, '{"v":9}');
      expect(
        (await db.readUiCache('s2::sort=newest', 'libraryOverview'))?.payloadJson,
        '{"albums":["a"]}',
      );
    });

    test('setSettingsBatch inserts, updates, and handles empty batches', () async {
      await db.setSettingsBatch(const {});
      expect(await db.loadAllSettings(), isEmpty);

      await db.setSettingsBatch(const {'theme': 'dark', 'accent': 'teal'});
      expect(await db.loadAllSettings(), {'theme': 'dark', 'accent': 'teal'});

      await db.setSettingsBatch(const {'accent': 'amber', 'volume': '0.8'});
      expect(await db.loadAllSettings(), {
        'theme': 'dark',
        'accent': 'amber',
        'volume': '0.8',
      });
    });

    test('PendingScrobbles FIFO enqueue, filter by serverId, and delete', () async {
      await db.enqueuePendingScrobble(
        serverId: 'srv-1',
        trackId: 'tr-1',
        timestampMs: 1000,
      );
      await db.enqueuePendingScrobble(
        serverId: 'srv-1',
        trackId: 'tr-2',
        timestampMs: 2000,
      );
      await db.enqueuePendingScrobble(
        serverId: 'srv-2',
        trackId: 'tr-3',
        timestampMs: 3000,
      );

      final s1 = await db.getPendingScrobbles(serverId: 'srv-1');
      expect(s1.map((e) => e.trackId).toList(), ['tr-1', 'tr-2']);
      expect(s1.every((e) => e.submission), isTrue);

      await db.deletePendingScrobble(s1.first.id);
      final s1After = await db.getPendingScrobbles(serverId: 'srv-1');
      expect(s1After.map((e) => e.trackId).toList(), ['tr-2']);
      expect((await db.getPendingScrobbles(serverId: 'srv-2')).length, 1);
    });

    test('SecureCredentialStore isolates credentials from SQLite and migrates plaintext rows on load', () async {
      final vaultDir = await Directory.systemTemp.createTemp('kikite_vault_test_');
      addTearDown(() async {
        if (await vaultDir.exists()) {
          await vaultDir.delete(recursive: true);
        }
      });

      final store = createDefaultSecureCredentialStore(overrideDir: vaultDir);
      final secureDb = AppDatabase(NativeDatabase.memory(), store);
      addTearDown(secureDb.close);

      await secureDb.upsertServer(
        const ServerConfig(
          id: 'srv-sec',
          name: 'SecureSrv',
          baseUrl: 'https://music.example.com',
          username: 'alice',
          credential: 'super-secret-token',
          authMode: AuthMode.apiKey,
          isActive: true,
        ),
      );

      // SQLite column must hold only sentinel, never the plaintext secret.
      final rawRows = await secureDb.customSelect(
        "SELECT id, credential FROM servers WHERE id = 'srv-sec'",
      ).get();
      expect(rawRows.single.read<String>('credential'), AppDatabase.credentialStoredExternallySentinel);
      expect(await store.read('srv-sec'), 'super-secret-token');

      final loaded = await secureDb.loadServers();
      expect(loaded.single.credential, 'super-secret-token');

      // Raw file on disk must be encrypted (not containing plaintext secret).
      final vaultBytes = await File(p.join(vaultDir.path, 'credentials.vault')).readAsBytes();
      expect(String.fromCharCodes(vaultBytes), isNot(contains('super-secret-token')));

      // Legacy plaintext SQLite row migrates transparently on loadServers().
      await secureDb.customStatement(
        'INSERT INTO servers (id, name, base_url, username, credential, auth_mode, is_active) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          'srv-legacy',
          'LegacySrv',
          'https://legacy.example.com',
          'bob',
          'legacy-plain-pw',
          'password',
          0,
        ],
      );
      final migrated = await secureDb.loadServers();
      final legacy = migrated.firstWhere((s) => s.id == 'srv-legacy');
      expect(legacy.credential, 'legacy-plain-pw');
      expect(await store.read('srv-legacy'), 'legacy-plain-pw');
      final legacyRaw = await secureDb.customSelect(
        "SELECT credential FROM servers WHERE id = 'srv-legacy'",
      ).get();
      expect(
        legacyRaw.single.read<String>('credential'),
        AppDatabase.credentialStoredExternallySentinel,
      );
    });

    test('SecureCredentialStore migrates missing and newer credentials from legacy vault dir', () async {
      final primaryDir = await Directory.systemTemp.createTemp('kikite_primary_vault_');
      final legacyDir = await Directory.systemTemp.createTemp('kikite_legacy_vault_');
      addTearDown(() async {
        if (await primaryDir.exists()) await primaryDir.delete(recursive: true);
        if (await legacyDir.exists()) await legacyDir.delete(recursive: true);
      });

      // Seed an older primary vault with srv-old + stale srv-shared.
      final oldPrimary = createDefaultSecureCredentialStore(overrideDir: primaryDir);
      await oldPrimary.write('srv-old', 'old-primary-secret');
      await oldPrimary.write('srv-shared', 'stale-shared-secret');

      // Ensure legacy vault has a strictly newer timestamp than primary vault.
      final primaryVaultFile = File(p.join(primaryDir.path, 'credentials.vault'));
      final olderTime = DateTime.now().subtract(const Duration(minutes: 10));
      await primaryVaultFile.setLastModified(olderTime);

      // Seed legacy vault (distinct .vault.key) with srv-missing + refreshed srv-shared.
      final legacyWriter = createDefaultSecureCredentialStore(overrideDir: legacyDir);
      await legacyWriter.write('srv-missing', 'migrated-secret');
      await legacyWriter.write('srv-shared', 'refreshed-shared-secret');

      // Opening primary with legacyFallbackDirs migrates missing & newer entries.
      final migratedStore = createDefaultSecureCredentialStore(
        overrideDir: primaryDir,
        legacyFallbackDirs: [legacyDir],
      );
      expect(await migratedStore.read('srv-old'), 'old-primary-secret');
      expect(await migratedStore.read('srv-missing'), 'migrated-secret');
      expect(await migratedStore.read('srv-shared'), 'refreshed-shared-secret');

      // Persisted into primary vault so a fresh store without legacyFallbackDirs reads them.
      final primaryOnly = createDefaultSecureCredentialStore(overrideDir: primaryDir);
      expect(await primaryOnly.read('srv-missing'), 'migrated-secret');
      expect(await primaryOnly.read('srv-shared'), 'refreshed-shared-secret');

      // When primary is newer than legacy, overlapping keys stay on primary's value.
      await primaryOnly.write('srv-shared', 'newest-primary-secret');
      final legacyVaultFile = File(p.join(legacyDir.path, 'credentials.vault'));
      await legacyVaultFile.setLastModified(olderTime);

      final reopen = createDefaultSecureCredentialStore(
        overrideDir: primaryDir,
        legacyFallbackDirs: [legacyDir],
      );
      expect(await reopen.read('srv-shared'), 'newest-primary-secret');
    });

    test('deleteServer cascades to downloadedTracks, downloadContainers, uiCacheEntries, pendingScrobbles, and credential store', () async {
      await db.upsertServer(
        const ServerConfig(
          id: 'srv-a',
          name: 'A',
          baseUrl: 'https://a.example.com',
          authMode: AuthMode.apiKey,
          username: 'u',
          credential: 'secret-a',
          isActive: true,
        ),
      );
      await db.upsertServer(
        const ServerConfig(
          id: 'srv-b',
          name: 'B',
          baseUrl: 'https://b.example.com',
          authMode: AuthMode.apiKey,
          username: 'u',
          credential: 'secret-b',
          isActive: false,
        ),
      );

      await db.upsertDownloadedTrack(
        DownloadedTracksCompanion.insert(
          serverId: 'srv-a',
          trackId: 'tr-1',
          title: 'Track 1',
          trackJson: '{}',
          localPath: const Value('/tmp/a.flac'),
        ),
      );
      await db.upsertDownloadContainer(
        DownloadContainersCompanion.insert(
          serverId: 'srv-a',
          containerType: 'album',
          containerId: 'dc-1',
          title: 'Album',
          trackIdsJson: const Value('[]'),
        ),
      );
      await db.writeUiCache('srv-a', 'album::srv-a::1', '{}');
      await db.enqueuePendingScrobble(
        serverId: 'srv-a',
        trackId: 'tr-1',
        timestampMs: 500,
      );

      await db.upsertDownloadedTrack(
        DownloadedTracksCompanion.insert(
          serverId: 'srv-b',
          trackId: 'tr-2',
          title: 'Track 2',
          trackJson: '{}',
          localPath: const Value('/tmp/b.flac'),
        ),
      );
      await db.enqueuePendingScrobble(
        serverId: 'srv-b',
        trackId: 'tr-2',
        timestampMs: 600,
      );

      await db.deleteServer('srv-a');

      expect(await db.loadDownloadedTracks('srv-a'), isEmpty);
      expect(await db.loadDownloadContainers('srv-a'), isEmpty);
      expect(await db.readUiCache('srv-a', 'album::srv-a::1'), isNull);
      expect(await db.getPendingScrobbles(serverId: 'srv-a'), isEmpty);
      expect(await db.credentialStore.read('srv-a'), isNull);

      expect((await db.loadDownloadedTracks('srv-b')).length, 1);
      expect((await db.getPendingScrobbles(serverId: 'srv-b')).length, 1);
      expect(await db.credentialStore.read('srv-b'), 'secret-b');
    });

    test('schema v3 -> v5 migration adds pending_scrobbles and local library tables without data loss', () async {
      final dbFile = File(
        p.join(
          (await Directory.systemTemp.createTemp('kikite_mig_test_')).path,
          'v3.sqlite',
        ),
      );
      addTearDown(() async {
        if (await dbFile.parent.exists()) {
          await dbFile.parent.delete(recursive: true);
        }
      });

      // Seed a v3 schema database using a raw NativeDatabase executor.
      final seedDb = AppDatabase(NativeDatabase(dbFile));
      await seedDb.customStatement('DROP TABLE IF EXISTS pending_scrobbles');
      await seedDb.customStatement('DROP TABLE IF EXISTS local_play_events');
      await seedDb.customStatement(
        'DROP TABLE IF EXISTS local_playlist_entries',
      );
      await seedDb.customStatement('DROP TABLE IF EXISTS local_playlists');
      await seedDb.customStatement('DROP TABLE IF EXISTS local_tracks');
      await seedDb.customStatement('DROP TABLE IF EXISTS local_folders');
      await seedDb.customStatement('PRAGMA user_version = 3');
      await seedDb.upsertServer(
        const ServerConfig(
          id: 'srv-v3',
          name: 'V3',
          baseUrl: 'https://v3.example.com',
          authMode: AuthMode.apiKey,
          username: 'u',
          credential: 'pw',
        ),
      );
      await seedDb.close();

      // Re-open and trigger Drift migration from v3 -> v5.
      final migratedDb = AppDatabase(
        NativeDatabase(dbFile),
        seedDb.credentialStore,
      );
      addTearDown(migratedDb.close);

      await migratedDb.enqueuePendingScrobble(
        serverId: 'srv-v3',
        trackId: 'tr-v3',
        timestampMs: 999,
      );
      final rows = await migratedDb.getPendingScrobbles(serverId: 'srv-v3');
      expect(rows.length, 1);
      expect(rows.single.trackId, 'tr-v3');
      final uv = await migratedDb.customSelect('PRAGMA user_version').get();
      expect(uv.single.read<int>('user_version'), 5);
      final tableRows = await migratedDb
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table'",
          )
          .get();
      final tableNames = {
        for (final row in tableRows) row.read<String>('name'),
      };
      expect(
        tableNames,
        containsAll(<String>[
          'local_folders',
          'local_tracks',
          'local_playlists',
          'local_playlist_entries',
          'local_play_events',
        ]),
      );
    });
  });
}
