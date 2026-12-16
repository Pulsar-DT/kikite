import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';

ServerConfig _makeServer({bool supportsEnhancedV2 = true}) => ServerConfig(
  id: 'srv-lyrics-test',
  name: 'Onzoku',
  baseUrl: 'https://music.example.test',
  authMode: AuthMode.token,
  credential: 'secret',
  username: 'alice',
  serverType: 'onzoku',
  extensions: supportsEnhancedV2
      ? const [
          OpenSubsonicExtension(name: 'songLyrics', versions: [1, 2]),
        ]
      : const [
          OpenSubsonicExtension(name: 'songLyrics', versions: [1]),
        ],
);

String _wordSyncedResponseJson() => jsonEncode({
  'subsonic-response': {
    'status': 'ok',
    'version': '1.16.1',
    'lyricsList': {
      'structuredLyrics': [
        {
          'synced': true,
          'lang': 'eng',
          'source': 'musixmatch',
          'line': [
            {'start': 1000, 'value': 'Hello world'},
          ],
          'cueLine': [
            {
              'start': 1000,
              'end': 1900,
              'value': 'Hello world',
              'spans': [
                {'start': 1000, 'end': 1400, 'value': 'Hello'},
                {'start': 1450, 'end': 1900, 'value': 'world'},
              ],
            },
          ],
        },
      ],
    },
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('L2 lyrics cache key isolation & invalidation', () {
    test(
      'line-synced L2 cache entry (useEnhanced: false) does not shadow enhanced (useEnhanced: true) fetch',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final srv = _makeServer(supportsEnhancedV2: true);
        final lineOnlyKey = lyricsL2CacheKey(
          srv.id,
          't1',
          structured: true,
          enhanced: false,
        );
        final enhancedKey = lyricsL2CacheKey(
          srv.id,
          't1',
          structured: true,
          enhanced: true,
        );
        expect(lineOnlyKey, isNot(equals(enhancedKey)));

        // Pre-populate L2 with a fresh line-synced entry for enhanced=false.
        final lineOnlyPayload = jsonEncode([
          const StructuredLyrics(
            synced: true,
            lines: [LyricLine(start: 1000, value: 'Line only cached')],
          ).toJson(),
        ]);
        await db.writeUiCache(srv.id, lineOnlyKey, lineOnlyPayload);

        var networkCalls = 0;
        final mockClient = SubsonicClient(
          srv,
          httpClient: MockClient((request) async {
            networkCalls++;
            expect(request.url.queryParameters['enhanced'], 'true');
            return http.Response(_wordSyncedResponseJson(), 200);
          }),
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(mockClient),
            isDeviceOfflineProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        final result = await container.read(trackLyricsProvider('t1').future);
        expect(networkCalls, 1);
        expect(result, isNotEmpty);
        expect(result.first.hasCues, isTrue);
        expect(result.first.cueLines.length, 1);

        // Allow fire-and-forget L2 write to settle, then verify both keys exist independently.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final enhancedRow = await db.readUiCache(srv.id, enhancedKey);
        final lineRow = await db.readUiCache(srv.id, lineOnlyKey);
        expect(enhancedRow, isNotNull);
        expect(lineRow, isNotNull);
      },
    );

    test(
      'invalidatePrefix clears scoped and legacy L2 lyrics entries for trackId without touching sibling track IDs',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final srv = _makeServer(supportsEnhancedV2: true);
        final keyT1Enhanced = lyricsL2CacheKey(
          srv.id,
          't1',
          structured: true,
          enhanced: true,
        );
        final keyT1Line = lyricsL2CacheKey(
          srv.id,
          't1',
          structured: true,
          enhanced: false,
        );
        final keyT1Legacy = 'lyrics::${srv.id}::t1';
        final keyT10Enhanced = lyricsL2CacheKey(
          srv.id,
          't10',
          structured: true,
          enhanced: true,
        );

        const payload = '[]';
        await db.writeUiCache(srv.id, keyT1Enhanced, payload);
        await db.writeUiCache(srv.id, keyT1Line, payload);
        await db.writeUiCache(srv.id, keyT1Legacy, payload);
        await db.writeUiCache(srv.id, keyT10Enhanced, payload);

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        container
            .read(serverCacheProvider)
            .invalidatePrefix(srv.id, 'lyrics::t1::');
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(await db.readUiCache(srv.id, keyT1Enhanced), isNull);
        expect(await db.readUiCache(srv.id, keyT1Line), isNull);
        expect(await db.readUiCache(srv.id, keyT1Legacy), isNull);
        expect(await db.readUiCache(srv.id, keyT10Enhanced), isNotNull);
      },
    );

    test(
      'line-only L2 entry under useEnhanced expires after 5m when online but still serves when offline',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final srv = _makeServer(supportsEnhancedV2: true);
        final enhancedKey = lyricsL2CacheKey(
          srv.id,
          't2',
          structured: true,
          enhanced: true,
        );
        final lineOnlyPayload = jsonEncode([
          const StructuredLyrics(
            synced: true,
            source: 'lrclib',
            lines: [LyricLine(start: 1000, value: 'Transient line fallback')],
          ).toJson(),
        ]);
        // Insert an L2 row updated 10 minutes ago (older than 5m enhanced line-only TTL, newer than 24h).
        final tenMinAgo = DateTime.now().subtract(const Duration(minutes: 10));
        await db
            .into(db.uiCacheEntries)
            .insertOnConflictUpdate(
              UiCacheEntriesCompanion.insert(
                scopeKey: srv.id,
                cacheKey: enhancedKey,
                payloadJson: lineOnlyPayload,
                updatedAt: Value(tenMinAgo),
              ),
            );

        // 1. Offline: still returns cached line-only entry without network call.
        var offlineCalls = 0;
        final offlineClient = SubsonicClient(
          srv,
          httpClient: MockClient((_) async {
            offlineCalls++;
            return http.Response('{}', 200);
          }),
        );
        final offlineContainer = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(offlineClient),
            isDeviceOfflineProvider.overrideWithValue(true),
          ],
        );
        addTearDown(offlineContainer.dispose);

        final offlineResult = await offlineContainer.read(
          trackLyricsProvider('t2').future,
        );
        expect(offlineCalls, 0);
        expect(offlineResult.single.lines.single.value, 'Transient line fallback');

        // 2. Online: 10m-old line-only entry under useEnhanced is treated as stale -> refetches word-synced lyrics.
        var onlineCalls = 0;
        final onlineClient = SubsonicClient(
          srv,
          httpClient: MockClient((_) async {
            onlineCalls++;
            return http.Response(_wordSyncedResponseJson(), 200);
          }),
        );
        final onlineContainer = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(onlineClient),
            isDeviceOfflineProvider.overrideWithValue(false),
          ],
        );
        addTearDown(onlineContainer.dispose);

        final onlineResult = await onlineContainer.read(
          trackLyricsProvider('t2').future,
        );
        expect(onlineCalls, 1);
        expect(onlineResult.single.hasCues, isTrue);
      },
    );
  });
}
