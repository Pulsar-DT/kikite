import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../api/subsonic_client.dart';

/// Supported offline user mutation kinds persisted by [OfflineMutationQueue].
enum MutationType {
  star('star'),
  unstar('unstar'),
  setRating('setRating'),
  scrobble('scrobble'),
  playlistAdd('playlistAdd'),
  playlistRemove('playlistRemove'),
  playlistCreate('playlistCreate'),
  savePlayQueue('savePlayQueue'),
  savePreference('savePreference');

  const MutationType(this.id);

  final String id;

  static MutationType fromId(String id) => values.firstWhere(
    (type) => type.id == id,
    orElse: () => throw FormatException('Unknown mutation type: $id'),
  );
}

/// Lifecycle state of an [OfflineMutation] inside [OfflineMutationQueue].
enum MutationStatus {
  pending('pending'),
  failed('failed');

  const MutationStatus(this.id);

  final String id;

  static MutationStatus fromId(String id) => values.firstWhere(
    (status) => status.id == id,
    orElse: () => MutationStatus.pending,
  );
}

/// Typed exception that a [MutationExecutor] can throw to communicate HTTP or
/// domain error semantics directly to [OfflineMutationQueue].
class MutationExecutionException implements Exception {
  const MutationExecutionException(
    this.message, {
    this.statusCode,
    bool? isPermanent,
  }) : _isPermanentOverride = isPermanent;

  final String message;
  final int? statusCode;
  final bool? _isPermanentOverride;

  /// Whether this error is permanent and should immediately be dead-lettered
  /// instead of retried with exponential backoff.
  ///
  /// HTTP 4xx errors are treated as permanent EXCEPT `408 Request Timeout` and
  /// `429 Too Many Requests`, which are transient.
  bool get isPermanent {
    final override = _isPermanentOverride;
    if (override != null) return override;
    final code = statusCode;
    if (code == null) return false;
    return isPermanentHttpStatus(code);
  }

  static bool isPermanentHttpStatus(int statusCode) =>
      statusCode >= 400 &&
      statusCode < 500 &&
      statusCode != 408 &&
      statusCode != 429;

  @override
  String toString() => statusCode != null
      ? 'MutationExecutionException($statusCode): $message'
      : 'MutationExecutionException: $message';
}

/// Classifies an arbitrary thrown error into permanent (dead-letter) vs
/// transient (retryable with exponential backoff).
bool isPermanentMutationError(Object error) {
  if (error is MutationExecutionException) {
    return error.isPermanent;
  }
  if (error is SubsonicException) {
    if (error.isNetworkError) return false;
    // OpenSubsonic permanent client/domain errors:
    // 10 = required parameter missing, 50 = not authorized for operation,
    // 60 = trial over, 70 = requested data not found.
    if (error.code == 10 ||
        error.code == 50 ||
        error.code == 60 ||
        error.code == 70) {
      return true;
    }
    return MutationExecutionException.isPermanentHttpStatus(error.code);
  }
  if (error is FormatException || error is ArgumentError) {
    return true;
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error is HandshakeException) {
    return false;
  }
  return false;
}

/// A single durable, server-scoped offline mutation entry.
@immutable
class OfflineMutation {
  OfflineMutation({
    required this.id,
    required this.serverId,
    required this.type,
    required Map<String, Object?> payload,
    required this.createdAt,
    DateTime? updatedAt,
    this.status = MutationStatus.pending,
    this.retryCount = 0,
    this.nextRetryAt,
    this.lastError,
    this.lastStatusCode,
    this.isPermanentFailure = false,
  }) : assert(id.isNotEmpty, 'Mutation id must not be empty'),
       assert(serverId.isNotEmpty, 'Mutation serverId must not be empty'),
       payload = Map<String, Object?>.unmodifiable(
         Map<String, Object?>.from(payload),
       ),
       updatedAt = updatedAt ?? createdAt;

  final String id;
  final String serverId;
  final MutationType type;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final DateTime updatedAt;
  final MutationStatus status;
  final int retryCount;
  final DateTime? nextRetryAt;
  final String? lastError;
  final int? lastStatusCode;
  final bool isPermanentFailure;

