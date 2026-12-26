import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../api/subsonic_models.dart';
import 'database_directory.dart';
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

class LocalFolders extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get path => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastScannedAt => dateTime().nullable()();
  IntColumn get trackCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalTracks extends Table {
  TextColumn get id => text()();
  TextColumn get folderId => text()();
  TextColumn get filePath => text()();
  TextColumn get relativePath => text().withDefault(const Constant(''))();
  IntColumn get fileSize => integer().withDefault(const Constant(0))();
  IntColumn get modifiedAtMs => integer().withDefault(const Constant(0))();
  TextColumn get title => text()();
  TextColumn get artist => text().withDefault(const Constant(''))();
  TextColumn get albumArtist => text().withDefault(const Constant(''))();
  TextColumn get album => text().withDefault(const Constant(''))();
  TextColumn get artistId => text().withDefault(const Constant(''))();
  TextColumn get albumId => text().withDefault(const Constant(''))();
  TextColumn get genre => text().withDefault(const Constant(''))();
  IntColumn get year => integer().withDefault(const Constant(0))();
  IntColumn get trackNumber => integer().withDefault(const Constant(0))();
  IntColumn get discNumber => integer().withDefault(const Constant(0))();
  IntColumn get durationSec => integer().withDefault(const Constant(0))();
  IntColumn get bitRate => integer().withDefault(const Constant(0))();
  IntColumn get sampleRate => integer().nullable()();
  IntColumn get bitDepth => integer().nullable()();
  IntColumn get channels => integer().nullable()();
  TextColumn get suffix => text().withDefault(const Constant(''))();
  TextColumn get contentType => text().withDefault(const Constant(''))();
  RealColumn get rgTrackGain => real().nullable()();
  RealColumn get rgAlbumGain => real().nullable()();
  RealColumn get rgTrackPeak => real().nullable()();
  RealColumn get rgAlbumPeak => real().nullable()();
  TextColumn get coverId => text().withDefault(const Constant(''))();
  TextColumn get coverPath => text().nullable()();
  TextColumn get embeddedLyrics => text().nullable()();
  BoolColumn get starred => boolean().withDefault(const Constant(false))();
  DateTimeColumn get starredAt => dateTime().nullable()();
  IntColumn get userRating => integer().withDefault(const Constant(0))();
  IntColumn get playCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastPlayedAt => dateTime().nullable()();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalPlaylists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get comment => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalPlaylistEntries extends Table {
  TextColumn get playlistId => text()();
  IntColumn get position => integer()();
  TextColumn get trackId => text()();

  @override
  Set<Column> get primaryKey => {playlistId, position};
}

class LocalPlayEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackId => text()();
  IntColumn get playedAtMs => integer()();
}

/// Aggregate statistics snapshot for the local folder library.
class LocalLibraryStats {
  const LocalLibraryStats({
    required this.trackCount,
    required this.albumCount,
    required this.artistCount,
    required this.genreCount,
    required this.playlistCount,
    required this.totalDurationSec,
    required this.totalFileBytes,
    required this.totalPlayCount,
    required this.playEventsCount,
    required this.starredTrackCount,
  });

  final int trackCount;
  final int albumCount;
  final int artistCount;
  final int genreCount;
  final int playlistCount;
  final int totalDurationSec;
  final int totalFileBytes;
  final int totalPlayCount;
  final int playEventsCount;
  final int starredTrackCount;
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
    LocalFolders,
    LocalTracks,
    LocalPlaylists,
    LocalPlaylistEntries,
    LocalPlayEvents,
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
  int get schemaVersion => 5;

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
      if (from < 5) {
        await m.createTable(localFolders);
        await m.createTable(localTracks);
        await m.createTable(localPlaylists);
        await m.createTable(localPlaylistEntries);
        await m.createTable(localPlayEvents);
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
    await customStatement(
      'CREATE INDEX IF NOT EXISTS local_tracks_folder_id '
      'ON local_tracks (folder_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS local_tracks_album_id '
      'ON local_tracks (album_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS local_tracks_artist_id '
      'ON local_tracks (artist_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS local_tracks_file_path '
      'ON local_tracks (file_path)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS local_tracks_cover_id '
      'ON local_tracks (cover_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS local_play_events_played_at '
      'ON local_play_events (played_at_ms)',
    );
  }

