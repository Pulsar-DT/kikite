import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../api/subsonic_models.dart';
import 'secure_credential_store.dart';

part 'app_database.g.dart';

class Servers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get baseUrl => text()();
  TextColumn get authMode => text()();
  TextColumn get username => text().withDefault(const Constant(''))();
  TextColumn get credential => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  BoolColumn get isAdmin => boolean().withDefault(const Constant(false))();
  TextColumn get serverType => text().withDefault(const Constant(''))();
  TextColumn get serverVersion => text().withDefault(const Constant(''))();
  TextColumn get onzokuVersion => text().withDefault(const Constant(''))();
  TextColumn get extensionsJson => text().withDefault(const Constant('[]'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class KvSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

class AppLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get level => text()(); // info | warn | error
  TextColumn get message => text()();
}

class DownloadedTracks extends Table {
  TextColumn get serverId => text()();
  TextColumn get trackId => text()();
  TextColumn get title => text()();
  TextColumn get artist => text().withDefault(const Constant(''))();
  TextColumn get album => text().withDefault(const Constant(''))();
  TextColumn get coverId => text().withDefault(const Constant(''))();
  TextColumn get trackJson => text()();
  TextColumn get localPath => text().withDefault(const Constant(''))();
  TextColumn get coverPath => text().nullable()();
  TextColumn get lyricsJson => text().nullable()();
  TextColumn get qualityPreset => text().withDefault(const Constant('max'))();
  TextColumn get format => text().withDefault(const Constant('raw'))();
  IntColumn get bitRate => integer().withDefault(const Constant(0))();
  IntColumn get fileBytes => integer().withDefault(const Constant(0))();
  TextColumn get status =>
      text().withDefault(const Constant('queued'))(); // queued|downloading|completed|failed
  IntColumn get bytesReceived => integer().withDefault(const Constant(0))();
  IntColumn get totalBytes => integer().withDefault(const Constant(0))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastPlayedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {serverId, trackId};
}

class DownloadContainers extends Table {
  TextColumn get serverId => text()();
  TextColumn get containerType => text()(); // album | playlist
  TextColumn get containerId => text()();
  TextColumn get title => text()();
  TextColumn get subtitle => text().withDefault(const Constant(''))();
  TextColumn get coverId => text().withDefault(const Constant(''))();
  TextColumn get trackIdsJson => text().withDefault(const Constant('[]'))();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {serverId, containerType, containerId};
}

class UiCacheEntries extends Table {
  TextColumn get scopeKey => text()();
  TextColumn get cacheKey => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {scopeKey, cacheKey};
}

class PendingScrobbles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text()();
  TextColumn get trackId => text()();
  IntColumn get timestampMs => integer()();
  BoolColumn get submission => boolean().withDefault(const Constant(true))();
  IntColumn get createdAtMs => integer()();
}

