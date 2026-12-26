import 'dart:convert';

import '../persistence/app_database.dart';

/// Represents an album or playlist marked "Keep Synced Offline" for two-way
/// download synchronization and reference-counted pruning.
class SyncedCollection {
  const SyncedCollection({
    required this.id,
    required this.type,
    required this.title,
    this.subtitle = '',
    this.coverId = '',
    this.trackIds = const [],
    this.keepSynced = true,
    this.lastSyncedAt,
  });

  /// Container identifier (playlist ID or album ID).
  final String id;

  /// Container type: `'playlist'` or `'album'`.
  final String type;

  final String title;
  final String subtitle;
  final String coverId;

  /// Track IDs last known to belong to this collection.
  final List<String> trackIds;

  /// Whether automatic/manual two-way sync is enabled for this collection.
  final bool keepSynced;

  /// Timestamp of the last completed sync, if any.
  final DateTime? lastSyncedAt;

  String get storageKey => '$type:$id';

  SyncedCollection copyWith({
    String? id,
    String? type,
    String? title,
    String? subtitle,
    String? coverId,
    List<String>? trackIds,
    bool? keepSynced,
    DateTime? lastSyncedAt,
  }) => SyncedCollection(
    id: id ?? this.id,
    type: type ?? this.type,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    coverId: coverId ?? this.coverId,
    trackIds: trackIds != null
        ? List<String>.unmodifiable(trackIds)
        : this.trackIds,
    keepSynced: keepSynced ?? this.keepSynced,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'title': title,
    'subtitle': subtitle,
    'coverId': coverId,
    'trackIds': trackIds,
    'keepSynced': keepSynced,
    if (lastSyncedAt != null)
      'lastSyncedAtMs': lastSyncedAt!.millisecondsSinceEpoch,
  };

  factory SyncedCollection.fromJson(Map<String, dynamic> json) {
    final rawTrackIds = json['trackIds'];
    final trackIds = rawTrackIds is List
        ? [for (final item in rawTrackIds) item.toString()]
        : const <String>[];
    final lastSyncedMs = json['lastSyncedAtMs'];
    return SyncedCollection(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'playlist').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      coverId: (json['coverId'] ?? '').toString(),
      trackIds: List<String>.unmodifiable(trackIds),
      keepSynced: json['keepSynced'] is bool
          ? json['keepSynced'] as bool
          : true,
      lastSyncedAt: lastSyncedMs is int
          ? DateTime.fromMillisecondsSinceEpoch(lastSyncedMs)
          : null,
    );
  }
}

/// Persists [SyncedCollection] entries, individually pinned track IDs, and
/// download concurrency preference in [AppDatabase]'s KV settings store.
class SyncedCollectionStore {
  SyncedCollectionStore(this._db);

  final AppDatabase _db;

  static const String _concurrencyKey = 'downloads.max_concurrent';

  static String _collectionsKey(String serverId) =>
      'downloads.synced_collections.$serverId';

  static String _pinnedTracksKey(String serverId) =>
      'downloads.pinned_tracks.$serverId';

  Future<int?> loadMaxConcurrent() async {
    final raw = await _db.getSetting(_concurrencyKey);
    if (raw == null || raw.isEmpty) return null;
    return int.tryParse(raw.trim());
  }

  Future<void> saveMaxConcurrent(int value) async {
    await _db.setSetting(_concurrencyKey, value.toString());
  }

  Future<List<SyncedCollection>> loadCollections(String serverId) async {
    if (serverId.isEmpty) return const [];
    final raw = await _db.getSetting(_collectionsKey(serverId));
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic> &&
              (item['id']?.toString().isNotEmpty ?? false))
            SyncedCollection.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCollections(
    String serverId,
    List<SyncedCollection> collections,
  ) async {
    if (serverId.isEmpty) return;
    final encoded = jsonEncode([for (final c in collections) c.toJson()]);
    await _db.setSetting(_collectionsKey(serverId), encoded);
  }

  Future<List<SyncedCollection>> upsertCollection(
    String serverId,
    SyncedCollection collection,
  ) async {
    final current = List<SyncedCollection>.of(await loadCollections(serverId));
    final idx = current.indexWhere(
      (c) => c.id == collection.id && c.type == collection.type,
    );
    if (idx >= 0) {
      current[idx] = collection;
    } else {
      current.add(collection);
    }
    await saveCollections(serverId, current);
    return current;
  }

  Future<List<SyncedCollection>> removeCollection(
    String serverId,
    String type,
    String id,
  ) async {
    final current = List<SyncedCollection>.of(await loadCollections(serverId));
    current.removeWhere((c) => c.id == id && c.type == type);
    await saveCollections(serverId, current);
    return current;
  }

  Future<Set<String>> loadPinnedTrackIds(String serverId) async {
    if (serverId.isEmpty) return const {};
    final raw = await _db.getSetting(_pinnedTracksKey(serverId));
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const {};
      return {
        for (final item in decoded)
          if (item.toString().isNotEmpty) item.toString(),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> savePinnedTrackIds(
    String serverId,
    Set<String> trackIds,
  ) async {
    if (serverId.isEmpty) return;
    await _db.setSetting(
      _pinnedTracksKey(serverId),
      jsonEncode(trackIds.toList()..sort()),
    );
  }

  Future<Set<String>> addPinnedTrackIds(
    String serverId,
    Iterable<String> trackIds,
  ) async {
    final current = Set<String>.of(await loadPinnedTrackIds(serverId));
    var changed = false;
    for (final id in trackIds) {
      if (id.isNotEmpty && current.add(id)) {
        changed = true;
      }
    }
    if (changed) {
      await savePinnedTrackIds(serverId, current);
    }
    return current;
  }

  Future<Set<String>> removePinnedTrackId(
    String serverId,
    String trackId,
  ) async {
    final current = Set<String>.of(await loadPinnedTrackIds(serverId));
    if (current.remove(trackId)) {
      await savePinnedTrackIds(serverId, current);
    }
    return current;
  }

  Future<void> clearForServer(String serverId) async {
    if (serverId.isEmpty) return;
    await _db.deleteSetting(_collectionsKey(serverId));
    await _db.deleteSetting(_pinnedTracksKey(serverId));
  }
}
