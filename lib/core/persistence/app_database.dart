import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../api/subsonic_models.dart';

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

@DriftDatabase(
  tables: [Servers, KvSettings, AppLogs, DownloadedTracks, DownloadContainers],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openConnection());

  static const int maxAppLogEntries = 500;

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(downloadedTracks);
        await m.createTable(downloadContainers);
      }
    },
  );

  static QueryExecutor _openConnection() => driftDatabase(
    name: 'kikite_db',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );

  Future<List<ServerConfig>> loadServers() async {
    final rows = await (select(servers)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    return rows.map(_rowToServerConfig).toList();
  }

  Future<void> upsertServer(ServerConfig server) async {
    await into(servers).insertOnConflictUpdate(
      ServersCompanion.insert(
        id: server.id,
        name: server.name,
        baseUrl: server.baseUrl,
        authMode: server.authMode.id,
        username: Value(server.username),
        credential: server.credential,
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
    await (delete(servers)..where((t) => t.id.equals(serverId))).go();
  }

  Future<Map<String, String>> loadAllSettings() async {
    final rows = await select(kvSettings).get();
    return {for (final r in rows) r.key: r.value};
  }

  Future<void> setSetting(String key, String value) async {
    await into(kvSettings).insertOnConflictUpdate(
      KvSettingsCompanion.insert(key: key, value: value),
    );
  }

  /// Appends an entry to the ring buffer and caps total rows at [maxEntries].
  Future<void> insertAppLog(
    String level,
    String message, {
    int maxEntries = maxAppLogEntries,
  }) async {
    await into(appLogs).insert(
      AppLogsCompanion.insert(
        level: level,
        message: message,
        createdAt: Value(DateTime.now()),
      ),
    );
    final total = await appLogs.count().getSingle();
    if (total > maxEntries) {
      final excess = total - maxEntries;
      final oldest = await (select(appLogs)
            ..orderBy([(t) => OrderingTerm.asc(t.id)])
            ..limit(excess))
          .get();
      if (oldest.isNotEmpty) {
        final ids = oldest.map((e) => e.id).toList();
        await (delete(appLogs)..where((t) => t.id.isIn(ids))).go();
      }
    }
  }

  Future<List<AppLog>> loadAppLogs({String? level}) async {
    final q = select(appLogs)..orderBy([(t) => OrderingTerm.desc(t.id)]);
    if (level != null && level.isNotEmpty && level != 'all') {
      q.where((t) => t.level.equals(level));
    }
    return q.get();
  }

  Future<void> clearAppLogs() async {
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

  ServerConfig _rowToServerConfig(Server row) {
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
    return ServerConfig(
      id: row.id,
      name: row.name,
      baseUrl: row.baseUrl,
      authMode: AuthMode.fromId(row.authMode),
      username: row.username,
      credential: row.credential,
      isActive: row.isActive,
      isAdmin: row.isAdmin,
      serverType: row.serverType,
      serverVersion: row.serverVersion,
      onzokuVersion: row.onzokuVersion,
      extensions: exts,
    );
  }
}