  /// Stable entity key used for per-server coalescing.
  ///
  /// Returns `null` when mutations of this [type] should remain strictly
  /// independent FIFO entries.
  String? get coalescingKey {
    switch (type) {
      case MutationType.star:
      case MutationType.unstar:
        final entityType = (payload['entityType'] as String?) ?? 'song';
        final entityId =
            payload['id'] ??
            payload['songId'] ??
            payload['albumId'] ??
            payload['artistId'];
        if (entityId == null || '$entityId'.isEmpty) return null;
        return 'star:$entityType:$entityId';
      case MutationType.setRating:
        final entityId = payload['id'] ?? payload['songId'];
        if (entityId == null || '$entityId'.isEmpty) return null;
        return 'rating:$entityId';
      case MutationType.savePlayQueue:
        return 'playQueue';
      case MutationType.savePreference:
        final key = payload['key'];
        if (key != null && '$key'.isNotEmpty) {
          return 'pref:$key';
        }
        return 'pref:*';
      case MutationType.scrobble:
        final trackId = payload['id'] ?? payload['trackId'];
        final playedAtMs = payload['time'] ?? payload['playedAtMs'];
        if (trackId != null && playedAtMs != null) {
          return 'scrobble:$trackId:$playedAtMs';
        }
        return null;
      case MutationType.playlistAdd:
      case MutationType.playlistRemove:
      case MutationType.playlistCreate:
        return null;
    }
  }

  /// Human-readable one-line summary for UI display in the outbox sheet.
  String get displaySummary {
    final label = payload['label'] as String?;
    if (label != null && label.trim().isNotEmpty) {
      return label.trim();
    }
    switch (type) {
      case MutationType.star:
        final target =
            payload['title'] ??
            payload['id'] ??
            payload['albumId'] ??
            payload['artistId'] ??
            'item';
        return 'Star $target';
      case MutationType.unstar:
        final target =
            payload['title'] ??
            payload['id'] ??
            payload['albumId'] ??
            payload['artistId'] ??
            'item';
        return 'Unstar $target';
      case MutationType.setRating:
        final target = payload['title'] ?? payload['id'] ?? 'item';
        final rating = payload['rating'] ?? 0;
        return 'Rate $target ($rating★)';
      case MutationType.scrobble:
        final target = payload['title'] ?? payload['id'] ?? 'track';
        return 'Scrobble $target';
      case MutationType.playlistAdd:
        final playlist = payload['playlistName'] ?? payload['playlistId'] ?? 'playlist';
        final songs = payload['songIds'];
        final count = songs is List ? songs.length : 1;
        return 'Add $count track${count == 1 ? '' : 's'} to $playlist';
      case MutationType.playlistRemove:
        final playlist = payload['playlistName'] ?? payload['playlistId'] ?? 'playlist';
        return 'Remove from $playlist';
      case MutationType.playlistCreate:
        final name = payload['name'] ?? 'playlist';
        return 'Create playlist "$name"';
      case MutationType.savePlayQueue:
        return 'Save play queue';
      case MutationType.savePreference:
        final key = payload['key'];
        return key != null ? 'Save preference "$key"' : 'Save preferences';
    }
  }

  bool isEligibleAt(DateTime now) {
    if (status != MutationStatus.pending) return false;
    final next = nextRetryAt;
    return next == null || !now.isBefore(next);
  }

  OfflineMutation copyWith({
    String? id,
    String? serverId,
    MutationType? type,
    Map<String, Object?>? payload,
    DateTime? createdAt,
    DateTime? updatedAt,
    MutationStatus? status,
    int? retryCount,
    DateTime? nextRetryAt,
    bool clearNextRetryAt = false,
    String? lastError,
    bool clearLastError = false,
    int? lastStatusCode,
    bool clearLastStatusCode = false,
    bool? isPermanentFailure,
  }) => OfflineMutation(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    type: type ?? this.type,
    payload: payload ?? this.payload,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    status: status ?? this.status,
    retryCount: retryCount ?? this.retryCount,
    nextRetryAt: clearNextRetryAt ? null : (nextRetryAt ?? this.nextRetryAt),
    lastError: clearLastError ? null : (lastError ?? this.lastError),
    lastStatusCode: clearLastStatusCode
        ? null
        : (lastStatusCode ?? this.lastStatusCode),
    isPermanentFailure: isPermanentFailure ?? this.isPermanentFailure,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'serverId': serverId,
    'type': type.id,
    'payload': payload,
    'createdAtMs': createdAt.toUtc().millisecondsSinceEpoch,
    'updatedAtMs': updatedAt.toUtc().millisecondsSinceEpoch,
    'status': status.id,
    'retryCount': retryCount,
    if (nextRetryAt != null)
      'nextRetryAtMs': nextRetryAt!.toUtc().millisecondsSinceEpoch,
    if (lastError != null) 'lastError': lastError,
    if (lastStatusCode != null) 'lastStatusCode': lastStatusCode,
    'isPermanentFailure': isPermanentFailure,
  };

