import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/offline/mutation_outbox_sheet.dart';
import 'package:kikite/core/offline/mutation_queue.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  group('OfflineMutationQueue — persistence & serialization', () {
    test('persists across restarts with FileMutationQueueStorage', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'kikite_mutation_queue_test_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final file = File(p.join(tempDir.path, 'mutation_queue.json'));
      var now = DateTime.utc(2026, 12, 26, 4, 0, 0);

      final queue1 = OfflineMutationQueue(
        storage: FileMutationQueueStorage(file),
        clock: () => now,
      );
      await queue1.load();

      // Enqueue all 9 supported mutation types.
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'tr-1', 'title': 'Track One'},
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.unstar,
        payload: const <String, Object?>{'id': 'tr-2', 'title': 'Track Two'},
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.setRating,
        payload: const <String, Object?>{'id': 'tr-3', 'rating': 5},
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.scrobble,
        payload: const <String, Object?>{'id': 'tr-4', 'playedAtMs': 1700000000000},
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistAdd,
        payload: const <String, Object?>{
          'playlistId': 'pl-1',
          'songIds': <String>['tr-1', 'tr-2'],
        },
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistRemove,
        payload: const <String, Object?>{
          'playlistId': 'pl-1',
          'songIds': <String>['tr-2'],
        },
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistCreate,
        payload: const <String, Object?>{'name': 'Road Trip'},
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePlayQueue,
        payload: const <String, Object?>{
          'songIds': <String>['tr-1', 'tr-4'],
          'currentId': 'tr-1',
          'positionMs': 42000,
        },
      );
      now = now.add(const Duration(seconds: 1));
      await queue1.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePreference,
        payload: const <String, Object?>{'key': 'theme', 'value': 'amoled'},
      );

      expect(queue1.pendingCount, 9);
      expect(await file.exists(), isTrue);

      // Simulate cold restart with a brand new OfflineMutationQueue instance.
      final queue2 = OfflineMutationQueue(
        storage: FileMutationQueueStorage(file),
        clock: () => now,
      );
      await queue2.load();

      expect(queue2.isLoaded, isTrue);
      expect(queue2.pendingCount, 9);
      expect(
        queue2.pending.map((m) => m.type).toList(),
        equals(const <MutationType>[
          MutationType.star,
          MutationType.unstar,
          MutationType.setRating,
          MutationType.scrobble,
          MutationType.playlistAdd,
          MutationType.playlistRemove,
          MutationType.playlistCreate,
          MutationType.savePlayQueue,
          MutationType.savePreference,
        ]),
      );
      expect(queue2.pending.last.payload['value'], 'amoled');
    });

    test('persists with KvMutationQueueStorage adapter', () async {
      final kv = <String, String>{};
      final storage = KvMutationQueueStorage(
        readValue: (key) async => kv[key],
        writeValue: (key, value) async => kv[key] = value,
      );

      final q1 = OfflineMutationQueue(storage: storage);
      await q1.enqueue(
        serverId: 'srv-1',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 's-1'},
      );

      final q2 = OfflineMutationQueue(storage: storage);
      await q2.load();
      expect(q2.pendingCount, 1);
      expect(q2.pending.single.payload['id'], 's-1');
    });

    test('recovers gracefully from corrupt persisted JSON', () async {
      final storage = InMemoryMutationQueueStorage();
      await storage.writeRaw('{not-valid-json');

      final queue = OfflineMutationQueue(storage: storage);
      await queue.load();

      expect(queue.isLoaded, isTrue);
      expect(queue.pendingCount, 0);
      expect(queue.failedCount, 0);
    });
  });

  group('OfflineMutationQueue — coalescing rules', () {
    test('star(X) followed by unstar(X) collapses to unstar(X) and vice versa', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'track-1'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.unstar,
        payload: const <String, Object?>{'id': 'track-1'},
      );

      expect(queue.pendingCount, 1);
      expect(queue.pending.single.type, MutationType.unstar);
      expect(queue.pending.single.payload['id'], 'track-1');

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'track-1'},
      );

      expect(queue.pendingCount, 1);
      expect(queue.pending.single.type, MutationType.star);
    });

    test('star coalescing distinguishes entityType (song vs album)', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'entityType': 'song', 'id': '42'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.unstar,
        payload: const <String, Object?>{'entityType': 'album', 'id': '42'},
      );

      expect(queue.pendingCount, 2);
    });

    test('repeated setRating(X, r1) + setRating(X, r2) keeps only latest r2', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.setRating,
        payload: const <String, Object?>{'id': 'track-9', 'rating': 2},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.setRating,
        payload: const <String, Object?>{'id': 'track-9', 'rating': 5},
      );

      expect(queue.pendingCount, 1);
      expect(queue.pending.single.payload['rating'], 5);
    });

    test('repeated savePlayQueue keeps only latest snapshot', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePlayQueue,
        payload: const <String, Object?>{
          'songIds': <String>['a', 'b'],
          'positionMs': 1000,
        },
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePlayQueue,
        payload: const <String, Object?>{
          'songIds': <String>['c', 'd', 'e'],
          'positionMs': 9500,
        },
      );

      expect(queue.pendingCount, 1);
      expect(
        queue.pending.single.payload['songIds'],
        equals(const <String>['c', 'd', 'e']),
      );
      expect(queue.pending.single.payload['positionMs'], 9500);
    });

    test('savePreference coalesces per preference key', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePreference,
        payload: const <String, Object?>{'key': 'theme', 'value': 'dark'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePreference,
        payload: const <String, Object?>{'key': 'volume', 'value': 0.7},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.savePreference,
        payload: const <String, Object?>{'key': 'theme', 'value': 'light'},
      );

      expect(queue.pendingCount, 2);
      final byKey = <Object?, Object?>{
        for (final m in queue.pending) m.payload['key']: m.payload['value'],
      };
      expect(byKey, equals(<Object?, Object?>{'volume': 0.7, 'theme': 'light'}));
    });

    test('coalescing never crosses serverId boundaries', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'track-1'},
      );
      await queue.enqueue(
        serverId: 'srv-b',
        type: MutationType.unstar,
        payload: const <String, Object?>{'id': 'track-1'},
      );

      expect(queue.pendingCount, 2);
      expect(queue.pendingForServer('srv-a').single.type, MutationType.star);
      expect(queue.pendingForServer('srv-b').single.type, MutationType.unstar);
    });

    test('scrobbles with distinct timestamps are preserved; exact duplicates coalesce', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.scrobble,
        payload: const <String, Object?>{'id': 'tr-1', 'playedAtMs': 1000},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.scrobble,
        payload: const <String, Object?>{'id': 'tr-1', 'playedAtMs': 1000},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.scrobble,
        payload: const <String, Object?>{'id': 'tr-1', 'playedAtMs': 2000},
      );

      expect(queue.pendingCount, 2);
    });
  });

  group('OfflineMutationQueue — server-ID isolation', () {
    test('flushing Server A never replays Server B mutations', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'a-1'},
      );
      await queue.enqueue(
        serverId: 'srv-b',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'b-1'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.setRating,
        payload: const <String, Object?>{'id': 'a-2', 'rating': 4},
      );

      final replayedForA = <String>[];
      final resultA = await queue.flush(
        serverId: 'srv-a',
        executor: (m) async {
          expect(m.serverId, 'srv-a');
          replayedForA.add('${m.payload['id']}');
        },
      );

      expect(resultA.succeeded, 2);
      expect(replayedForA, equals(const <String>['a-1', 'a-2']));
      expect(queue.pendingCountForServer('srv-a'), 0);
      expect(queue.pendingCountForServer('srv-b'), 1);

      final replayedForB = <String>[];
      final resultB = await queue.flush(
        serverId: 'srv-b',
        executor: (m) async {
          expect(m.serverId, 'srv-b');
          replayedForB.add('${m.payload['id']}');
        },
      );

      expect(resultB.succeeded, 1);
      expect(replayedForB, equals(const <String>['b-1']));
      expect(queue.pendingCount, 0);
    });

    test('retryFailed and clearFailed respect serverId scoping', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'a-bad'},
      );
      await queue.enqueue(
        serverId: 'srv-b',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'b-bad'},
      );

      await queue.flush(
        serverId: 'srv-a',
        executor: (_) async => throw const MutationExecutionException(
          'Not found',
          statusCode: 404,
        ),
      );
      await queue.flush(
        serverId: 'srv-b',
        executor: (_) async => throw const MutationExecutionException(
          'Not found',
          statusCode: 404,
        ),
      );

      expect(queue.failedCountForServer('srv-a'), 1);
      expect(queue.failedCountForServer('srv-b'), 1);

      final moved = await queue.retryFailed(serverId: 'srv-a');
      expect(moved, 1);
      expect(queue.pendingCountForServer('srv-a'), 1);
      expect(queue.failedCountForServer('srv-a'), 0);
      expect(queue.failedCountForServer('srv-b'), 1);

      final cleared = await queue.clearFailed(serverId: 'srv-b');
      expect(cleared, 1);
      expect(queue.failedCount, 0);
      expect(queue.pendingCountForServer('srv-a'), 1);
    });
  });

  group('OfflineMutationQueue — exponential backoff & bounded retries', () {
    test('retries transient errors with exponential backoff and dead-letters at maxRetries', () async {
      var now = DateTime.utc(2026, 12, 26, 5, 0, 0);
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
        maxRetries: 3,
        baseRetryDelay: const Duration(seconds: 2),
        maxRetryDelay: const Duration(seconds: 60),
        clock: () => now,
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.scrobble,
        payload: const <String, Object?>{'id': 'tr-1', 'playedAtMs': 123},
      );

      var attempts = 0;
      Future<void> fail503(OfflineMutation _) async {
        attempts++;
        throw const MutationExecutionException(
          'Service unavailable',
          statusCode: 503,
        );
      }

      // Attempt 1 -> backoff 2s
      final r1 = await queue.flush(serverId: 'srv-a', executor: fail503);
      expect(r1.retried, 1);
      expect(r1.deadLettered, 0);
      expect(attempts, 1);
      expect(queue.pending.single.retryCount, 1);
      expect(
        queue.pending.single.nextRetryAt,
        now.add(const Duration(seconds: 2)),
      );

      // Flush before backoff expires -> skipped without executing.
      now = now.add(const Duration(seconds: 1));
      final rSkipped = await queue.flush(serverId: 'srv-a', executor: fail503);
      expect(rSkipped.skippedBackoff, 1);
      expect(attempts, 1);

      // Advance past 2s -> Attempt 2 -> backoff 4s
      now = now.add(const Duration(seconds: 1));
      final r2 = await queue.flush(serverId: 'srv-a', executor: fail503);
      expect(r2.retried, 1);
      expect(attempts, 2);
      expect(queue.pending.single.retryCount, 2);
      expect(
        queue.pending.single.nextRetryAt,
        now.add(const Duration(seconds: 4)),
      );

      // Advance past 4s -> Attempt 3 reaches maxRetries -> dead-lettered
      now = now.add(const Duration(seconds: 4));
      final r3 = await queue.flush(serverId: 'srv-a', executor: fail503);
      expect(r3.deadLettered, 1);
      expect(attempts, 3);
      expect(queue.pendingCount, 0);
      expect(queue.failedCount, 1);
      expect(queue.failed.single.isPermanentFailure, isFalse);
      expect(queue.failed.single.retryCount, 3);
      expect(queue.failed.single.lastStatusCode, 503);
    });

    test('treats HTTP 408, 429, SocketException, and TimeoutException as transient', () async {
      expect(
        isPermanentMutationError(
          const MutationExecutionException('Timeout', statusCode: 408),
        ),
        isFalse,
      );
      expect(
        isPermanentMutationError(
          const MutationExecutionException('Rate limited', statusCode: 429),
        ),
        isFalse,
      );
      expect(
        isPermanentMutationError(const SocketException('offline')),
        isFalse,
      );
      expect(
        isPermanentMutationError(TimeoutException('timed out')),
        isFalse,
      );
      expect(
        isPermanentMutationError(
          const SubsonicException(
            code: 0,
            message: 'network error',
            isNetworkError: true,
          ),
        ),
        isFalse,
      );
    });

    test('force flush bypasses backoff timer on reconnect', () async {
      var now = DateTime.utc(2026, 12, 26, 6, 0, 0);
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
        baseRetryDelay: const Duration(seconds: 30),
        clock: () => now,
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'tr-1'},
      );

      await queue.flush(
        serverId: 'srv-a',
        executor: (_) async => throw const SocketException('offline'),
      );
      expect(queue.pending.single.retryCount, 1);

      // Reconnect immediately (no clock advance) with force: true -> succeeds.
      final result = await queue.flush(
        serverId: 'srv-a',
        force: true,
        executor: (_) async {},
      );
      expect(result.succeeded, 1);
      expect(queue.pendingCount, 0);
    });
  });

  group('OfflineMutationQueue — permanent 4xx dead-lettering & FIFO replay', () {
    test('permanent 4xx dead-letters immediately and does not block subsequent FIFO items', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistCreate,
        payload: const <String, Object?>{'name': 'First'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistAdd,
        payload: const <String, Object?>{
          'playlistId': 'deleted-pl',
          'songIds': <String>['tr-1'],
        },
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'tr-3'},
      );

      final executedTypes = <MutationType>[];
      final result = await queue.flush(
        serverId: 'srv-a',
        executor: (m) async {
          executedTypes.add(m.type);
          if (m.type == MutationType.playlistAdd) {
            throw const MutationExecutionException(
              'Playlist not found',
              statusCode: 404,
            );
          }
        },
      );

      expect(
        executedTypes,
        equals(const <MutationType>[
          MutationType.playlistCreate,
          MutationType.playlistAdd,
          MutationType.star,
        ]),
      );
      expect(result.succeeded, 2);
      expect(result.deadLettered, 1);
      expect(queue.pendingCount, 0);
      expect(queue.failedCount, 1);
      expect(queue.failed.single.type, MutationType.playlistAdd);
      expect(queue.failed.single.isPermanentFailure, isTrue);
      expect(queue.failed.single.lastStatusCode, 404);

      // Manual retry moves it back to pending and replays cleanly.
      final retried = await queue.retryFailed(serverId: 'srv-a');
      expect(retried, 1);
      expect(queue.failedCount, 0);
      expect(queue.pendingCount, 1);

      final replay = await queue.flush(
        serverId: 'srv-a',
        executor: (_) async {},
      );
      expect(replay.succeeded, 1);
      expect(queue.pendingCount, 0);
    });

    test('SubsonicException code 70 (not found) is dead-lettered as permanent', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.setRating,
        payload: const <String, Object?>{'id': 'missing-id', 'rating': 5},
      );

      final result = await queue.flush(
        serverId: 'srv-a',
        executor: (_) async => const SubsonicException(
          code: 70,
          message: 'Song not found',
        ).let((e) => throw e),
      );

      expect(result.deadLettered, 1);
      expect(queue.failedCount, 1);
      expect(queue.failed.single.isPermanentFailure, isTrue);
      expect(queue.failed.single.lastStatusCode, 70);
    });

    test('transient error halts FIFO replay so later mutations do not overtake', () async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );

      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistCreate,
        payload: const <String, Object?>{'name': 'Mix'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistAdd,
        payload: const <String, Object?>{
          'playlistId': 'pl-mix',
          'songIds': <String>['s-1'],
        },
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.playlistRemove,
        payload: const <String, Object?>{
          'playlistId': 'pl-mix',
          'songIds': <String>['s-1'],
        },
      );

      final order = <MutationType>[];
      var failAdd = true;

      final firstPass = await queue.flush(
        serverId: 'srv-a',
        executor: (m) async {
          order.add(m.type);
          if (failAdd && m.type == MutationType.playlistAdd) {
            throw const SocketException('connection reset');
          }
        },
      );

      expect(firstPass.succeeded, 1);
      expect(firstPass.retried, 1);
      // playlistRemove must NOT have executed while playlistAdd failed transiently.
      expect(
        order,
        equals(const <MutationType>[
          MutationType.playlistCreate,
          MutationType.playlistAdd,
        ]),
      );
      expect(queue.pendingCount, 2);

      // Reconnect -> force flush replays playlistAdd then playlistRemove in FIFO order.
      failAdd = false;
      final secondPass = await queue.flush(
        serverId: 'srv-a',
        force: true,
        executor: (m) async {
          order.add(m.type);
        },
      );

      expect(secondPass.succeeded, 2);
      expect(queue.pendingCount, 0);
      expect(
        order,
        equals(const <MutationType>[
          MutationType.playlistCreate,
          MutationType.playlistAdd,
          MutationType.playlistAdd,
          MutationType.playlistRemove,
        ]),
      );
    });
  });

  group('MutationOutboxSheet & MutationOutboxPill widgets', () {
    testWidgets('renders pending & failed lists and wires Flush/Retry/Clear actions', (
      tester,
    ) async {
      final queue = OfflineMutationQueue(
        storage: InMemoryMutationQueueStorage(),
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'tr-1', 'title': 'Starlight'},
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.setRating,
        payload: const <String, Object?>{
          'id': 'tr-bad',
          'title': 'Ghost Track',
          'rating': 5,
        },
      );

      // Dead-letter the second item while keeping the first pending.
      await queue.flush(
        serverId: 'srv-a',
        executor: (m) async {
          if (m.payload['id'] == 'tr-bad') {
            throw const MutationExecutionException(
              'Not found',
              statusCode: 404,
            );
          }
          // Re-throw transient only? Instead let's enqueue tr-1 after dead-lettering.
        },
      );
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.star,
        payload: const <String, Object?>{'id': 'tr-1', 'title': 'Starlight'},
      );

      var flushCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                MutationOutboxPill(queue: queue, serverId: 'srv-a'),
                Expanded(
                  child: MutationOutboxSheet(
                    queue: queue,
                    serverId: 'srv-a',
                    onFlushNow: () async {
                      flushCalls++;
                      await queue.flush(
                        serverId: 'srv-a',
                        force: true,
                        executor: (_) async {},
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(MutationOutboxPill),
          matching: find.text('1 pending · 1 failed'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(MutationOutboxSheet),
          matching: find.text('1 pending · 1 failed'),
        ),
        findsOneWidget,
      );
      expect(find.text('Star Starlight'), findsOneWidget);
      expect(find.text('Rate Ghost Track (5★)'), findsOneWidget);
      expect(find.text('Flush Now'), findsOneWidget);
      expect(find.text('Retry Failed'), findsOneWidget);
      expect(find.text('Clear Failed'), findsOneWidget);

      // Tap Flush Now -> flushes the pending item.
      await tester.tap(find.text('Flush Now'));
      await tester.pumpAndSettle();
      expect(flushCalls, 1);
      expect(queue.pendingCount, 0);
      expect(queue.failedCount, 1);
      expect(
        find.descendant(
          of: find.byType(MutationOutboxPill),
          matching: find.text('1 failed'),
        ),
        findsOneWidget,
      );

      // Tap Retry Failed -> moves failed item back to pending and triggers flush.
      await tester.tap(find.text('Retry Failed'));
      await tester.pumpAndSettle();
      expect(flushCalls, 2);
      expect(queue.pendingCount, 0);
      expect(queue.failedCount, 0);
      expect(find.text('All offline changes synced'), findsOneWidget);

      // Enqueue and dead-letter another item to verify Clear Failed.
      await queue.enqueue(
        serverId: 'srv-a',
        type: MutationType.unstar,
        payload: const <String, Object?>{'id': 'tr-404', 'title': 'Missing'},
      );
      await queue.flush(
        serverId: 'srv-a',
        executor: (_) async => throw const MutationExecutionException(
          'Gone',
          statusCode: 410,
        ),
      );
      await tester.pumpAndSettle();
      expect(queue.failedCount, 1);

      await tester.tap(find.text('Clear Failed'));
      await tester.pumpAndSettle();
      expect(queue.failedCount, 0);
      expect(find.text('All offline changes synced'), findsOneWidget);
    });
  });
}

extension _LetExt<T> on T {
  R let<R>(R Function(T value) fn) => fn(this);
}