  static QueryExecutor _openConnection() => driftDatabase(
    name: 'kikite_db',
    native: const DriftNativeOptions(
      databaseDirectory: resolveAppDatabaseDirectory,
    ),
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

  // ---------------------------------------------------------------------------
  // Local Folders DAO
  // ---------------------------------------------------------------------------

  Stream<List<LocalFolder>> watchLocalFolders() {
    return (select(localFolders)
          ..orderBy([
            (t) => OrderingTerm.asc(t.addedAt),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Future<List<LocalFolder>> loadLocalFolders({bool enabledOnly = false}) {
    final query = select(localFolders)
      ..orderBy([
        (t) => OrderingTerm.asc(t.addedAt),
        (t) => OrderingTerm.asc(t.name),
      ]);
    if (enabledOnly) {
      query.where((t) => t.enabled.equals(true));
    }
    return query.get();
  }

  Future<LocalFolder?> getLocalFolder(String id) {
    return (select(localFolders)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<LocalFolder?> getLocalFolderByPath(String path) {
    return (select(localFolders)..where((t) => t.path.equals(path)))
        .getSingleOrNull();
  }

  Future<void> upsertLocalFolder(LocalFoldersCompanion row) async {
    await into(localFolders).insertOnConflictUpdate(row);
  }

  Future<void> setLocalFolderEnabled(String folderId, bool enabled) async {
    await (update(localFolders)..where((t) => t.id.equals(folderId))).write(
      LocalFoldersCompanion(enabled: Value(enabled)),
    );
  }

  Future<void> updateLocalFolderScanMetadata(
    String folderId, {
    required DateTime scannedAt,
    required int trackCount,
  }) async {
    await (update(localFolders)..where((t) => t.id.equals(folderId))).write(
      LocalFoldersCompanion(
        lastScannedAt: Value(scannedAt),
        trackCount: Value(trackCount),
      ),
    );
  }

  Future<void> deleteLocalFolder(String folderId) async {
    await transaction(() async {
      await _deleteLocalTracksByFolderInternal(folderId);
      await (delete(localFolders)..where((t) => t.id.equals(folderId))).go();
    });
  }

  // ---------------------------------------------------------------------------
  // Local Tracks DAO
  // ---------------------------------------------------------------------------

  Future<List<String>> _disabledLocalFolderIds() async {
    final rows = await (select(localFolders)
          ..where((t) => t.enabled.equals(false)))
        .get();
    return [for (final r in rows) r.id];
  }

  Future<void> _deleteOrphanedPlaylistEntries(List<String> trackIds) async {
    if (trackIds.isEmpty) return;
    final affectedPlaylists = <String>{};
    const chunkSize = 500;
    for (var i = 0; i < trackIds.length; i += chunkSize) {
      final end =
          i + chunkSize < trackIds.length ? i + chunkSize : trackIds.length;
      final chunk = trackIds.sublist(i, end);
      final rows = await (select(localPlaylistEntries)
            ..where((t) => t.trackId.isIn(chunk)))
          .get();
      for (final row in rows) {
        affectedPlaylists.add(row.playlistId);
      }
      await (delete(localPlaylistEntries)
            ..where((t) => t.trackId.isIn(chunk)))
          .go();
    }
    for (final playlistId in affectedPlaylists) {
      final remaining = await loadLocalPlaylistEntries(playlistId);
      var needsCompact = false;
      for (var i = 0; i < remaining.length; i++) {
        if (remaining[i].position != i) {
          needsCompact = true;
          break;
        }
      }
      if (!needsCompact) continue;
      await (delete(localPlaylistEntries)
            ..where((t) => t.playlistId.equals(playlistId)))
          .go();
      if (remaining.isNotEmpty) {
        await batch((b) {
          b.insertAll(localPlaylistEntries, [
            for (var i = 0; i < remaining.length; i++)
              LocalPlaylistEntriesCompanion.insert(
                playlistId: playlistId,
                position: i,
                trackId: remaining[i].trackId,
              ),
          ]);
        });
      }
    }
  }

  Future<int> _deleteLocalTracksByFolderInternal(String folderId) async {
    final existing = await (select(localTracks)
          ..where((t) => t.folderId.equals(folderId)))
        .get();
    if (existing.isEmpty) return 0;
    await _deleteOrphanedPlaylistEntries([for (final t in existing) t.id]);
    return (delete(localTracks)..where((t) => t.folderId.equals(folderId)))
        .go();
  }

  Stream<List<LocalTrack>> watchLocalTracks({String? folderId}) {
    final query = select(localTracks)
      ..orderBy([
        (t) => OrderingTerm.asc(t.album),
        (t) => OrderingTerm.asc(t.discNumber),
        (t) => OrderingTerm.asc(t.trackNumber),
        (t) => OrderingTerm.asc(t.title),
      ]);
    if (folderId != null) {
      query.where((t) => t.folderId.equals(folderId));
    }
    return query.watch();
  }

  Future<List<LocalTrack>> loadLocalTracks({
    String? folderId,
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..orderBy([
        (t) => OrderingTerm.asc(t.album),
        (t) => OrderingTerm.asc(t.discNumber),
        (t) => OrderingTerm.asc(t.trackNumber),
        (t) => OrderingTerm.asc(t.title),
      ]);
    if (folderId != null) {
      query.where((t) => t.folderId.equals(folderId));
    } else if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    return query.get();
  }

  Future<LocalTrack?> getLocalTrack(String id) {
    return (select(localTracks)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<List<LocalTrack>> getLocalTracksByIds(Iterable<String> ids) async {
    final idList = ids.toSet().toList(growable: false);
    if (idList.isEmpty) return const [];
    const chunkSize = 500;
    final results = <LocalTrack>[];
    for (var i = 0; i < idList.length; i += chunkSize) {
      final end = i + chunkSize < idList.length ? i + chunkSize : idList.length;
      final chunk = idList.sublist(i, end);
      final rows = await (select(localTracks)
            ..where((t) => t.id.isIn(chunk)))
          .get();
      results.addAll(rows);
    }
    return results;
  }

  Future<LocalTrack?> getLocalTrackByFilePath(String filePath) {
    return (select(localTracks)
          ..where((t) => t.filePath.equals(filePath))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<LocalTrack?> getLocalTrackByCoverId(String coverId) {
    return (select(localTracks)
          ..where((t) => t.coverId.equals(coverId))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<List<LocalTrack>> loadLocalTracksByAlbum(
    String albumId, {
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..where((t) => t.albumId.equals(albumId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.discNumber),
        (t) => OrderingTerm.asc(t.trackNumber),
        (t) => OrderingTerm.asc(t.title),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    return query.get();
  }

  Future<List<LocalTrack>> loadLocalTracksByArtist(
    String artistId, {
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..where((t) => t.artistId.equals(artistId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.year),
        (t) => OrderingTerm.asc(t.album),
        (t) => OrderingTerm.asc(t.discNumber),
        (t) => OrderingTerm.asc(t.trackNumber),
        (t) => OrderingTerm.asc(t.title),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    return query.get();
  }

  Future<List<LocalTrack>> loadLocalTracksByGenre(
    String genre, {
    int offset = 0,
    int limit = 500,
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..where((t) => t.genre.lower().equals(genre.trim().toLowerCase()))
      ..orderBy([
        (t) => OrderingTerm.asc(t.artist),
        (t) => OrderingTerm.asc(t.album),
        (t) => OrderingTerm.asc(t.discNumber),
        (t) => OrderingTerm.asc(t.trackNumber),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    if (limit > 0) {
      query.limit(limit, offset: offset > 0 ? offset : null);
    }
    return query.get();
  }

  Future<void> upsertLocalTrack(LocalTracksCompanion row) async {
    await into(localTracks).insertOnConflictUpdate(row);
  }

  Future<void> upsertLocalTracks(List<LocalTracksCompanion> rows) async {
    if (rows.isEmpty) return;
    const chunkSize = 500;
    await transaction(() async {
      for (var i = 0; i < rows.length; i += chunkSize) {
        final end = i + chunkSize < rows.length ? i + chunkSize : rows.length;
        final chunk = rows.sublist(i, end);
        await batch((b) {
          b.insertAllOnConflictUpdate(localTracks, chunk);
        });
      }
    });
  }

  Future<int> deleteLocalTrack(String id) async {
    return transaction(() async {
      await _deleteOrphanedPlaylistEntries([id]);
      return (delete(localTracks)..where((t) => t.id.equals(id))).go();
    });
  }

  Future<int> deleteLocalTracksInFolder(String folderId) {
    return transaction(() => _deleteLocalTracksByFolderInternal(folderId));
  }

  Future<int> deleteMissingLocalTracksInFolder(
    String folderId,
    Set<String> presentTrackIds,
  ) async {
    return transaction(() async {
      final existing = await (select(localTracks)
            ..where((t) => t.folderId.equals(folderId)))
          .get();
      final missingIds = <String>[
        for (final track in existing)
          if (!presentTrackIds.contains(track.id)) track.id,
      ];
      if (missingIds.isEmpty) return 0;
      await _deleteOrphanedPlaylistEntries(missingIds);
      var deleted = 0;
      const chunkSize = 500;
      for (var i = 0; i < missingIds.length; i += chunkSize) {
        final end = i + chunkSize < missingIds.length
            ? i + chunkSize
            : missingIds.length;
        final chunk = missingIds.sublist(i, end);
        deleted += await (delete(localTracks)
              ..where((t) => t.folderId.equals(folderId) & t.id.isIn(chunk)))
            .go();
      }
      return deleted;
    });
  }

  Future<int> countLocalTracksInFolder(String folderId) async {
    final row = await customSelect(
      'SELECT COUNT(*) AS c FROM local_tracks WHERE folder_id = ?',
      variables: [Variable.withString(folderId)],
    ).getSingle();
    return row.read<int>('c');
  }

  Future<void> setLocalTrackStarred(
    String trackId, {
    required bool starred,
    DateTime? starredAt,
  }) async {
    await (update(localTracks)..where((t) => t.id.equals(trackId))).write(
      LocalTracksCompanion(
        starred: Value(starred),
        starredAt: Value(starred ? (starredAt ?? DateTime.now()) : null),
      ),
    );
  }

  Future<void> setLocalAlbumStarred(
    String albumId, {
    required bool starred,
    DateTime? starredAt,
  }) async {
    await (update(localTracks)..where((t) => t.albumId.equals(albumId))).write(
      LocalTracksCompanion(
        starred: Value(starred),
        starredAt: Value(starred ? (starredAt ?? DateTime.now()) : null),
      ),
    );
  }

  Future<void> setLocalArtistStarred(
    String artistId, {
    required bool starred,
    DateTime? starredAt,
  }) async {
    await (update(localTracks)..where((t) => t.artistId.equals(artistId)))
        .write(
          LocalTracksCompanion(
            starred: Value(starred),
            starredAt: Value(starred ? (starredAt ?? DateTime.now()) : null),
          ),
        );
  }

  Future<void> setLocalTrackRating(String trackId, int rating) async {
    final clamped = rating.clamp(0, 5);
    await (update(localTracks)..where((t) => t.id.equals(trackId))).write(
      LocalTracksCompanion(userRating: Value(clamped)),
    );
  }

  Future<void> recordLocalTrackPlay(
    String trackId, {
    DateTime? playedAt,
  }) async {
    final now = playedAt ?? DateTime.now();
    await transaction(() async {
      await (update(localTracks)..where((t) => t.id.equals(trackId))).write(
        LocalTracksCompanion.custom(
          playCount: localTracks.playCount + const Constant(1),
          lastPlayedAt: Variable<DateTime>(now),
        ),
      );
      await into(localPlayEvents).insert(
        LocalPlayEventsCompanion.insert(
          trackId: trackId,
          playedAtMs: now.millisecondsSinceEpoch,
        ),
      );
    });
  }

  Future<List<LocalTrack>> loadRecentLocalTracks({
    int limit = 50,
    int offset = 0,
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..where((t) => t.lastPlayedAt.isNotNull())
      ..orderBy([(t) => OrderingTerm.desc(t.lastPlayedAt)]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    if (limit > 0) {
      query.limit(limit, offset: offset > 0 ? offset : null);
    }
    return query.get();
  }

  Future<List<LocalTrack>> loadFrequentLocalTracks({
    int limit = 50,
    int offset = 0,
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..where((t) => t.playCount.isBiggerThanValue(0))
      ..orderBy([
        (t) => OrderingTerm.desc(t.playCount),
        (t) => OrderingTerm.desc(t.lastPlayedAt),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    if (limit > 0) {
      query.limit(limit, offset: offset > 0 ? offset : null);
    }
    return query.get();
  }

  Future<List<LocalTrack>> loadNewestLocalTracks({
    int limit = 50,
    int offset = 0,
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..orderBy([
        (t) => OrderingTerm.desc(t.addedAt),
        (t) => OrderingTerm.desc(t.modifiedAtMs),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    if (limit > 0) {
      query.limit(limit, offset: offset > 0 ? offset : null);
    }
    return query.get();
  }

  Future<List<LocalTrack>> loadRandomLocalTracks({
    int limit = 50,
    String? genre,
    int? fromYear,
    int? toYear,
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..orderBy([
        (_) => OrderingTerm(expression: const CustomExpression<Object>('RANDOM()')),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    final cleanGenre = genre?.trim() ?? '';
    if (cleanGenre.isNotEmpty) {
      query.where((t) => t.genre.lower().equals(cleanGenre.toLowerCase()));
    }
    if (fromYear != null && fromYear > 0) {
      query.where((t) => t.year.isBiggerOrEqualValue(fromYear));
    }
    if (toYear != null && toYear > 0) {
      query.where((t) => t.year.isSmallerOrEqualValue(toYear));
    }
    if (limit > 0) {
      query.limit(limit);
    }
    return query.get();
  }

  Future<List<LocalTrack>> loadStarredLocalTracks({
    bool includeDisabledFolders = false,
  }) async {
    final query = select(localTracks)
      ..where((t) => t.starred.equals(true))
      ..orderBy([
        (t) => OrderingTerm.desc(t.starredAt),
        (t) => OrderingTerm.asc(t.title),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    return query.get();
  }

  Future<List<LocalTrack>> searchLocalTracks(
    String queryText, {
    int limit = 50,
    int offset = 0,
    bool includeDisabledFolders = false,
  }) async {
    final needle = queryText.trim().toLowerCase();
    if (needle.isEmpty) {
      return loadNewestLocalTracks(
        limit: limit,
        offset: offset,
        includeDisabledFolders: includeDisabledFolders,
      );
    }
    final query = select(localTracks)
      ..where(
        (t) =>
            t.title.lower().contains(needle) |
            t.artist.lower().contains(needle) |
            t.albumArtist.lower().contains(needle) |
            t.album.lower().contains(needle) |
            t.genre.lower().contains(needle),
      )
      ..orderBy([
        (t) => OrderingTerm.asc(t.title),
        (t) => OrderingTerm.asc(t.artist),
      ]);
    if (!includeDisabledFolders) {
      final disabled = await _disabledLocalFolderIds();
      if (disabled.isNotEmpty) {
        query.where((t) => t.folderId.isNotIn(disabled));
      }
    }
    if (limit > 0) {
      query.limit(limit, offset: offset > 0 ? offset : null);
    }
    return query.get();
  }

  // ---------------------------------------------------------------------------
  // Local Playlists & Entries DAO
  // ---------------------------------------------------------------------------

  Stream<List<LocalPlaylist>> watchLocalPlaylists() {
    return (select(localPlaylists)
          ..orderBy([
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Future<List<LocalPlaylist>> loadLocalPlaylists() {
    return (select(localPlaylists)
          ..orderBy([
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .get();
  }

  Future<LocalPlaylist?> getLocalPlaylist(String id) {
    return (select(localPlaylists)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> upsertLocalPlaylist(LocalPlaylistsCompanion row) async {
    await into(localPlaylists).insertOnConflictUpdate(row);
  }

  Future<void> updateLocalPlaylistMeta(
    String id, {
    String? name,
    String? comment,
  }) async {
    await (update(localPlaylists)..where((t) => t.id.equals(id))).write(
      LocalPlaylistsCompanion(
        name: name != null ? Value(name) : const Value.absent(),
        comment: comment != null ? Value(comment) : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteLocalPlaylist(String id) async {
    await transaction(() async {
      await (delete(localPlaylistEntries)
            ..where((t) => t.playlistId.equals(id)))
          .go();
      await (delete(localPlaylists)..where((t) => t.id.equals(id))).go();
    });
  }

  Future<List<LocalPlaylistEntry>> loadLocalPlaylistEntries(String playlistId) {
    return (select(localPlaylistEntries)
          ..where((t) => t.playlistId.equals(playlistId))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
  }

  Future<List<LocalTrack>> loadLocalPlaylistTracks(
    String playlistId, {
    bool includeDisabledFolders = false,
  }) async {
    final entries = await loadLocalPlaylistEntries(playlistId);
    if (entries.isEmpty) return const [];
    final disabledFolders = includeDisabledFolders
        ? const <String>{}
        : (await _disabledLocalFolderIds()).toSet();
    final tracks = await getLocalTracksByIds([for (final e in entries) e.trackId]);
    final byId = {
      for (final t in tracks)
        if (!disabledFolders.contains(t.folderId)) t.id: t,
    };
    return [
      for (final e in entries)
        if (byId[e.trackId] != null) byId[e.trackId]!,
    ];
  }

  Future<void> replaceLocalPlaylistEntries(
    String playlistId,
    List<String> trackIds,
  ) async {
    await transaction(() async {
      await (delete(localPlaylistEntries)
            ..where((t) => t.playlistId.equals(playlistId)))
          .go();
      if (trackIds.isNotEmpty) {
        await batch((b) {
          b.insertAll(localPlaylistEntries, [
            for (var i = 0; i < trackIds.length; i++)
              LocalPlaylistEntriesCompanion.insert(
                playlistId: playlistId,
                position: i,
                trackId: trackIds[i],
              ),
          ]);
        });
      }
      await (update(localPlaylists)..where((t) => t.id.equals(playlistId)))
          .write(LocalPlaylistsCompanion(updatedAt: Value(DateTime.now())));
    });
  }

  Future<void> appendLocalPlaylistTracks(
    String playlistId,
    List<String> trackIds,
  ) async {
    if (trackIds.isEmpty) return;
    await transaction(() async {
      final existing = await loadLocalPlaylistEntries(playlistId);
      final startPos =
          existing.isEmpty ? 0 : existing.last.position + 1;
      await batch((b) {
        b.insertAll(localPlaylistEntries, [
          for (var i = 0; i < trackIds.length; i++)
            LocalPlaylistEntriesCompanion.insert(
              playlistId: playlistId,
              position: startPos + i,
              trackId: trackIds[i],
            ),
        ]);
      });
      await (update(localPlaylists)..where((t) => t.id.equals(playlistId)))
          .write(LocalPlaylistsCompanion(updatedAt: Value(DateTime.now())));
    });
  }

  Future<void> removeLocalPlaylistEntryPositions(
    String playlistId,
    Iterable<int> positions, {
    bool includeDisabledFolders = false,
  }) async {
    final toRemove = positions.toSet();
    if (toRemove.isEmpty) return;
    await transaction(() async {
      final existing = await loadLocalPlaylistEntries(playlistId);
      if (existing.isEmpty) return;
      final disabledFolders = includeDisabledFolders
          ? const <String>{}
          : (await _disabledLocalFolderIds()).toSet();
      final tracks = await getLocalTracksByIds([
        for (final e in existing) e.trackId,
      ]);
      final visibleTrackIds = {
        for (final t in tracks)
          if (!disabledFolders.contains(t.folderId)) t.id,
      };
      final rawIndicesToRemove = <int>{};
      var visibleIdx = 0;
      for (var rawIdx = 0; rawIdx < existing.length; rawIdx++) {
        if (!visibleTrackIds.contains(existing[rawIdx].trackId)) {
          continue;
        }
        if (toRemove.contains(visibleIdx)) {
          rawIndicesToRemove.add(rawIdx);
        }
        visibleIdx++;
      }
      if (rawIndicesToRemove.isEmpty) return;
      final remaining = <String>[
        for (var i = 0; i < existing.length; i++)
          if (!rawIndicesToRemove.contains(i)) existing[i].trackId,
      ];
      await (delete(localPlaylistEntries)
            ..where((t) => t.playlistId.equals(playlistId)))
          .go();
      if (remaining.isNotEmpty) {
        await batch((b) {
          b.insertAll(localPlaylistEntries, [
            for (var i = 0; i < remaining.length; i++)
              LocalPlaylistEntriesCompanion.insert(
                playlistId: playlistId,
                position: i,
                trackId: remaining[i],
              ),
          ]);
        });
      }
      await (update(localPlaylists)..where((t) => t.id.equals(playlistId)))
          .write(LocalPlaylistsCompanion(updatedAt: Value(DateTime.now())));
    });
  }

  Future<Map<String, ({int songCount, int durationSec, String coverId})>>
  loadLocalPlaylistSummaries({bool includeDisabledFolders = false}) async {
    final trackJoinFilter = includeDisabledFolders
        ? ''
        : ' AND t.folder_id NOT IN (SELECT id FROM local_folders WHERE enabled = 0)';
    final coverSubqueryFilter = includeDisabledFolders
        ? ''
        : ' AND t2.folder_id NOT IN (SELECT id FROM local_folders WHERE enabled = 0)';
    final rows = await customSelect(
      'SELECT '
      '  p.id AS playlist_id, '
      '  COUNT(t.id) AS song_count, '
      '  COALESCE(SUM(t.duration_sec), 0) AS duration_sec, '
      '  COALESCE(('
      '    SELECT t2.cover_id '
      '    FROM local_playlist_entries e2 '
      '    INNER JOIN local_tracks t2 ON t2.id = e2.track_id '
      '    WHERE e2.playlist_id = p.id AND t2.cover_id != \'\'$coverSubqueryFilter '
      '    ORDER BY e2.position ASC '
      '    LIMIT 1'
      '  ), \'\') AS cover_id '
      'FROM local_playlists p '
      'LEFT JOIN local_playlist_entries e ON e.playlist_id = p.id '
      'LEFT JOIN local_tracks t ON t.id = e.track_id$trackJoinFilter '
      'GROUP BY p.id',
    ).get();
    return {
      for (final row in rows)
        row.read<String>('playlist_id'): (
          songCount: row.read<int>('song_count'),
          durationSec: row.read<int>('duration_sec'),
          coverId: row.read<String>('cover_id'),
        ),
    };
  }

  // ---------------------------------------------------------------------------
  // Local Play Events & Stats DAO
  // ---------------------------------------------------------------------------

  Future<int> insertLocalPlayEvent({
    required String trackId,
    int? playedAtMs,
  }) {
    return into(localPlayEvents).insert(
      LocalPlayEventsCompanion.insert(
        trackId: trackId,
        playedAtMs: playedAtMs ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<List<LocalPlayEvent>> loadLocalPlayEvents({
    int? sinceMs,
    int? untilMs,
    int? limit,
  }) {
    final query = select(localPlayEvents)
      ..orderBy([(t) => OrderingTerm.desc(t.playedAtMs)]);
    if (sinceMs != null) {
      query.where((t) => t.playedAtMs.isBiggerOrEqualValue(sinceMs));
    }
    if (untilMs != null) {
      query.where((t) => t.playedAtMs.isSmallerOrEqualValue(untilMs));
    }
    if (limit != null && limit > 0) {
      query.limit(limit);
    }
    return query.get();
  }

  Future<void> clearLocalPlayEvents() async {
    await delete(localPlayEvents).go();
  }

  Future<LocalLibraryStats> loadLocalLibraryStats({
    int? sinceMs,
    bool includeDisabledFolders = false,
  }) async {
    final folderFilter = includeDisabledFolders
        ? ''
        : 'WHERE folder_id NOT IN (SELECT id FROM local_folders WHERE enabled = 0)';
    final trackRow = await customSelect(
      'SELECT '
      '  COUNT(*) AS track_count, '
      '  COUNT(DISTINCT CASE WHEN album_id != \'\' THEN album_id END) AS album_count, '
      '  COUNT(DISTINCT CASE WHEN artist_id != \'\' THEN artist_id END) AS artist_count, '
      '  COUNT(DISTINCT CASE WHEN genre != \'\' THEN genre END) AS genre_count, '
      '  COALESCE(SUM(duration_sec), 0) AS total_duration_sec, '
      '  COALESCE(SUM(file_size), 0) AS total_file_bytes, '
      '  COALESCE(SUM(play_count), 0) AS total_play_count, '
      '  COALESCE(SUM(CASE WHEN starred = 1 THEN 1 ELSE 0 END), 0) AS starred_track_count '
      'FROM local_tracks '
      '$folderFilter',
    ).getSingle();

    final playlistRow = await customSelect(
      'SELECT COUNT(*) AS c FROM local_playlists',
    ).getSingle();

    final eventRow = sinceMs == null
        ? await customSelect(
            'SELECT COUNT(*) AS c FROM local_play_events',
          ).getSingle()
        : await customSelect(
            'SELECT COUNT(*) AS c FROM local_play_events WHERE played_at_ms >= ?',
            variables: [Variable.withInt(sinceMs)],
          ).getSingle();

    return LocalLibraryStats(
      trackCount: trackRow.read<int>('track_count'),
      albumCount: trackRow.read<int>('album_count'),
      artistCount: trackRow.read<int>('artist_count'),
      genreCount: trackRow.read<int>('genre_count'),
      playlistCount: playlistRow.read<int>('c'),
      totalDurationSec: trackRow.read<int>('total_duration_sec'),
      totalFileBytes: trackRow.read<int>('total_file_bytes'),
      totalPlayCount: trackRow.read<int>('total_play_count'),
      playEventsCount: eventRow.read<int>('c'),
      starredTrackCount: trackRow.read<int>('starred_track_count'),
    );
  }

  Future<void> clearLocalLibrary() async {
    await transaction(() async {
      await delete(localPlaylistEntries).go();
      await delete(localPlaylists).go();
      await delete(localPlayEvents).go();
      await delete(localTracks).go();
      await delete(localFolders).go();
    });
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