  factory OfflineMutation.fromJson(Map<String, Object?> json) {
    final rawPayload = json['payload'];
    final payload = rawPayload is Map
        ? rawPayload.map(
            (key, value) => MapEntry<String, Object?>(key.toString(), value),
          )
        : const <String, Object?>{};
    final createdAtMs = (json['createdAtMs'] as num?)?.toInt() ?? 0;
    final updatedAtMs = (json['updatedAtMs'] as num?)?.toInt() ?? createdAtMs;
    final nextRetryAtMs = (json['nextRetryAtMs'] as num?)?.toInt();

    return OfflineMutation(
      id: (json['id'] as String?) ?? '',
      serverId: (json['serverId'] as String?) ?? '',
      type: MutationType.fromId((json['type'] as String?) ?? ''),
      payload: payload,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtMs, isUtc: true),
      status: MutationStatus.fromId((json['status'] as String?) ?? 'pending'),
      retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
      nextRetryAt: nextRetryAtMs != null
          ? DateTime.fromMillisecondsSinceEpoch(nextRetryAtMs, isUtc: true)
          : null,
      lastError: json['lastError'] as String?,
      lastStatusCode: (json['lastStatusCode'] as num?)?.toInt(),
      isPermanentFailure: (json['isPermanentFailure'] as bool?) ?? false,
    );
  }
}

/// Result summary returned by [OfflineMutationQueue.flush].
@immutable
class MutationFlushResult {
  const MutationFlushResult({
    required this.serverId,
    required this.succeeded,
    required this.retried,
    required this.deadLettered,
    required this.skippedBackoff,
    required this.remainingPending,
    required this.remainingFailed,
  });

  final String serverId;
  final int succeeded;
  final int retried;
  final int deadLettered;
  final int skippedBackoff;
  final int remainingPending;
  final int remainingFailed;

  bool get hadErrors => retried > 0 || deadLettered > 0;
}

/// Callback invoked by [OfflineMutationQueue.flush] to execute a single
/// mutation against its target server.
typedef MutationExecutor = Future<void> Function(OfflineMutation mutation);

/// Durable storage abstraction for [OfflineMutationQueue].
abstract interface class MutationQueueStorage {
  Future<String?> readRaw();
  Future<void> writeRaw(String contents);
}

/// In-memory [MutationQueueStorage] implementation for tests and ephemeral
/// sessions.
class InMemoryMutationQueueStorage implements MutationQueueStorage {
  String? _data;

  @override
  Future<String?> readRaw() async => _data;

  @override
  Future<void> writeRaw(String contents) async {
    _data = contents;
  }
}

/// Atomic JSON file-backed [MutationQueueStorage] matching Kikite's native
/// persistence conventions (writes to a `.tmp` sibling and renames in place).
class FileMutationQueueStorage implements MutationQueueStorage {
  FileMutationQueueStorage(this.file);

  final File file;

