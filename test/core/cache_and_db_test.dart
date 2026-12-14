import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/cache/server_cache.dart';
import 'package:kikite/core/persistence/app_database.dart';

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
  });
}