@DriftDatabase(
  tables: [
    Servers,
    KvSettings,
    AppLogs,
    DownloadedTracks,
    DownloadContainers,
    UiCacheEntries,
    PendingScrobbles,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([
    QueryExecutor? executor,
    SecureCredentialStore? credentialStore,
  ]) : _credentialStore =
           credentialStore ??
           (executor == null
               ? createDefaultSecureCredentialStore()
               : SecureCredentialStore.inMemory()),
       super(executor ?? _openConnection());

  /// Sentinel stored in `servers.credential` once the real secret lives in
  /// [SecureCredentialStore]. Any non-empty SQLite value that differs from
  /// this sentinel is transparently migrated out of SQLite on read/save.
  static const String credentialStoredExternallySentinel =
      '__kikite_secure_cred__';

  final SecureCredentialStore _credentialStore;
  SecureCredentialStore get credentialStore => _credentialStore;

  static const int maxAppLogEntries = 500;
  static const int _appLogPruneInterval = 25;
  int _appLogInsertsSincePrune = 0;

  static const int maxUiCacheEntries = 1000;
  static const int _uiCachePruneInterval = 25;
  int _uiCacheWritesSincePrune = 0;

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _ensureIndexes();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(downloadedTracks);
        await m.createTable(downloadContainers);
      }
      if (from < 3) {
        await m.createTable(uiCacheEntries);
      }
      if (from < 4) {
        await m.createTable(pendingScrobbles);
      }
      await _ensureIndexes();
    },
  );

  Future<void> _ensureIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_downloaded_tracks_server_status '
      'ON downloaded_tracks (server_id, status)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_downloaded_tracks_server_cover '
      'ON downloaded_tracks (server_id, cover_path)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_downloaded_tracks_server_last_played '
      'ON downloaded_tracks (server_id, status, last_played_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_downloaded_tracks_server_added '
      'ON downloaded_tracks (server_id, added_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_download_containers_server_added '
      'ON download_containers (server_id, added_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_app_logs_level_id '
      'ON app_logs (level, id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_pending_scrobbles_server_id '
      'ON pending_scrobbles (server_id, id)',
    );
  }

  static QueryExecutor _openConnection() => driftDatabase(
    name: 'kikite_db',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );

  static const String _serverNetSettingPrefix = 'server_net::';

  Future<List<ServerConfig>> loadServers() async {
    final rows = await (select(servers)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    if (rows.isEmpty) return const [];
    final netRows = await (select(kvSettings)
          ..where((t) => t.key.like('$_serverNetSettingPrefix%')))
        .get();
    final netByServerId = <String, Map<String, dynamic>>{};
    for (final nr in netRows) {
      final serverId = nr.key.substring(_serverNetSettingPrefix.length);
      try {
        final decoded = jsonDecode(nr.value);
        if (decoded is Map<String, dynamic>) {
          netByServerId[serverId] = decoded;
        }
      } catch (_) {
        // Ignore corrupt JSON networking metadata cleanly.
      }
    }
    final configs = <ServerConfig>[];
    for (final row in rows) {
      String resolvedCredential;
      if (row.credential == credentialStoredExternallySentinel) {
        resolvedCredential = (await _credentialStore.read(row.id)) ?? '';
      } else if (row.credential.isNotEmpty) {
        // Transparently migrate plaintext credentials out of SQLite.
        resolvedCredential = row.credential;
        await _credentialStore.write(row.id, resolvedCredential);
        await (update(servers)..where((t) => t.id.equals(row.id))).write(
          const ServersCompanion(
            credential: Value(credentialStoredExternallySentinel),
          ),
        );
      } else {
        resolvedCredential = (await _credentialStore.read(row.id)) ?? '';
      }
      configs.add(
        _rowToServerConfig(
          row,
          credentialOverride: resolvedCredential,
          networkMeta: netByServerId[row.id],
        ),
      );
    }
    return configs;
  }

  Future<void> upsertServer(ServerConfig server) async {
    final String sqliteCredential;
    if (server.credential == credentialStoredExternallySentinel) {
      sqliteCredential = credentialStoredExternallySentinel;
    } else if (server.credential.isNotEmpty) {
      await _credentialStore.write(server.id, server.credential);
      sqliteCredential = credentialStoredExternallySentinel;
    } else {
      await _credentialStore.delete(server.id);
      sqliteCredential = '';
    }
    await into(servers).insertOnConflictUpdate(
      ServersCompanion.insert(
        id: server.id,
        name: server.name,
        baseUrl: server.baseUrl,
        authMode: server.authMode.id,
        username: Value(server.username),
        credential: sqliteCredential,
        isActive: Value(server.isActive),
        isAdmin: Value(server.isAdmin),
        serverType: Value(server.serverType),
        serverVersion: Value(server.serverVersion),
        onzokuVersion: Value(server.onzokuVersion),
        extensionsJson: Value(
          jsonEncode(server.extensions.map((e) => e.toJson()).toList()),
        ),
        updatedAt: Value(DateTime.now()),
      ),
    );
    final netKey = '$_serverNetSettingPrefix${server.id}';
    final localUrl = server.normalizedLocalUrl;
    if (localUrl == null &&
        server.customHeaders.isEmpty &&
        !server.allowSelfSignedCert) {
      await deleteSetting(netKey);
    } else {
      await setSetting(
        netKey,
        jsonEncode({
          'localUrl': ?localUrl,
          if (server.customHeaders.isNotEmpty)
            'customHeaders': server.customHeaders,
          if (server.allowSelfSignedCert) 'allowSelfSignedCert': true,
        }),
      );
    }
  }

  Future<void> setActiveServer(String serverId) async {
    await transaction(() async {
      await update(servers).write(const ServersCompanion(isActive: Value(false)));
      await (update(servers)..where((t) => t.id.equals(serverId))).write(
        const ServersCompanion(isActive: Value(true)),
      );
    });
  }

  Future<void> deleteServer(String serverId) async {
    await transaction(() async {
      await (delete(downloadedTracks)..where((t) => t.serverId.equals(serverId)))
          .go();
      await (delete(downloadContainers)
            ..where((t) => t.serverId.equals(serverId)))
          .go();
      await (delete(uiCacheEntries)..where(
            (t) =>
                t.scopeKey.equals(serverId) | t.scopeKey.like('$serverId::%'),
          ))
          .go();
      await (delete(pendingScrobbles)..where((t) => t.serverId.equals(serverId)))
          .go();
      await (delete(kvSettings)
            ..where((t) => t.key.equals('$_serverNetSettingPrefix$serverId')))
          .go();
      await (delete(servers)..where((t) => t.id.equals(serverId))).go();
    });
    await _credentialStore.delete(serverId);
  }

  Future<Map<String, String>> loadAllSettings() async {
    final rows = await select(kvSettings).get();
    return {for (final r in rows) r.key: r.value};
  }

  Future<String?> getSetting(String key) async {
    final row = await (select(kvSettings)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) async {
    await into(kvSettings).insertOnConflictUpdate(
      KvSettingsCompanion.insert(key: key, value: value),
    );
  }

  Future<void> setSettingsBatch(Map<String, String> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(kvSettings, [
        for (final entry in entries.entries)
          KvSettingsCompanion.insert(key: entry.key, value: entry.value),
      ]);
    });
  }

  Future<void> deleteSetting(String key) async {
    await (delete(kvSettings)..where((t) => t.key.equals(key))).go();
  }

  Future<UiCacheEntry?> readUiCache(String scopeKey, String cacheKey) {
    return (select(uiCacheEntries)
          ..where(
            (t) => t.scopeKey.equals(scopeKey) & t.cacheKey.equals(cacheKey),
          ))
        .getSingleOrNull();
  }

  Future<void> writeUiCache(
    String scopeKey,
    String cacheKey,
    String payloadJson,
  ) async {
    await into(uiCacheEntries).insertOnConflictUpdate(
      UiCacheEntriesCompanion.insert(
        scopeKey: scopeKey,
        cacheKey: cacheKey,
        payloadJson: payloadJson,
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (++_uiCacheWritesSincePrune >= _uiCachePruneInterval) {
      _uiCacheWritesSincePrune = 0;
      await _pruneUiCacheEntries();
    }
  }

  Future<void> _pruneUiCacheEntries({
    int maxEntries = maxUiCacheEntries,
  }) async {
    await customStatement(
      'DELETE FROM ui_cache_entries WHERE rowid NOT IN '
      '(SELECT rowid FROM ui_cache_entries ORDER BY updated_at DESC LIMIT ?)',
      [maxEntries],
    );
  }

  Future<int> countUiCacheEntries() async {
    final row = await customSelect(
      'SELECT COUNT(*) AS c FROM ui_cache_entries',
    ).getSingle();
    return row.read<int>('c');
  }

  Future<int> estimateUiCacheBytes() async {
    final row = await customSelect(
      'SELECT COALESCE(SUM(LENGTH(CAST(payload_json AS BLOB))), 0) AS b '
      'FROM ui_cache_entries',
    ).getSingle();
    return row.read<int>('b');
  }

  Future<void> clearAllUiCache() async {
    _uiCacheWritesSincePrune = 0;
    await delete(uiCacheEntries).go();
  }

  Future<void> deleteUiCacheByPrefix(
    String scopeKey,
    String cacheKeyPrefix,
  ) async {
    await (delete(uiCacheEntries)..where(
          (t) =>
              t.scopeKey.equals(scopeKey) &
              t.cacheKey.like('$cacheKeyPrefix%'),
        ))
        .go();
  }

  Future<void> deleteUiCache(String scopeKey, String cacheKey) async {
    await (delete(uiCacheEntries)
          ..where(
            (t) => t.scopeKey.equals(scopeKey) & t.cacheKey.equals(cacheKey),
          ))
        .go();
  }

  Future<void> clearUiCacheForServer(String serverId) async {
    await (delete(uiCacheEntries)..where(
          (t) =>
              t.scopeKey.equals(serverId) | t.scopeKey.like('$serverId::%'),
        ))
        .go();
  }

  /// Appends an entry to the ring buffer and caps total rows at [maxEntries].
  ///
  /// Returns the newly inserted [AppLog] row so callers can prepend it in memory
  /// without reloading the entire table.
  Future<AppLog> insertAppLog(
    String level,
    String message, {
    int maxEntries = maxAppLogEntries,
  }) async {
    final now = DateTime.now();
    final id = await into(appLogs).insert(
      AppLogsCompanion.insert(
        level: level,
        message: message,
        createdAt: Value(now),
      ),
    );
    final shouldPrune =
        maxEntries < _appLogPruneInterval ||
        ++_appLogInsertsSincePrune >= _appLogPruneInterval;
    if (shouldPrune) {
      _appLogInsertsSincePrune = 0;
      await transaction(() async {
        await customStatement(
          'DELETE FROM app_logs WHERE id NOT IN '
          '(SELECT id FROM app_logs ORDER BY id DESC LIMIT ?)',
          [maxEntries],
        );
      });
    }
    return AppLog(id: id, createdAt: now, level: level, message: message);
  }

  Future<List<AppLog>> insertAppLogsBatch(
    List<({String level, String message, DateTime createdAt})> entries, {
    int maxEntries = maxAppLogEntries,
  }) async {
    if (entries.isEmpty) return const [];
    final inserted = <AppLog>[];
    await transaction(() async {
      for (final e in entries) {
        final id = await into(appLogs).insert(
          AppLogsCompanion.insert(
            level: e.level,
            message: e.message,
            createdAt: Value(e.createdAt),
          ),
        );
        inserted.add(
          AppLog(
            id: id,
            createdAt: e.createdAt,
            level: e.level,
            message: e.message,
          ),
        );
      }
      _appLogInsertsSincePrune += entries.length;
      final shouldPrune =
          maxEntries < _appLogPruneInterval ||
          _appLogInsertsSincePrune >= _appLogPruneInterval;
      if (shouldPrune) {
        _appLogInsertsSincePrune = 0;
        await customStatement(
          'DELETE FROM app_logs WHERE id NOT IN '
          '(SELECT id FROM app_logs ORDER BY id DESC LIMIT ?)',
          [maxEntries],
        );
      }
    });
    return inserted;
  }

  Future<List<AppLog>> loadAppLogs({String? level}) async {
    final q = select(appLogs)..orderBy([(t) => OrderingTerm.desc(t.id)]);
    if (level != null && level.isNotEmpty && level != 'all') {
      q.where((t) => t.level.equals(level));
    }
    return q.get();
  }

  Future<void> clearAppLogs() async {
    _appLogInsertsSincePrune = 0;
    await delete(appLogs).go();
  }

  Stream<List<DownloadedTrack>> watchDownloadedTracks(String serverId) {
    return (select(downloadedTracks)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .watch();
  }

  Future<List<DownloadedTrack>> loadDownloadedTracks(String serverId) {
    return (select(downloadedTracks)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .get();
  }

  Future<List<DownloadedTrack>> loadAllDownloadedTracks() =>
      select(downloadedTracks).get();

  Future<DownloadedTrack?> getDownloadedTrack(
    String serverId,
    String trackId,
  ) {
    return (select(downloadedTracks)
          ..where(
            (t) =>
                t.serverId.equals(serverId) & t.trackId.equals(trackId),
          ))
        .getSingleOrNull();
  }

  Future<void> upsertDownloadedTrack(DownloadedTracksCompanion row) async {
    await into(downloadedTracks).insertOnConflictUpdate(row);
  }

  Future<void> upsertDownloadedTracks(
    List<DownloadedTracksCompanion> rows,
  ) async {
    if (rows.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(downloadedTracks, rows);
    });
  }

  Future<int> resetInterruptedDownloads(String serverId) {
    return (update(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.status.equals('downloading'),
        ))
        .write(const DownloadedTracksCompanion(status: Value('queued')));
  }

  Future<bool> hasCoverPathReference(String serverId, String coverPath) async {
    final rows = await (select(downloadedTracks)
          ..where(
            (t) =>
                t.serverId.equals(serverId) & t.coverPath.equals(coverPath),
          )
          ..limit(1))
        .get();
    return rows.isNotEmpty;
  }

  Future<void> updateDownloadProgress(
    String serverId,
    String trackId, {
    required String status,
    int? bytesReceived,
    int? totalBytes,
    String? errorMessage,
    String? localPath,
  }) async {
    await (update(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
        ))
        .write(
          DownloadedTracksCompanion(
            status: Value(status),
            bytesReceived:
                bytesReceived != null ? Value(bytesReceived) : const Value.absent(),
            totalBytes:
                totalBytes != null ? Value(totalBytes) : const Value.absent(),
            errorMessage: Value(errorMessage),
            localPath:
                localPath != null ? Value(localPath) : const Value.absent(),
          ),
        );
  }

  Future<void> markDownloadCompleted(
    String serverId,
    String trackId, {
    required String localPath,
    required int fileBytes,
    String? coverPath,
    String? lyricsJson,
  }) async {
    final now = DateTime.now();
    await (update(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
        ))
        .write(
          DownloadedTracksCompanion(
            status: const Value('completed'),
            localPath: Value(localPath),
            fileBytes: Value(fileBytes),
            bytesReceived: Value(fileBytes),
            totalBytes: Value(fileBytes),
            coverPath:
                coverPath != null ? Value(coverPath) : const Value.absent(),
            lyricsJson:
                lyricsJson != null ? Value(lyricsJson) : const Value.absent(),
            errorMessage: const Value(null),
            completedAt: Value(now),
            lastPlayedAt: Value(now),
          ),
        );
  }

  Future<void> updateDownloadLyricsJson(
    String serverId,
    String trackId,
    String lyricsJson,
  ) async {
    await (update(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
        ))
        .write(DownloadedTracksCompanion(lyricsJson: Value(lyricsJson)));
  }

  Future<void> updateDownloadTrackJson(
    String serverId,
    String trackId,
    String trackJson,
  ) async {
    await (update(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
        ))
        .write(DownloadedTracksCompanion(trackJson: Value(trackJson)));
  }

  Future<void> touchDownloadPlayed(String serverId, String trackId) async {
    await (update(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
        ))
        .write(DownloadedTracksCompanion(lastPlayedAt: Value(DateTime.now())));
  }

  Future<void> deleteDownloadedTrack(String serverId, String trackId) async {
    await (delete(downloadedTracks)..where(
          (t) => t.serverId.equals(serverId) & t.trackId.equals(trackId),
        ))
        .go();
  }

  Future<void> deleteDownloadedTracks(
    String serverId,
    Iterable<String> trackIds,
  ) async {
    final ids = trackIds.toList(growable: false);
    if (ids.isEmpty) return;
    const chunkSize = 500;
    await transaction(() async {
      for (var i = 0; i < ids.length; i += chunkSize) {
        final end = i + chunkSize < ids.length ? i + chunkSize : ids.length;
        final chunk = ids.sublist(i, end);
        await (delete(downloadedTracks)..where(
              (t) => t.serverId.equals(serverId) & t.trackId.isIn(chunk),
            ))
            .go();
      }
    });
  }

  Future<List<DownloadedTrack>> loadCompletedDownloadsOldestFirst(
    String serverId,
  ) {
    return (select(downloadedTracks)
          ..where(
            (t) =>
                t.serverId.equals(serverId) & t.status.equals('completed'),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.lastPlayedAt)]))
        .get();
  }

  Stream<List<DownloadContainer>> watchDownloadContainers(String serverId) {
    return (select(downloadContainers)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .watch();
  }

  Future<List<DownloadContainer>> loadDownloadContainers(String serverId) {
    return (select(downloadContainers)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .get();
  }

  Future<void> upsertDownloadContainer(DownloadContainersCompanion row) async {
    await into(downloadContainers).insertOnConflictUpdate(row);
  }

  Future<void> deleteDownloadContainer(
    String serverId,
    String containerType,
    String containerId,
  ) async {
    await (delete(downloadContainers)..where(
          (t) =>
              t.serverId.equals(serverId) &
              t.containerType.equals(containerType) &
              t.containerId.equals(containerId),
        ))
        .go();
  }

  Future<void> clearAllDownloadsForServer(String serverId) async {
    await transaction(() async {
      await (delete(downloadedTracks)..where((t) => t.serverId.equals(serverId)))
          .go();
      await (delete(downloadContainers)
            ..where((t) => t.serverId.equals(serverId)))
          .go();
    });
  }

  Future<int> enqueuePendingScrobble({
    required String serverId,
    required String trackId,
    required int timestampMs,
    bool submission = true,
    int? createdAtMs,
  }) {
    return into(pendingScrobbles).insert(
      PendingScrobblesCompanion.insert(
        serverId: serverId,
        trackId: trackId,
        timestampMs: timestampMs,
        submission: Value(submission),
        createdAtMs: createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<List<PendingScrobble>> getPendingScrobbles({
    String? serverId,
    int? limit,
  }) {
    final query = select(pendingScrobbles)
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    if (serverId != null) {
      query.where((t) => t.serverId.equals(serverId));
    }
    if (limit != null && limit > 0) {
      query.limit(limit);
    }
    return query.get();
  }

  Future<void> deletePendingScrobble(int id) async {
    await (delete(pendingScrobbles)..where((t) => t.id.equals(id))).go();
  }

  ServerConfig _rowToServerConfig(
    Server row, {
    String? credentialOverride,
    Map<String, dynamic>? networkMeta,
  }) {
    final exts = <OpenSubsonicExtension>[];
    try {
      final raw = jsonDecode(row.extensionsJson);
      if (raw is List<dynamic>) {
        for (final item in raw) {
          if (item is Map<String, dynamic>) {
            exts.add(OpenSubsonicExtension.fromJson(item));
          }
        }
      }
    } on FormatException {
      // Ignore corrupt persisted JSON extensions payload.
    }
    String? localUrl;
    final customHeaders = <String, String>{};
    var allowSelfSignedCert = false;
    if (networkMeta != null) {
      final rawLocal = networkMeta['localUrl']?.toString().trim();
      if (rawLocal != null && rawLocal.isNotEmpty) {
        localUrl = rawLocal;
      }
      final rawHeaders = networkMeta['customHeaders'];
      if (rawHeaders is Map) {
        for (final entry in rawHeaders.entries) {
          final k = entry.key?.toString().trim() ?? '';
          if (k.isNotEmpty) {
            customHeaders[k] = entry.value?.toString() ?? '';
          }
        }
      }
      allowSelfSignedCert = networkMeta['allowSelfSignedCert'] == true;
    }
    return ServerConfig(
      id: row.id,
      name: row.name,
      baseUrl: row.baseUrl,
      authMode: AuthMode.fromId(row.authMode),
      username: row.username,
      credential: credentialOverride ?? row.credential,
      isActive: row.isActive,
      isAdmin: row.isAdmin,
      serverType: row.serverType,
      serverVersion: row.serverVersion,
      onzokuVersion: row.onzokuVersion,
      extensions: exts,
      localUrl: localUrl,
      customHeaders: Map<String, String>.unmodifiable(customHeaders),
      allowSelfSignedCert: allowSelfSignedCert,
    );
  }
}