  @override
  Future<String?> readRaw() async {
    try {
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeRaw(String contents) async {
    final parent = file.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(contents, flush: true);
    await tmp.rename(file.path);
  }
}

/// Key-value [MutationQueueStorage] adapter compatible with Kikite's
/// `AppDatabase.getSetting` / `AppDatabase.setSetting` (`KvSettings` table).
class KvMutationQueueStorage implements MutationQueueStorage {
  KvMutationQueueStorage({
    required this.readValue,
    required this.writeValue,
    this.storageKey = 'offline_mutation_queue_v1',
  });

  final Future<String?> Function(String key) readValue;
  final Future<void> Function(String key, String value) writeValue;
  final String storageKey;

  @override
  Future<String?> readRaw() => readValue(storageKey);

  @override
  Future<void> writeRaw(String contents) => writeValue(storageKey, contents);
}

/// Unified durable FIFO offline mutation queue with per-server coalescing,
/// bounded exponential backoff, and dead-lettering for permanent 4xx errors.
class OfflineMutationQueue extends ChangeNotifier {
  OfflineMutationQueue({
    required this.storage,
    this.maxRetries = 5,
    this.baseRetryDelay = const Duration(seconds: 2),
    this.maxRetryDelay = const Duration(minutes: 5),
    DateTime Function()? clock,
    this.idGenerator,
  }) : assert(maxRetries >= 1, 'maxRetries must be >= 1'),
       _clock = clock ?? _defaultClock;

  static const int schemaVersion = 1;

  final MutationQueueStorage storage;
  final int maxRetries;
  final Duration baseRetryDelay;
  final Duration maxRetryDelay;
  final DateTime Function() _clock;
  final String Function()? idGenerator;

  final List<OfflineMutation> _items = <OfflineMutation>[];
  final Set<String> _flushingServers = <String>{};
  int _idCounter = 0;
  bool _loaded = false;
  DateTime? _lastFlushAt;

  static DateTime _defaultClock() => DateTime.now().toUtc();

  bool get isLoaded => _loaded;
  bool get isFlushing => _flushingServers.isNotEmpty;
  bool isFlushingServer(String serverId) => _flushingServers.contains(serverId);
  DateTime? get lastFlushAt => _lastFlushAt;

  List<OfflineMutation> get pending => List<OfflineMutation>.unmodifiable(
    _items.where((m) => m.status == MutationStatus.pending),
  );

  List<OfflineMutation> get failed => List<OfflineMutation>.unmodifiable(
    _items.where((m) => m.status == MutationStatus.failed),
  );

  List<OfflineMutation> pendingForServer(String serverId) =>
      List<OfflineMutation>.unmodifiable(
        _items.where(
          (m) => m.serverId == serverId && m.status == MutationStatus.pending,
        ),
      );

  List<OfflineMutation> failedForServer(String serverId) =>
      List<OfflineMutation>.unmodifiable(
        _items.where(
          (m) => m.serverId == serverId && m.status == MutationStatus.failed,
        ),
      );

  int get pendingCount =>
      _items.where((m) => m.status == MutationStatus.pending).length;

  int get failedCount =>
      _items.where((m) => m.status == MutationStatus.failed).length;

  int get totalCount => _items.length;

  int pendingCountForServer(String serverId) => _items
      .where(
        (m) => m.serverId == serverId && m.status == MutationStatus.pending,
      )
      .length;

  int failedCountForServer(String serverId) => _items
      .where((m) => m.serverId == serverId && m.status == MutationStatus.failed)
      .length;

  /// Loads persisted mutations from [_storage]. Tolerates missing or corrupt
  /// payloads by starting cleanly without throwing.
  Future<void> load() async {
    final raw = await storage.readRaw();
    _items.clear();
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) {
          final entries = decoded['mutations'];
          if (entries is List) {
            for (final entry in entries) {
              if (entry is Map) {
                try {
                  final map = entry.map(
                    (k, v) => MapEntry<String, Object?>(k.toString(), v),
                  );
                  final mutation = OfflineMutation.fromJson(map);
                  if (mutation.id.isNotEmpty && mutation.serverId.isNotEmpty) {
                    _items.add(mutation);
                  }
                } catch (_) {
                  // Skip malformed individual entry rather than dropping the
                  // entire persisted queue.
                }
              }
            }
          }
        }
      } catch (_) {
        // Corrupt JSON payload: fall back to empty queue.
      }
    }
    _loaded = true;
    notifyListeners();
  }

  /// Enqueues a server-scoped mutation, applying per-server coalescing rules
  /// against any existing *pending* mutation with the same [OfflineMutation.coalescingKey].
  Future<OfflineMutation> enqueue({
    required String serverId,
    required MutationType type,
    Map<String, Object?> payload = const <String, Object?>{},
  }) async {
    if (serverId.isEmpty) {
      throw ArgumentError.value(serverId, 'serverId', 'Must not be empty');
    }
    final now = _clock().toUtc();
    final incoming = OfflineMutation(
      id: _nextId(now),
      serverId: serverId,
      type: type,
      payload: payload,
      createdAt: now,
      updatedAt: now,
    );

    final key = incoming.coalescingKey;
    if (key != null) {
      _items.removeWhere(
        (existing) =>
            existing.status == MutationStatus.pending &&
            existing.serverId == serverId &&
            existing.coalescingKey == key,
      );
    }

    _items.add(incoming);
    await _persist();
    notifyListeners();
    return incoming;
  }

  /// Computes the exponential backoff delay for a 1-based [attemptNumber].
  Duration computeBackoff(int attemptNumber) {
    final clampedAttempt = math.max(1, attemptNumber);
    final exponent = math.min(clampedAttempt - 1, 30);
    final multiplier = 1 << exponent;
    final delayMs = baseRetryDelay.inMilliseconds * multiplier;
    return Duration(
      milliseconds: math.min(delayMs, maxRetryDelay.inMilliseconds),
    );
  }

  /// Replays pending mutations for [serverId] strictly in FIFO order.
  ///
  /// - Mutations belonging to other servers are never touched.
  /// - Permanent 4xx / domain errors are immediately dead-lettered into
  ///   [MutationStatus.failed] so subsequent FIFO items are not blocked.
  /// - Transient network / 5xx / 408 / 429 errors increment `retryCount`,
  ///   apply exponential backoff, and stop the current flush pass for
  ///   [serverId] to preserve FIFO ordering (or dead-letter once
  ///   `retryCount >= maxRetries`).
  /// - Pass `force: true` (e.g. on reconnect or manual "Flush Now") to bypass
  ///   pending backoff timers.
  Future<MutationFlushResult> flush({
    required String serverId,
    required MutationExecutor executor,
    bool force = false,
  }) async {
    if (serverId.isEmpty) {
      throw ArgumentError.value(serverId, 'serverId', 'Must not be empty');
    }
    if (_flushingServers.contains(serverId)) {
      return MutationFlushResult(
        serverId: serverId,
        succeeded: 0,
        retried: 0,
        deadLettered: 0,
        skippedBackoff: 0,
        remainingPending: pendingCountForServer(serverId),
        remainingFailed: failedCountForServer(serverId),
      );
    }

    _flushingServers.add(serverId);
    notifyListeners();

    var succeeded = 0;
    var retried = 0;
    var deadLettered = 0;
    var skippedBackoff = 0;
    var dirty = false;

    try {
      // Snapshot the current FIFO pending IDs for this server so new mutations
      // enqueued mid-flush are processed on the next pass.
      final candidateIds = <String>[
        for (final m in _items)
          if (m.serverId == serverId && m.status == MutationStatus.pending) m.id,
      ];

      for (final id in candidateIds) {
        final index = _items.indexWhere((m) => m.id == id);
        if (index < 0) continue;
        final current = _items[index];
        if (current.status != MutationStatus.pending ||
            current.serverId != serverId) {
          continue;
        }

        final now = _clock().toUtc();
        if (!force && !current.isEligibleAt(now)) {
          skippedBackoff++;
          // Preserve strict FIFO ordering for this server when the head item is
          // still waiting on backoff.
          break;
        }

        try {
          await executor(current);
          final removeIndex = _items.indexWhere((m) => m.id == id);
          if (removeIndex >= 0) {
            _items.removeAt(removeIndex);
            dirty = true;
          }
          succeeded++;
        } catch (error) {
          final errNow = _clock().toUtc();
          final permanent = isPermanentMutationError(error);
          final statusCode = _extractStatusCode(error);
          final message = _extractErrorMessage(error);
          final updateIndex = _items.indexWhere((m) => m.id == id);
          if (updateIndex < 0) continue;

          if (permanent) {
            _items[updateIndex] = _items[updateIndex].copyWith(
              status: MutationStatus.failed,
              updatedAt: errNow,
              clearNextRetryAt: true,
              lastError: message,
              lastStatusCode: statusCode,
              clearLastStatusCode: statusCode == null,
              isPermanentFailure: true,
            );
            deadLettered++;
            dirty = true;
            // Permanent 4xx is dead-lettered; continue FIFO replay for
            // remaining mutations.
            continue;
          }

          final nextAttempts = _items[updateIndex].retryCount + 1;
          if (nextAttempts >= maxRetries) {
            _items[updateIndex] = _items[updateIndex].copyWith(
              status: MutationStatus.failed,
              retryCount: nextAttempts,
              updatedAt: errNow,
              clearNextRetryAt: true,
              lastError: message,
              lastStatusCode: statusCode,
              clearLastStatusCode: statusCode == null,
              isPermanentFailure: false,
            );
            deadLettered++;
            dirty = true;
            // Exhausted retries: move to dead-letter and stop this pass since
            // the failure was transient (network/5xx).
            break;
          }

          final delay = computeBackoff(nextAttempts);
          _items[updateIndex] = _items[updateIndex].copyWith(
            retryCount: nextAttempts,
            updatedAt: errNow,
            nextRetryAt: errNow.add(delay),
            lastError: message,
            lastStatusCode: statusCode,
            clearLastStatusCode: statusCode == null,
            isPermanentFailure: false,
          );
          retried++;
          dirty = true;
          // Stop this server's FIFO pass on transient failure so later
          // mutations do not overtake the failed one.
          break;
        }
      }

      _lastFlushAt = _clock().toUtc();
      if (dirty) {
        await _persist();
      }
    } finally {
      _flushingServers.remove(serverId);
      notifyListeners();
    }

    return MutationFlushResult(
      serverId: serverId,
      succeeded: succeeded,
      retried: retried,
      deadLettered: deadLettered,
      skippedBackoff: skippedBackoff,
      remainingPending: pendingCountForServer(serverId),
      remainingFailed: failedCountForServer(serverId),
    );
  }

  /// Moves failed (dead-letter) mutations back to [MutationStatus.pending],
  /// resetting retry counters and backoff timers.
  ///
  /// When [serverId] is provided, only failed mutations for that server are
  /// requeued. Returns the number of mutations moved back to pending.
  Future<int> retryFailed({String? serverId}) async {
    final now = _clock().toUtc();
    var moved = 0;
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (item.status != MutationStatus.failed) continue;
      if (serverId != null && item.serverId != serverId) continue;
      _items[i] = item.copyWith(
        status: MutationStatus.pending,
        retryCount: 0,
        updatedAt: now,
        clearNextRetryAt: true,
        clearLastError: true,
        clearLastStatusCode: true,
        isPermanentFailure: false,
      );
      moved++;
    }
    if (moved > 0) {
      await _persist();
      notifyListeners();
    }
    return moved;
  }

  /// Moves a single failed mutation back to [MutationStatus.pending].
  Future<bool> retryMutation(String id) async {
    final index = _items.indexWhere(
      (m) => m.id == id && m.status == MutationStatus.failed,
    );
    if (index < 0) return false;
    _items[index] = _items[index].copyWith(
      status: MutationStatus.pending,
      retryCount: 0,
      updatedAt: _clock().toUtc(),
      clearNextRetryAt: true,
      clearLastError: true,
      clearLastStatusCode: true,
      isPermanentFailure: false,
    );
    await _persist();
    notifyListeners();
    return true;
  }

  /// Permanently removes failed (dead-letter) mutations.
  ///
  /// When [serverId] is provided, only failed mutations for that server are
  /// cleared. Returns the number of removed items.
  Future<int> clearFailed({String? serverId}) async {
    final before = _items.length;
    _items.removeWhere(
      (m) =>
          m.status == MutationStatus.failed &&
          (serverId == null || m.serverId == serverId),
    );
    final removed = before - _items.length;
    if (removed > 0) {
      await _persist();
      notifyListeners();
    }
    return removed;
  }

  /// Removes a single mutation (pending or failed) by [id].
  Future<bool> removeMutation(String id) async {
    final before = _items.length;
    _items.removeWhere((m) => m.id == id);
    if (_items.length == before) return false;
    await _persist();
    notifyListeners();
    return true;
  }

  String _nextId(DateTime now) {
    final generator = idGenerator;
    if (generator != null) return generator();
    _idCounter++;
    return 'mut_${now.millisecondsSinceEpoch}_$_idCounter';
  }

  Future<void> _persist() async {
    final payload = <String, Object?>{
      'version': schemaVersion,
      'mutations': <Map<String, Object?>>[
        for (final item in _items) item.toJson(),
      ],
    };
    await storage.writeRaw(jsonEncode(payload));
  }

  static int? _extractStatusCode(Object error) {
    if (error is MutationExecutionException) return error.statusCode;
    if (error is SubsonicException && !error.isNetworkError) return error.code;
    return null;
  }

  static String _extractErrorMessage(Object error) {
    if (error is MutationExecutionException) return error.message;
    if (error is SubsonicException) return error.message;
    return error.toString();
  }
}
