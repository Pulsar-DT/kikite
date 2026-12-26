import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../audio/playback_quality.dart';
import '../logging/app_logger.dart';
import '../persistence/app_database.dart';
import 'download_folder_service.dart';
import 'download_storage.dart';

enum DownloadTaskStatus { queued, downloading, completed, failed }

/// Filter chips available in `DownloadsScreen`.
enum OfflineFilterKind {
  all('All'),
  albums('Albums'),
  playlists('Playlists'),
  tracks('Tracks'),
  active('Active'),
  failed('Failed');

  const OfflineFilterKind(this.label);

  final String label;
}

/// Returns `true` if [entry] matches [rawQuery] across track title, artist,
/// album, format, bitrate, or quality preset.
bool matchesOfflineTrackQuery(OfflineTrackEntry entry, String rawQuery) {
  final q = rawQuery.trim().toLowerCase();
  if (q.isEmpty) return true;
  final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final haystack = [
    entry.track.title,
    entry.track.formattedArtist,
    entry.track.artist,
    entry.track.album,
    entry.format,
    entry.track.suffix,
    entry.qualityPreset,
    if (entry.bitRate > 0) '${entry.bitRate} kbps ${entry.bitRate}',
  ].join(' ').toLowerCase();
  for (final token in tokens) {
    if (!haystack.contains(token)) return false;
  }
  return true;
}

/// Filters [entries] by [query] and optional [statusFilter].
List<OfflineTrackEntry> filterOfflineTracks(
  Iterable<OfflineTrackEntry> entries, {
  String query = '',
  DownloadTaskStatus? statusFilter,
}) {
  return [
    for (final entry in entries)
      if ((statusFilter == null || entry.status == statusFilter) &&
          matchesOfflineTrackQuery(entry, query))
        entry,
  ];
}

/// Filters downloaded album/playlist [containers] by [rawQuery], matching on
/// container title/subtitle as well as any contained track's metadata/format.
List<OfflineContainerEntry> filterOfflineContainers(
  Iterable<OfflineContainerEntry> containers,
  Map<String, OfflineTrackEntry> allTracks, {
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return List<OfflineContainerEntry>.of(containers);
  final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  return [
    for (final c in containers)
      if (_containerMatchesTokens(c, allTracks, tokens)) c,
  ];
}

bool _containerMatchesTokens(
  OfflineContainerEntry container,
  Map<String, OfflineTrackEntry> allTracks,
  List<String> tokens,
) {
  final baseHaystack = '${container.title} ${container.subtitle} ${container.type}'
      .toLowerCase();
  if (tokens.every(baseHaystack.contains)) return true;
  for (final tid in container.trackIds) {
    final entry = allTracks[tid];
    if (entry != null &&
        matchesOfflineTrackQuery(entry, tokens.join(' '))) {
      return true;
    }
  }
  return false;
}

DownloadTaskStatus _parseStatus(String raw) => switch (raw) {
  'downloading' => DownloadTaskStatus.downloading,
  'completed' => DownloadTaskStatus.completed,
  'failed' => DownloadTaskStatus.failed,
  _ => DownloadTaskStatus.queued,
};

class OfflineTrackEntry {
  const OfflineTrackEntry({
    required this.track,
    required this.status,
    required this.localPath,
    required this.coverPath,
    required this.lyricsJson,
    required this.qualityPreset,
    required this.format,
    required this.bitRate,
    required this.fileBytes,
    required this.bytesReceived,
    required this.totalBytes,
    this.errorMessage,
    required this.addedAt,
    required this.lastPlayedAt,
    this.completedAt,
  });

  final Track track;
  final DownloadTaskStatus status;
  final String localPath;
  final String? coverPath;
  final String? lyricsJson;
  final String qualityPreset;
  final String format;
  final int bitRate;
  final int fileBytes;
  final int bytesReceived;
  final int totalBytes;
  final String? errorMessage;
  final DateTime addedAt;
  final DateTime lastPlayedAt;
  final DateTime? completedAt;

  bool get isCompleted =>
      status == DownloadTaskStatus.completed && localPath.isNotEmpty;

  bool get hasLyrics => lyricsJson != null && lyricsJson!.isNotEmpty;

  OfflineTrackEntry copyWith({
    Track? track,
    DownloadTaskStatus? status,
    String? localPath,
    String? coverPath,
    String? lyricsJson,
    String? qualityPreset,
    String? format,
    int? bitRate,
    int? fileBytes,
    int? bytesReceived,
    int? totalBytes,
    String? errorMessage,
    bool clearError = false,
    DateTime? addedAt,
    DateTime? lastPlayedAt,
    DateTime? completedAt,
  }) => OfflineTrackEntry(
    track: track ?? this.track,
    status: status ?? this.status,
    localPath: localPath ?? this.localPath,
    coverPath: coverPath ?? this.coverPath,
    lyricsJson: lyricsJson ?? this.lyricsJson,
    qualityPreset: qualityPreset ?? this.qualityPreset,
    format: format ?? this.format,
    bitRate: bitRate ?? this.bitRate,
    fileBytes: fileBytes ?? this.fileBytes,
    bytesReceived: bytesReceived ?? this.bytesReceived,
    totalBytes: totalBytes ?? this.totalBytes,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    addedAt: addedAt ?? this.addedAt,
    lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    completedAt: completedAt ?? this.completedAt,
  );

  double get progress {
    if (status == DownloadTaskStatus.completed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (bytesReceived / totalBytes).clamp(0.0, 1.0);
  }

  static List<StructuredLyrics> decodeLyricsJson(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(StructuredLyrics.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  List<StructuredLyrics> decodeLyrics() => decodeLyricsJson(lyricsJson);
}

class OfflineContainerEntry {
  const OfflineContainerEntry({
    required this.type,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.coverId,
    required this.trackIds,
    required this.addedAt,
  });

  final String type; // album | playlist
  final String id;
  final String title;
  final String subtitle;
  final String coverId;
  final List<String> trackIds;
  final DateTime addedAt;
}

class DownloadsState {
  const DownloadsState({
    this.serverId = '',
    this.tracks = const {},
    this.containers = const [],
    this.backfillingLyrics = false,
    this.waitingForWifi = false,
    this.isPaused = false,
    this.syncingCollections = false,
  }) : _coverPathByKey = null,
       _allList = null,
       _completedTracks = null,
       _activeTransfers = null,
       _totalCompletedBytes = null;

  const DownloadsState._(
    this._coverPathByKey,
    this._allList,
    this._completedTracks,
    this._activeTransfers,
    this._totalCompletedBytes, {
    required this.serverId,
    required this.tracks,
    required this.containers,
    required this.backfillingLyrics,
    required this.waitingForWifi,
    required this.isPaused,
    required this.syncingCollections,
  });

  factory DownloadsState.precomputed({
    String serverId = '',
    Map<String, OfflineTrackEntry> tracks = const {},
    List<OfflineContainerEntry> containers = const [],
    bool backfillingLyrics = false,
    bool waitingForWifi = false,
    bool isPaused = false,
    bool syncingCollections = false,
  }) {
    if (tracks.isEmpty && containers.isEmpty) {
      return DownloadsState._(
        const {},
        const [],
        const [],
        const [],
        0,
        serverId: serverId,
        tracks: const {},
        containers: const [],
        backfillingLyrics: backfillingLyrics,
        waitingForWifi: waitingForWifi,
        isPaused: isPaused,
        syncingCollections: syncingCollections,
      );
    }
    final computed = _computeDerived(tracks);
    return DownloadsState._(
      computed.coverPathByKey,
      computed.allList,
      computed.completedTracks,
      computed.activeTransfers,
      computed.totalCompletedBytes,
      serverId: serverId,
      tracks: Map<String, OfflineTrackEntry>.unmodifiable(tracks),
      containers: List<OfflineContainerEntry>.unmodifiable(containers),
      backfillingLyrics: backfillingLyrics,
      waitingForWifi: waitingForWifi,
      isPaused: isPaused,
      syncingCollections: syncingCollections,
    );
  }

  static final Expando<_DownloadsDerived> _derivedCache =
      Expando<_DownloadsDerived>('DownloadsStateDerived');

  static _DownloadsDerived _computeDerived(
    Map<String, OfflineTrackEntry> tracks,
  ) {
    final sorted = tracks.values.toList()
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    final all = List<OfflineTrackEntry>.unmodifiable(sorted);
    final completed = <OfflineTrackEntry>[];
    final active = <OfflineTrackEntry>[];
    final covers = <String, String>{};
    var completedBytes = 0;

    for (final e in all) {
      if (e.status == DownloadTaskStatus.completed) {
        completed.add(e);
        if (e.fileBytes > 0) completedBytes += e.fileBytes;
      } else if (e.status == DownloadTaskStatus.queued ||
          e.status == DownloadTaskStatus.downloading ||
          e.status == DownloadTaskStatus.failed) {
        active.add(e);
      }
      final cp = e.coverPath;
      if (cp != null && cp.isNotEmpty) {
        if (e.track.coverArt.isNotEmpty) {
          covers.putIfAbsent(e.track.coverArt, () => cp);
        }
        if (e.track.id.isNotEmpty) {
          covers.putIfAbsent(e.track.id, () => cp);
        }
        if (e.track.albumId.isNotEmpty) {
          covers.putIfAbsent('al-${e.track.albumId}', () => cp);
        }
      }
    }

    return _DownloadsDerived(
      coverPathByKey: Map<String, String>.unmodifiable(covers),
      allList: all,
      completedTracks: List<OfflineTrackEntry>.unmodifiable(completed),
      activeTransfers: List<OfflineTrackEntry>.unmodifiable(active),
      totalCompletedBytes: completedBytes,
    );
  }

  _DownloadsDerived get _derived {
    final cached = _derivedCache[this];
    if (cached != null) return cached;
    final computed = _computeDerived(tracks);
    _derivedCache[this] = computed;
    return computed;
  }

  final String serverId;
  final Map<String, OfflineTrackEntry> tracks;
  final List<OfflineContainerEntry> containers;
  final bool backfillingLyrics;
  final bool waitingForWifi;
  final bool isPaused;
  final bool syncingCollections;
  final Map<String, String>? _coverPathByKey;
  final List<OfflineTrackEntry>? _allList;
  final List<OfflineTrackEntry>? _completedTracks;
  final List<OfflineTrackEntry>? _activeTransfers;
  final int? _totalCompletedBytes;

  Map<String, String> get coverPathByKey {
    final pre = _coverPathByKey;
    if (pre != null) return pre;
    if (tracks.isEmpty) return const {};
    return _derived.coverPathByKey;
  }

  List<OfflineTrackEntry> get allList {
    final pre = _allList;
    if (pre != null) return pre;
    if (tracks.isEmpty) return const [];
    return _derived.allList;
  }

  List<OfflineTrackEntry> get activeTransfers {
    final pre = _activeTransfers;
    if (pre != null) return pre;
    if (tracks.isEmpty) return const [];
    return _derived.activeTransfers;
  }

  List<OfflineTrackEntry> get completedTracks {
    final pre = _completedTracks;
    if (pre != null) return pre;
    if (tracks.isEmpty) return const [];
    return _derived.completedTracks;
  }

  List<OfflineContainerEntry> get albums => [
    for (final c in containers)
      if (c.type == 'album') c,
  ];

  List<OfflineContainerEntry> get playlists => [
    for (final c in containers)
      if (c.type == 'playlist') c,
  ];

  int get totalBytes => tracks.values.fold<int>(
    0,
    (sum, e) => sum + (e.fileBytes > 0 ? e.fileBytes : 0),
  );

  int get totalCompletedBytes {
    final pre = _totalCompletedBytes;
    if (pre != null) return pre;
    if (tracks.isEmpty) return 0;
    return _derived.totalCompletedBytes;
  }

  int get missingLyricsCount => completedTracks.where((e) => !e.hasLyrics).length;

  bool isTrackDownloaded(String trackId) =>
      tracks[trackId]?.isCompleted == true;

  bool isTrackQueuedOrDone(String trackId) {
    final e = tracks[trackId];
    if (e == null) return false;
    return e.status != DownloadTaskStatus.failed;
  }

  String? localAudioPath(String trackId) {
    final entry = tracks[trackId];
    if (entry != null && entry.isCompleted) {
      if (entry.localPath.startsWith('content://') ||
          DownloadStorage.fileExistsSync(entry.localPath)) {
        return entry.localPath;
      }
    }
    return null;
  }

  Track? localTrackMetadata(String trackId) => tracks[trackId]?.track;

  /// Returns the ordered [Track]s for a downloaded album/playlist container if
  /// every track in the container is locally completed and readable on disk.
  List<Track>? completedTracksForContainer(String type, String id) {
    for (final c in containers) {
      if (c.type != type || c.id != id) continue;
      if (c.trackIds.isEmpty) return null;
      final out = <Track>[];
      for (final tid in c.trackIds) {
        final entry = tracks[tid];
        if (entry == null ||
            !entry.isCompleted ||
            localAudioPath(tid) == null) {
          return null;
        }
        out.add(entry.track);
      }
      return out;
    }
    return null;
  }

  String? localCoverPathFor(String coverIdOrTrackId) {
    if (coverIdOrTrackId.isEmpty) return null;
    return coverPathByKey[coverIdOrTrackId];
  }

  List<OfflineTrackEntry> get failedTransfers => [
    for (final e in activeTransfers)
      if (e.status == DownloadTaskStatus.failed) e,
  ];

  List<OfflineTrackEntry> get inProgressTransfers => [
    for (final e in activeTransfers)
      if (e.status == DownloadTaskStatus.queued ||
          e.status == DownloadTaskStatus.downloading)
        e,
  ];

  DownloadsState copyWithFlags({
    bool? backfillingLyrics,
    bool? waitingForWifi,
    bool? isPaused,
    bool? syncingCollections,
  }) => DownloadsState._(
    _coverPathByKey,
    _allList,
    _completedTracks,
    _activeTransfers,
    _totalCompletedBytes,
    serverId: serverId,
    tracks: tracks,
    containers: containers,
    backfillingLyrics: backfillingLyrics ?? this.backfillingLyrics,
    waitingForWifi: waitingForWifi ?? this.waitingForWifi,
    isPaused: isPaused ?? this.isPaused,
    syncingCollections: syncingCollections ?? this.syncingCollections,
  );

  /// Fast-path state update for in-flight download progress ticks when a track
  /// is already in [DownloadTaskStatus.downloading], avoiding an O(N log N)
  /// re-sort of all tracks on every 150ms tick.
  DownloadsState withTrackProgress(OfflineTrackEntry updatedEntry) {
    final trackId = updatedEntry.track.id;
    final prev = tracks[trackId];
    final nextTracks = Map<String, OfflineTrackEntry>.of(tracks)
      ..[trackId] = updatedEntry;
    if (prev != null &&
        prev.status == DownloadTaskStatus.downloading &&
        updatedEntry.status == DownloadTaskStatus.downloading &&
        _allList != null &&
        _activeTransfers != null &&
        _completedTracks != null &&
        _coverPathByKey != null &&
        _totalCompletedBytes != null) {
      final nextAll = List<OfflineTrackEntry>.of(_allList);
      final allIdx = nextAll.indexWhere((e) => e.track.id == trackId);
      if (allIdx >= 0) nextAll[allIdx] = updatedEntry;

      final nextActive = List<OfflineTrackEntry>.of(_activeTransfers);
      final activeIdx = nextActive.indexWhere((e) => e.track.id == trackId);
      if (activeIdx >= 0) nextActive[activeIdx] = updatedEntry;

      return DownloadsState._(
        _coverPathByKey,
        List<OfflineTrackEntry>.unmodifiable(nextAll),
        _completedTracks,
        List<OfflineTrackEntry>.unmodifiable(nextActive),
        _totalCompletedBytes,
        serverId: serverId,
        tracks: Map<String, OfflineTrackEntry>.unmodifiable(nextTracks),
        containers: containers,
        backfillingLyrics: backfillingLyrics,
        waitingForWifi: waitingForWifi,
        isPaused: isPaused,
        syncingCollections: syncingCollections,
      );
    }
    return DownloadsState.precomputed(
      serverId: serverId,
      tracks: nextTracks,
      containers: containers,
      backfillingLyrics: backfillingLyrics,
      waitingForWifi: waitingForWifi,
      isPaused: isPaused,
      syncingCollections: syncingCollections,
    );
  }
}

class _DownloadsDerived {
  const _DownloadsDerived({
    required this.coverPathByKey,
    required this.allList,
    required this.completedTracks,
    required this.activeTransfers,
    required this.totalCompletedBytes,
  });

  final Map<String, String> coverPathByKey;
  final List<OfflineTrackEntry> allList;
  final List<OfflineTrackEntry> completedTracks;
  final List<OfflineTrackEntry> activeTransfers;
  final int totalCompletedBytes;
}

/// Manages concurrent offline track/album/playlist downloads, cover caching,
/// lyrics backfill, resume on restart, and LRU storage-cap eviction.
class DownloadManager {
  DownloadManager({
    required this._db,
    required this._getServer,
    required this._getClient,
    required this._getQualityPreset,
    this._getServerTranscodeProfile,
    this._getMobileServerTranscodeProfile,
    int Function()? getCapMb,
    int maxStorageBytes = 0,
    this._wifiOnlyDownloads = false,
    this._autoDownloadStarred = false,
    Future<bool> Function()? isOnWifi,
    Future<String> Function()? resolveRootDir,
    Future<String> Function()? resolveStagingRootDir,
    Future<String> Function({
      required String treeUri,
      required String relativePath,
      required String tempFilePath,
    })?
    writeSafFile,
    http.Client Function()? createHttpClient,
    this._getCachedLyrics,
    this.getUseSongLyricsV2,
    this.getCurrentPlayingTrackId,
    this._logger,
    this.maxConcurrent = 2,
    this._onStateChanged,
  }) : _getCapMb = getCapMb ?? (() => 0),
       _maxStorageBytes = maxStorageBytes < 0 ? 0 : maxStorageBytes,
       _isOnWifi = isOnWifi ?? (() async => true),
       _resolveRootDir = resolveRootDir ?? DownloadStorage.resolveDownloadsRoot,
       _resolveStagingRootDir =
           resolveStagingRootDir ?? DownloadStorage.resolveDownloadsRoot,
       _writeSafFile = writeSafFile ?? DownloadFolderService.writeFileFromTemp,
       _createHttpClient = createHttpClient ?? http.Client.new;

  final AppDatabase _db;
  final ServerConfig? Function() _getServer;
  final SubsonicClient? Function() _getClient;
  final AudioQualityPreset Function() _getQualityPreset;
  final TranscodeProfileSelection? Function()? _getServerTranscodeProfile;
  final TranscodeProfileSelection? Function()? _getMobileServerTranscodeProfile;
  final int Function() _getCapMb;
  final Future<bool> Function() _isOnWifi;
  final Future<String> Function() _resolveRootDir;
  final Future<String> Function() _resolveStagingRootDir;
  final Future<String> Function({
    required String treeUri,
    required String relativePath,
    required String tempFilePath,
  })
  _writeSafFile;
  final http.Client Function() _createHttpClient;
  final List<StructuredLyrics>? Function(String serverId, String trackId)?
  _getCachedLyrics;
  final bool Function()? getUseSongLyricsV2;
  final String? Function()? getCurrentPlayingTrackId;
  final AppLogger? _logger;
  final int maxConcurrent;
  final void Function(DownloadsState state)? _onStateChanged;

  int _maxStorageBytes;
  bool _wifiOnlyDownloads;
  bool _autoDownloadStarred;

  /// Maximum offline storage cap in bytes (`0` means unlimited unless `getCapMb`
  /// supplies a positive megabyte cap).
  int get maxStorageBytes => _maxStorageBytes;

  /// Whether downloads should be deferred when not connected to Wi-Fi.
  bool get wifiOnlyDownloads => _wifiOnlyDownloads;

  /// Whether starred tracks should be automatically enqueued for download.
  bool get autoDownloadStarred => _autoDownloadStarred;

  /// Total bytes currently occupied by completed offline tracks.
  int get totalCompletedBytes => _state.totalCompletedBytes;

  int get _effectiveCapBytes {
    if (_maxStorageBytes > 0) return _maxStorageBytes;
    final capMb = _getCapMb();
    return capMb > 0 ? capMb * 1024 * 1024 : 0;
  }

  /// Updates offline download policy settings at runtime.
  ///
  /// Lowering [maxStorageBytes] immediately enforces the storage cap via LRU
  /// eviction. Disabling [wifiOnlyDownloads] while transfers are deferred
  /// resumes the download queue.
  Future<void> updatePolicy({
    int? maxStorageBytes,
    bool? wifiOnlyDownloads,
    bool? autoDownloadStarred,
  }) async {
    final prevCap = _effectiveCapBytes;
    if (maxStorageBytes != null) {
      _maxStorageBytes = maxStorageBytes < 0 ? 0 : maxStorageBytes;
    }
    if (wifiOnlyDownloads != null) {
      _wifiOnlyDownloads = wifiOnlyDownloads;
    }
    if (autoDownloadStarred != null) {
      _autoDownloadStarred = autoDownloadStarred;
    }
    final nextCap = _effectiveCapBytes;
    if (maxStorageBytes != null &&
        nextCap > 0 &&
        (prevCap == 0 || nextCap < prevCap || totalCompletedBytes > nextCap)) {
      await enforceStorageCap();
    }
    if (wifiOnlyDownloads == true) {
      await enforceWifiOnlyIfNeeded();
    } else if (wifiOnlyDownloads == false &&
        (_state.waitingForWifi || _pendingQueue.isNotEmpty || _checkingWifi)) {
      await resumeIfNetworkAllows();
    }
  }

  /// Enforces the Wi-Fi-only policy immediately: if [_wifiOnlyDownloads] is
  /// enabled and the device is not on Wi-Fi, cancels any active transfers,
  /// resets them to `queued` in SQLite and in-memory state, re-adds them to
  /// [_pendingQueue], and marks `waitingForWifi = true`.
  Future<void> enforceWifiOnlyIfNeeded() async {
    if (_disposed || !_wifiOnlyDownloads || !DownloadStorage.isSupported) return;
    var onWifi = false;
    try {
      onWifi = await _isOnWifi();
    } catch (_) {
      onWifi = false;
    }
    if (_disposed || !_wifiOnlyDownloads || onWifi) return;

    final srvId = _boundServerId;
    final activeIds = List<String>.of(_activeTokens.keys);
    final activeFutures = List<Future<void>>.of(_activeFutures.values);
    if (activeIds.isNotEmpty) {
      _cancelAllActive();
      if (activeFutures.isNotEmpty) {
        try {
          await Future.wait(
            activeFutures.map((f) => f.catchError((_) {})),
          ).timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
      if (_disposed || _boundServerId != srvId) return;
      if (srvId != null && srvId.isNotEmpty) {
        await _db.resetInterruptedDownloads(srvId);
        if (_disposed || _boundServerId != srvId) return;
      }
      final updatedTracks = Map<String, OfflineTrackEntry>.of(_state.tracks);
      for (final id in activeIds.reversed) {
        final entry = updatedTracks[id];
        if (entry != null && !entry.isCompleted) {
          updatedTracks[id] = entry.copyWith(
            status: DownloadTaskStatus.queued,
            bytesReceived: 0,
            clearError: true,
          );
          if (!_pendingQueue.contains(id)) {
            _pendingQueue.insert(0, id);
          }
        }
      }
      final stillWifiOnly = _wifiOnlyDownloads;
      _emit(
        DownloadsState.precomputed(
          serverId: _state.serverId,
          tracks: updatedTracks,
          containers: _state.containers,
          backfillingLyrics: _state.backfillingLyrics,
          waitingForWifi: stillWifiOnly,
          isPaused: _isPaused,
          syncingCollections: _state.syncingCollections,
        ),
      );
      if (!stillWifiOnly) {
        _schedulePump();
      }
      return;
    }

    for (final entry in _state.tracks.values) {
      if (entry.status == DownloadTaskStatus.queued &&
          !_pendingQueue.contains(entry.track.id)) {
        _pendingQueue.add(entry.track.id);
      }
    }
    if (_pendingQueue.isNotEmpty) {
      _setWaitingForWifi(true);
    }
  }

  DownloadsState _state = const DownloadsState();
  DownloadsState get state => _state;

  final StreamController<DownloadsState> _stateCtrl =
      StreamController<DownloadsState>.broadcast();
  Stream<DownloadsState> get stream => _stateCtrl.stream;

  final Map<String, DownloadTransferCancelToken> _activeTokens = {};
  final Map<String, Future<void>> _activeFutures = {};
  final Map<String, String> _activeTargetPaths = {};
  final List<String> _pendingQueue = [];
  Timer? _clientRetryTimer;
  String? _boundServerId;
  String? _lastPlayedTrackId;
  int _bindEpoch = 0;
  bool _disposed = false;
  bool _pumping = false;
  bool _checkingWifi = false;
  bool _isPaused = false;
  bool _enforcingCap = false;
  bool _capRecheckRequested = false;

  /// Whether global download transfers are currently paused.
  bool get isPaused => _isPaused;

  /// Pauses all active and queued downloads until [resumeAll] is called.
  Future<void> pauseAll() async {
    if (_disposed) return;
    _isPaused = true;
    _clientRetryTimer?.cancel();
    _clientRetryTimer = null;

    final srvId = _boundServerId;
    final activeIds = List<String>.of(_activeTokens.keys);
    final activeFutures = List<Future<void>>.of(_activeFutures.values);
    if (activeIds.isNotEmpty) {
      _cancelAllActive();
      if (activeFutures.isNotEmpty) {
        try {
          await Future.wait(
            activeFutures.map((f) => f.catchError((_) {})),
          ).timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
      if (_disposed) return;
      if (srvId != null && srvId.isNotEmpty && _boundServerId == srvId) {
        await _db.resetInterruptedDownloads(srvId);
        if (_disposed || _boundServerId != srvId) return;
      }
      final updatedTracks = Map<String, OfflineTrackEntry>.of(_state.tracks);
      for (final id in activeIds.reversed) {
        final entry = updatedTracks[id];
        if (entry != null && !entry.isCompleted) {
          updatedTracks[id] = entry.copyWith(
            status: DownloadTaskStatus.queued,
            bytesReceived: 0,
            clearError: true,
          );
          if (!_pendingQueue.contains(id)) {
            _pendingQueue.insert(0, id);
          }
        }
      }
      _logger?.info('[downloads] Paused all downloads (${activeIds.length} active)');
      _emit(
        DownloadsState.precomputed(
          serverId: _state.serverId,
          tracks: updatedTracks,
          containers: _state.containers,
          backfillingLyrics: _state.backfillingLyrics,
          waitingForWifi: _state.waitingForWifi,
          isPaused: _isPaused,
          syncingCollections: _state.syncingCollections,
        ),
      );
      if (!_isPaused && _pendingQueue.isNotEmpty) {
        _schedulePump();
      }
      return;
    }

    _logger?.info('[downloads] Paused all downloads');
    _emit(_state.copyWithFlags(isPaused: true));
  }

  /// Resumes queued downloads paused by [pauseAll].
  Future<void> resumeAll() async {
    if (_disposed) return;
    if (!_isPaused && !_state.isPaused) return;
    _isPaused = false;
    for (final entry in _state.tracks.values) {
      if (entry.status == DownloadTaskStatus.queued &&
          !_activeTokens.containsKey(entry.track.id) &&
          !_pendingQueue.contains(entry.track.id)) {
        _pendingQueue.add(entry.track.id);
      }
    }
    _logger?.info(
      '[downloads] Resumed all downloads (${_pendingQueue.length} queued)',
    );
    _emit(_state.copyWithFlags(isPaused: false));
    if (_pendingQueue.isNotEmpty) {
      _schedulePump();
    }
  }

  Future<void> _refreshFromDb(String serverId) async {
    if (_disposed || _boundServerId != serverId || serverId.isEmpty) return;
    final trackRows = await _db.loadDownloadedTracks(serverId);
    final containerRows = await _db.loadDownloadContainers(serverId);
    _applyDbSnapshot(
      serverId: serverId,
      trackRows: trackRows,
      containerRows: containerRows,
    );
  }

  Future<void> bindServer(ServerConfig? server) async {
    final nextId = server?.id ?? '';
    if (_boundServerId == nextId) return;
    final epoch = ++_bindEpoch;
    _cancelAllActive();
    _pendingQueue.clear();
    _clientRetryTimer?.cancel();
    _clientRetryTimer = null;
    _lastPlayedTrackId = null;
    _setWaitingForWifi(false);
    _boundServerId = nextId;

    if (nextId.isEmpty) {
      _emit(const DownloadsState());
      return;
    }

    if (DownloadStorage.isSupported) {
      // Reset any interrupted `downloading` entries back to `queued` in a single UPDATE.
      await _db.resetInterruptedDownloads(nextId);
      if (_disposed || _bindEpoch != epoch || _boundServerId != nextId) return;
    }

    final trackRows = await _db.loadDownloadedTracks(nextId);
    if (_disposed || _bindEpoch != epoch || _boundServerId != nextId) return;
    final containerRows = await _db.loadDownloadContainers(nextId);
    if (_disposed || _bindEpoch != epoch || _boundServerId != nextId) return;
    _applyDbSnapshot(
      serverId: nextId,
      trackRows: trackRows,
      containerRows: containerRows,
    );
  }

  void _applyDbSnapshot({
    required String serverId,
    required List<DownloadedTrack> trackRows,
    List<DownloadContainer>? containerRows,
  }) {
    if (_disposed || serverId != _boundServerId) return;
    final map = <String, OfflineTrackEntry>{};
    for (final row in trackRows) {
      Track? track;
      try {
        track = Track.fromJson(
          jsonDecode(row.trackJson) as Map<String, dynamic>,
        );
      } catch (_) {
        track = Track(
          id: row.trackId,
          title: row.title,
          artist: row.artist,
          album: row.album,
          coverArt: row.coverId,
          bitRate: row.bitRate,
          suffix: row.format,
        );
      }
      map[row.trackId] = OfflineTrackEntry(
        track: track,
        status: _parseStatus(row.status),
        localPath: row.localPath,
        coverPath: row.coverPath,
        lyricsJson: row.lyricsJson,
        qualityPreset: row.qualityPreset,
        format: row.format,
        bitRate: row.bitRate,
        fileBytes: row.fileBytes,
        bytesReceived: row.bytesReceived,
        totalBytes: row.totalBytes,
        errorMessage: row.errorMessage,
        addedAt: row.addedAt,
        lastPlayedAt: row.lastPlayedAt,
        completedAt: row.completedAt,
      );
    }
    _emit(
      DownloadsState.precomputed(
        serverId: serverId,
        tracks: map,
        containers: containerRows != null
            ? _decodeContainers(containerRows)
            : _state.containers,
        backfillingLyrics: _state.backfillingLyrics,
        waitingForWifi: _state.waitingForWifi,
        isPaused: _isPaused,
        syncingCollections: _state.syncingCollections,
      ),
    );
    var addedQueued = false;
    for (final e in map.values) {
      if (e.status == DownloadTaskStatus.queued &&
          !_activeTokens.containsKey(e.track.id) &&
          !_pendingQueue.contains(e.track.id)) {
        _pendingQueue.add(e.track.id);
        addedQueued = true;
      }
    }
    if (addedQueued || _pendingQueue.isNotEmpty) {
      _schedulePump();
    }
  }

  List<OfflineContainerEntry> _decodeContainers(
    List<DownloadContainer> rows,
  ) {
    return [
      for (final r in rows)
        OfflineContainerEntry(
          type: r.containerType,
          id: r.containerId,
          title: r.title,
          subtitle: r.subtitle,
          coverId: r.coverId,
          trackIds: _decodeTrackIdList(r.trackIdsJson),
          addedAt: r.addedAt,
        ),
    ];
  }

  static List<String> _decodeTrackIdList(String raw) {
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return [for (final x in decoded) x.toString()];
    } catch (_) {
      return const [];
    }
  }

  Future<void> enqueueTracks(List<Track> tracks) async {
    await _enqueueTracksInternal(tracks);
  }

  /// Enqueues any starred tracks not already completed, queued, or downloading
  /// when [autoDownloadStarred] is enabled. Returns the count of newly enqueued tracks.
  Future<int> syncStarredDownloads(List<Track> starredTracks) async {
    if (!_autoDownloadStarred || starredTracks.isEmpty) return 0;
    final seen = <String>{};
    final missing = <Track>[];
    for (final track in starredTracks) {
      if (track.id.isEmpty || !seen.add(track.id)) continue;
      final existing = _state.tracks[track.id];
      if (existing != null &&
          (existing.isCompleted ||
              existing.status == DownloadTaskStatus.downloading ||
              existing.status == DownloadTaskStatus.queued)) {
        continue;
      }
      missing.add(track);
    }
    if (missing.isEmpty) return 0;
    return _enqueueTracksInternal(missing);
  }

  Future<int> _enqueueTracksInternal(List<Track> tracks) async {
    final srv = _getServer();
    if (srv == null || tracks.isEmpty) return 0;
    if (!DownloadStorage.isSupported) return 0;
    if (_boundServerId != null && _boundServerId != srv.id) return 0;
    final epoch = _bindEpoch;

    final root = await _resolveRootDir();
    if (_disposed || _bindEpoch != epoch) return 0;
    final preset = _getQualityPreset();
    final serverProfile = _getServerTranscodeProfile?.call();
    final mobileServerProfile = _getMobileServerTranscodeProfile?.call();
    var onWifi = true;
    if (mobileServerProfile != null) {
      try {
        onWifi = await _isOnWifi();
      } catch (_) {
        onWifi = false;
      }
    }
    if (_disposed || _bindEpoch != epoch) return 0;
    final effectiveProfile = !onWifi ? mobileServerProfile : serverProfile;
    final batchRows = <DownloadedTracksCompanion>[];
    final enqueuedIds = <String>[];
    final seenInBatch = <String>{};
    for (final track in tracks) {
      if (_disposed || _bindEpoch != epoch) return 0;
      if (track.id.isEmpty || !seenInBatch.add(track.id)) continue;
      final existing = _state.tracks[track.id];
      if (existing != null &&
          (existing.isCompleted ||
              existing.status == DownloadTaskStatus.downloading ||
              existing.status == DownloadTaskStatus.queued)) {
        continue;
      }
      final quality = resolveEffectiveQuality(
        preset,
        track,
        serverProfile: effectiveProfile,
      );
      final ext = _resolveExtension(track, quality);
      final localPath = DownloadFolderService.isContentUri(root)
          ? ''
          : p.join(
              root,
              _sanitizeSegment(srv.id),
              'tracks',
              '${_sanitizeSegment(track.id)}.$ext',
            );
      if (existing != null &&
          existing.localPath.isNotEmpty &&
          existing.localPath != localPath) {
        await DownloadStorage.deleteFileQuietly(existing.localPath);
      }
      final coverId = track.coverArt.isNotEmpty
          ? track.coverArt
          : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
      batchRows.add(
        DownloadedTracksCompanion.insert(
          serverId: srv.id,
          trackId: track.id,
          title: track.title,
          artist: Value(track.formattedArtist),
          album: Value(track.album),
          coverId: Value(coverId),
          trackJson: jsonEncode(track.toJson()),
          localPath: Value(localPath),
          qualityPreset: Value(effectiveProfile?.encode() ?? preset.id),
          format: Value(quality.effectiveFormat),
          bitRate: Value(quality.effectiveBitrate),
          status: const Value('queued'),
        ),
      );
      enqueuedIds.add(track.id);
    }
    if (batchRows.isNotEmpty) {
      await _db.upsertDownloadedTracks(batchRows);
      if (_disposed || _bindEpoch != epoch) return 0;
      for (final trackId in enqueuedIds) {
        if (!_pendingQueue.contains(trackId)) {
          _pendingQueue.add(trackId);
        }
      }
      _logger?.info(
        '[downloads] Enqueued ${enqueuedIds.length} track(s) (preset=${effectiveProfile?.id ?? preset.id})',
      );
    }
    await _refreshFromDb(srv.id);
    if (_disposed || _bindEpoch != epoch) return enqueuedIds.length;
    _schedulePump();
    return enqueuedIds.length;
  }

  Future<void> enqueueAlbum(Album album, List<Track> tracks) async {
    final srv = _getServer();
    if (srv == null || tracks.isEmpty || !DownloadStorage.isSupported) return;
    _logger?.info(
      '[downloads] Enqueued album "${album.name}" (${tracks.length} tracks)',
    );
    await _db.upsertDownloadContainer(
      DownloadContainersCompanion.insert(
        serverId: srv.id,
        containerType: 'album',
        containerId: album.id,
        title: album.name,
        subtitle: Value(album.formattedArtist),
        coverId: Value(album.coverArt),
        trackIdsJson: Value(jsonEncode([for (final t in tracks) t.id])),
      ),
    );
    await enqueueTracks(tracks);
  }

  Future<void> enqueuePlaylist(Playlist playlist, List<Track> tracks) async {
    final srv = _getServer();
    if (srv == null || tracks.isEmpty || !DownloadStorage.isSupported) return;
    _logger?.info(
      '[downloads] Enqueued playlist "${playlist.name}" (${tracks.length} tracks)',
    );
    await _db.upsertDownloadContainer(
      DownloadContainersCompanion.insert(
        serverId: srv.id,
        containerType: 'playlist',
        containerId: playlist.id,
        title: playlist.name,
        subtitle: Value('${tracks.length} tracks'),
        coverId: Value(playlist.displayCoverArt),
        trackIdsJson: Value(jsonEncode([for (final t in tracks) t.id])),
      ),
    );
    await enqueueTracks(tracks);
  }

  /// Re-fetches tracks for a downloaded album or playlist [container] from the
  /// server, updates the container's track list, and enqueues any missing tracks.
  /// Returns the number of newly enqueued tracks.
  Future<int> syncDownloadedCollection(OfflineContainerEntry container) async {
    final srv = _getServer();
    final client = _getClient();
    if (_disposed || srv == null || client == null || !DownloadStorage.isSupported) {
      return 0;
    }
    try {
      if (container.type == 'playlist') {
        final playlist = await client.getPlaylist(container.id);
        if (_disposed || _boundServerId != srv.id) return 0;
        final tracks = playlist.entries;
        await _db.upsertDownloadContainer(
          DownloadContainersCompanion.insert(
            serverId: srv.id,
            containerType: 'playlist',
            containerId: playlist.id,
            title: playlist.name.isNotEmpty ? playlist.name : container.title,
            subtitle: Value('${tracks.length} tracks'),
            coverId: Value(
              playlist.displayCoverArt.isNotEmpty
                  ? playlist.displayCoverArt
                  : container.coverId,
            ),
            trackIdsJson: Value(jsonEncode([for (final t in tracks) t.id])),
          ),
        );
        return await _enqueueTracksInternal(tracks);
      }
      if (container.type == 'album') {
        final album = await client.getAlbum(container.id);
        if (_disposed || _boundServerId != srv.id) return 0;
        final tracks = album.songs;
        await _db.upsertDownloadContainer(
          DownloadContainersCompanion.insert(
            serverId: srv.id,
            containerType: 'album',
            containerId: album.id,
            title: album.name.isNotEmpty ? album.name : container.title,
            subtitle: Value(
              album.formattedArtist.isNotEmpty
                  ? album.formattedArtist
                  : container.subtitle,
            ),
            coverId: Value(
              album.coverArt.isNotEmpty ? album.coverArt : container.coverId,
            ),
            trackIdsJson: Value(jsonEncode([for (final t in tracks) t.id])),
          ),
        );
        return await _enqueueTracksInternal(tracks);
      }
    } catch (e) {
      _logger?.warn(
        '[downloads] Sync failed for ${container.type} "${container.title}": $e',
      );
    }
    return 0;
  }

  /// Syncs all downloaded albums and playlists with the server, enqueueing any
  /// newly added tracks. Returns total newly enqueued tracks.
  Future<int> syncAllDownloadedCollections() async {
    if (_disposed ||
        _state.syncingCollections ||
        _state.containers.isEmpty ||
        !DownloadStorage.isSupported) {
      return 0;
    }
    final srv = _getServer();
    final client = _getClient();
    if (srv == null || client == null) return 0;
    _emit(_state.copyWithFlags(syncingCollections: true));
    var addedTotal = 0;
    try {
      final snapshot = List<OfflineContainerEntry>.of(_state.containers);
      for (final container in snapshot) {
        if (_disposed || _boundServerId != srv.id) break;
        addedTotal += await syncDownloadedCollection(container);
      }
      _logger?.info(
        '[downloads] Synced ${snapshot.length} collection(s), enqueued $addedTotal new track(s)',
      );
    } finally {
      if (!_disposed) {
        _emit(_state.copyWithFlags(syncingCollections: false));
      }
    }
    return addedTotal;
  }

  /// Deletes the cached local file for [trackId] and re-enqueues it using the
  /// active download format/quality preset.
  Future<bool> redownloadTrackAtCurrentQuality(String trackId) async {
    final srv = _getServer();
    final entry = _state.tracks[trackId];
    if (_disposed || srv == null || entry == null || !DownloadStorage.isSupported) {
      return false;
    }
    final track = entry.track;
    await removeTrackDownload(trackId);
    if (_disposed || _boundServerId != srv.id) return false;
    final enqueued = await _enqueueTracksInternal([track]);
    return enqueued > 0;
  }

  /// Deletes cached local audio files for all tracks in container ([type], [id])
  /// and re-enqueues them at the active download format/quality preset.
  Future<int> redownloadContainerAtCurrentQuality(
    String type,
    String id,
  ) async {
    final srv = _getServer();
    if (_disposed || srv == null || !DownloadStorage.isSupported) return 0;
    final container = _state.containers
        .where((c) => c.type == type && c.id == id)
        .firstOrNull;
    if (container == null) return 0;
    final tracksToRedownload = <Track>[];
    for (final tid in container.trackIds) {
      final entry = _state.tracks[tid];
      if (entry != null) {
        tracksToRedownload.add(entry.track);
      }
    }
    if (tracksToRedownload.isEmpty) return 0;
    for (final track in tracksToRedownload) {
      final existing = _state.tracks[track.id];
      _pendingQueue.remove(track.id);
      final activeToken = _activeTokens.remove(track.id);
      final activeFuture = _activeFutures.remove(track.id);
      final activeTargetPath = _activeTargetPaths.remove(track.id);
      if (activeToken != null) {
        activeToken.cancel();
        if (activeFuture != null) {
          try {
            await activeFuture.timeout(const Duration(seconds: 5));
          } catch (_) {}
        }
      }
      final latestRow = await _db.getDownloadedTrack(srv.id, track.id);
      await _db.deleteDownloadedTrack(srv.id, track.id);
      final localPaths = <String>{
        if (activeTargetPath != null && activeTargetPath.isNotEmpty)
          activeTargetPath,
        if (existing != null && existing.localPath.isNotEmpty)
          existing.localPath,
        if (latestRow != null && latestRow.localPath.isNotEmpty)
          latestRow.localPath,
      };
      for (final localPath in localPaths) {
        await DownloadStorage.deleteFileQuietly(localPath);
      }
      final coverPaths = <String>{
        if (existing?.coverPath != null && existing!.coverPath!.isNotEmpty)
          existing.coverPath!,
        if (latestRow?.coverPath != null && latestRow!.coverPath!.isNotEmpty)
          latestRow.coverPath!,
      };
      for (final coverPath in coverPaths) {
        await _pruneOrphanedCover(srv.id, coverPath);
      }
    }
    await _refreshFromDb(srv.id);
    if (_disposed || _boundServerId != srv.id) return 0;
    return _enqueueTracksInternal(tracksToRedownload);
  }

  Future<void> retryDownload(String trackId) async {
    final srv = _getServer();
    final entry = _state.tracks[trackId];
    if (srv == null || entry == null || !DownloadStorage.isSupported) return;
    await _db.updateDownloadProgress(
      srv.id,
      trackId,
      status: 'queued',
      errorMessage: null,
    );
    if (!_pendingQueue.contains(trackId)) {
      _pendingQueue.add(trackId);
    }
    _logger?.info(
      '[downloads] Re-queued failed download "${entry.track.title}" ($trackId)',
    );
    await _refreshFromDb(srv.id);
    _schedulePump();
  }

  Future<void> removeTrackDownload(String trackId) async {
    final srv = _getServer();
    if (srv == null) return;
    final entry = _state.tracks[trackId];
    final wasQueued = _pendingQueue.remove(trackId);
    final activeToken = _activeTokens.remove(trackId);
    final activeFuture = _activeFutures.remove(trackId);
    final activeTargetPath = _activeTargetPaths.remove(trackId);
    if (activeToken != null) {
      activeToken.cancel();
      _logger?.info(
        '[downloads] Cancelled active download "${entry?.track.title ?? trackId}" ($trackId)',
      );
      if (activeFuture != null) {
        try {
          await activeFuture.timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
    } else if (wasQueued) {
      _logger?.info(
        '[downloads] Cancelled queued download "${entry?.track.title ?? trackId}" ($trackId)',
      );
    }
    final latestRow = await _db.getDownloadedTrack(srv.id, trackId);
    await _db.deleteDownloadedTrack(srv.id, trackId);
    final localPaths = <String>{
      if (activeTargetPath != null && activeTargetPath.isNotEmpty)
        activeTargetPath,
      if (entry != null && entry.localPath.isNotEmpty) entry.localPath,
      if (latestRow != null && latestRow.localPath.isNotEmpty)
        latestRow.localPath,
    };
    for (final localPath in localPaths) {
      await DownloadStorage.deleteFileQuietly(localPath);
    }
    final coverPaths = <String>{
      if (entry?.coverPath != null && entry!.coverPath!.isNotEmpty)
        entry.coverPath!,
      if (latestRow?.coverPath != null && latestRow!.coverPath!.isNotEmpty)
        latestRow.coverPath!,
    };
    for (final coverPath in coverPaths) {
      await _pruneOrphanedCover(srv.id, coverPath);
    }
    await _refreshFromDb(srv.id);
  }

  Future<void> removeContainerDownload(String type, String id) async {
    final srv = _getServer();
    if (srv == null) return;
    final container = _state.containers
        .where((c) => c.type == type && c.id == id)
        .firstOrNull;
    await _db.deleteDownloadContainer(srv.id, type, id);
    if (container == null) {
      await _refreshFromDb(srv.id);
      return;
    }

    final referencedElsewhere = <String>{};
    for (final c in _state.containers) {
      if (c.type == type && c.id == id) continue;
      referencedElsewhere.addAll(c.trackIds);
    }
    final trackIdsToDelete = <String>[];
    final localPathsToDelete = <String>{};
    final coverPathsToCheck = <String>{};
    final cancelledFutures = <Future<void>>[];
    for (final tid in container.trackIds) {
      if (referencedElsewhere.contains(tid)) continue;
      trackIdsToDelete.add(tid);
      final entry = _state.tracks[tid];
      final wasQueued = _pendingQueue.remove(tid);
      final activeToken = _activeTokens.remove(tid);
      final activeFuture = _activeFutures.remove(tid);
      final activeTargetPath = _activeTargetPaths.remove(tid);
      if (activeTargetPath != null && activeTargetPath.isNotEmpty) {
        localPathsToDelete.add(activeTargetPath);
      }
      if (activeToken != null) {
        activeToken.cancel();
        if (activeFuture != null) {
          cancelledFutures.add(activeFuture);
        }
        _logger?.info(
          '[downloads] Cancelled active download "${entry?.track.title ?? tid}" ($tid)',
        );
      } else if (wasQueued) {
        _logger?.info(
          '[downloads] Cancelled queued download "${entry?.track.title ?? tid}" ($tid)',
        );
      }
      if (entry != null) {
        if (entry.localPath.isNotEmpty) {
          localPathsToDelete.add(entry.localPath);
        }
        final cp = entry.coverPath;
        if (cp != null && cp.isNotEmpty) {
          coverPathsToCheck.add(cp);
        }
      }
    }
    if (cancelledFutures.isNotEmpty) {
      try {
        await Future.wait(
          cancelledFutures.map((f) => f.catchError((_) {})),
        ).timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    if (trackIdsToDelete.isNotEmpty) {
      for (final tid in trackIdsToDelete) {
        final latestRow = await _db.getDownloadedTrack(srv.id, tid);
        if (latestRow != null) {
          if (latestRow.localPath.isNotEmpty) {
            localPathsToDelete.add(latestRow.localPath);
          }
          final cp = latestRow.coverPath;
          if (cp != null && cp.isNotEmpty) {
            coverPathsToCheck.add(cp);
          }
        }
      }
      await _db.deleteDownloadedTracks(srv.id, trackIdsToDelete);
      for (final localPath in localPathsToDelete) {
        await DownloadStorage.deleteFileQuietly(localPath);
      }
      for (final coverPath in coverPathsToCheck) {
        await _pruneOrphanedCover(srv.id, coverPath);
      }
    }
    await _refreshFromDb(srv.id);
  }

  Future<void> clearAllDownloads() async {
    final srv = _getServer();
    if (srv == null) return;
    await removeAllDownloadsForServer(srv.id);
  }

  /// Cancels any active transfers (if [serverId] is currently bound), deletes
  /// downloaded audio/cover files for [serverId] on disk, and clears all
  /// download rows for [serverId] from SQLite.
  Future<void> removeAllDownloadsForServer(String serverId) async {
    if (serverId.isEmpty) return;
    final isBound = _boundServerId == serverId;
    var activeTargetPaths = const <String>[];
    if (isBound) {
      final activeFutures = List<Future<void>>.of(_activeFutures.values);
      activeTargetPaths = List<String>.of(_activeTargetPaths.values);
      _cancelAllActive();
      _pendingQueue.clear();
      _setWaitingForWifi(false);
      if (activeFutures.isNotEmpty) {
        try {
          await Future.wait(
            activeFutures.map((f) => f.catchError((_) {})),
          ).timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
    }
    final rows = await _db.loadDownloadedTracks(serverId);
    await _db.clearAllDownloadsForServer(serverId);
    for (final path in activeTargetPaths) {
      await DownloadStorage.deleteFileQuietly(path);
    }
    for (final row in rows) {
      await DownloadStorage.deleteFileQuietly(row.localPath);
      await DownloadStorage.deleteFileQuietly(row.coverPath);
    }
    if (isBound && !_disposed && _boundServerId == serverId) {
      await _refreshFromDb(serverId);
    }
  }

  /// Updates cached offline lyrics for [trackId] in both SQLite and in-memory
  /// [DownloadsState] so offline playback/lyrics views immediately reflect
  /// edits or fresher server fetches.
  Future<void> updateCachedLyrics(
    String trackId,
    List<StructuredLyrics> lyrics,
  ) async {
    final srv = _getServer();
    if (_disposed || srv == null || trackId.isEmpty) return;
    if (!_state.tracks.containsKey(trackId)) return;
    final encoded = lyrics.isEmpty
        ? ''
        : jsonEncode([for (final l in lyrics) l.toJson()]);
    await _db.updateDownloadLyricsJson(srv.id, trackId, encoded);
    if (_disposed || _boundServerId != srv.id) return;
    final existing = _state.tracks[trackId];
    if (existing == null) return;
    final updatedTracks = Map<String, OfflineTrackEntry>.of(_state.tracks)
      ..[trackId] = existing.copyWith(lyricsJson: encoded);
    _emit(
      DownloadsState.precomputed(
        serverId: _state.serverId,
        tracks: updatedTracks,
        containers: _state.containers,
        backfillingLyrics: _state.backfillingLyrics,
        waitingForWifi: _state.waitingForWifi,
        isPaused: _isPaused,
        syncingCollections: _state.syncingCollections,
      ),
    );
  }

  /// Clears cached offline lyrics for [trackId] in both SQLite and in-memory
  /// [DownloadsState].
  Future<void> clearCachedLyrics(String trackId) async {
    await updateCachedLyrics(trackId, const []);
  }

  Future<void> touchPlayed(String trackId) async {
    _lastPlayedTrackId = trackId;
    final srv = _getServer();
    if (srv == null) return;
    if (_state.tracks.containsKey(trackId)) {
      await _db.touchDownloadPlayed(srv.id, trackId);
    }
  }

  /// Fetches and persists lyrics for any completed offline tracks missing cached lyrics
  /// (or missing word-sync cues when enhanced lyrics are enabled).
  Future<int> backfillMissingLyrics() async {
    final srv = _getServer();
    final client = _getClient();
    if (srv == null || client == null) return 0;
    final useEnhanced =
        (getUseSongLyricsV2?.call() ?? true) &&
        srv.supportsExtension('songLyrics', minVersion: 2);
    final missing = _state.completedTracks.where((e) {
      if (!e.hasLyrics) return true;
      if (useEnhanced) {
        return !e.decodeLyrics().any((l) => l.hasCues);
      }
      return false;
    }).toList();
    if (missing.isEmpty) return 0;

    _emit(_state.copyWithFlags(backfillingLyrics: true));
    var filled = 0;
    try {
      for (final entry in missing) {
        if (_disposed || _boundServerId != srv.id) break;
        try {
          final lyrics = await client.getLyricsBySongId(
            entry.track.id,
            enhanced: useEnhanced,
          );
          if (lyrics.isNotEmpty) {
            final shouldWrite =
                !entry.hasLyrics || lyrics.any((l) => l.hasCues);
            if (shouldWrite) {
              final encoded = jsonEncode([for (final l in lyrics) l.toJson()]);
              await _db.updateDownloadLyricsJson(
                srv.id,
                entry.track.id,
                encoded,
              );
              filled++;
            }
          }
        } catch (_) {}
      }
    } finally {
      if (!_disposed && _boundServerId == srv.id) {
        _emit(_state.copyWithFlags(backfillingLyrics: false));
        await _refreshFromDb(srv.id);
      }
    }
    return filled;
  }

  /// Evicts least-recently-played completed downloads to honor the configured cap.
  Future<int> enforceStorageCap({
    String? protectTrackId,
    Set<String> protectedTrackIds = const {},
  }) async {
    if (_enforcingCap) {
      _capRecheckRequested = true;
      return 0;
    }
    _enforcingCap = true;
    var totalEvicted = 0;
    try {
      do {
        _capRecheckRequested = false;
        final srv = _getServer();
        if (srv == null || _disposed) break;
        final capBytes = _effectiveCapBytes;
        if (capBytes <= 0) break;
        final currentPlayingId =
            getCurrentPlayingTrackId?.call() ?? _lastPlayedTrackId;
        final protected = <String>{
          ...protectedTrackIds,
          ?protectTrackId,
          if (currentPlayingId != null && currentPlayingId.isNotEmpty)
            currentPlayingId,
        };
        final oldest = await _db.loadCompletedDownloadsOldestFirst(srv.id);
        if (_disposed || _boundServerId != srv.id) break;
        var used = oldest.fold<int>(0, (s, r) => s + r.fileBytes);
        final toEvict = <DownloadedTrack>[];
        var evictedBytes = 0;
        for (final row in oldest) {
          if (used <= capBytes) break;
          if (protected.contains(row.trackId)) continue;
          toEvict.add(row);
          used -= row.fileBytes;
          evictedBytes += row.fileBytes;
        }
        if (toEvict.isNotEmpty) {
          final evictedIds = {for (final r in toEvict) r.trackId};
          await _db.deleteDownloadedTracks(srv.id, evictedIds);
          final coverPathsToCheck = <String>{};
          for (final row in toEvict) {
            await DownloadStorage.deleteFileQuietly(row.localPath);
            final cp = row.coverPath;
            if (cp != null && cp.isNotEmpty) {
              coverPathsToCheck.add(cp);
            }
          }
          for (final cp in coverPathsToCheck) {
            await _pruneOrphanedCover(srv.id, cp);
          }
          await _pruneEmptyContainers(srv.id);
          _logger?.info(
            '[downloads] LRU evicted ${toEvict.length} track(s) ($evictedBytes bytes freed, cap=$capBytes bytes)',
          );
          totalEvicted += toEvict.length;
          await _refreshFromDb(srv.id);
        }
      } while (_capRecheckRequested && !_disposed);
    } finally {
      _enforcingCap = false;
    }
    return totalEvicted;
  }

  Future<void> _pruneEmptyContainers(String serverId) async {
    final remainingRows = await _db.loadDownloadedTracks(serverId);
    final remainingIds = {for (final r in remainingRows) r.trackId};
    final containers = await _db.loadDownloadContainers(serverId);
    for (final c in containers) {
      final trackIds = _decodeTrackIdList(c.trackIdsJson);
      final hasAny = trackIds.any(remainingIds.contains);
      if (!hasAny) {
        await _db.deleteDownloadContainer(serverId, c.containerType, c.containerId);
      }
    }
  }

  /// Re-evaluates network eligibility (e.g. when Wi-Fi reconnects) and resumes
  /// any deferred downloads if allowed.
  ///
  /// Returns `true` if network conditions allow downloads to proceed.
  Future<bool> resumeIfNetworkAllows() async {
    if (_disposed || !DownloadStorage.isSupported) return false;
    if (_wifiOnlyDownloads) {
      var onWifi = false;
      try {
        onWifi = await _isOnWifi();
      } catch (_) {
        onWifi = false;
      }
      if (_disposed) return false;
      if (_wifiOnlyDownloads && !onWifi) {
        if (_pendingQueue.isNotEmpty) {
          _setWaitingForWifi(true);
        }
        return false;
      }
    }
    _setWaitingForWifi(false);
    for (final entry in _state.tracks.values) {
      if (entry.status == DownloadTaskStatus.queued &&
          !_activeTokens.containsKey(entry.track.id) &&
          !_pendingQueue.contains(entry.track.id)) {
        _pendingQueue.add(entry.track.id);
      }
    }
    if (_pendingQueue.isNotEmpty) {
      _startNextQueuedTransfers();
    }
    return true;
  }

  void _setWaitingForWifi(bool waiting) {
    if (_disposed || _state.waitingForWifi == waiting) return;
    _emit(_state.copyWithFlags(waitingForWifi: waiting));
  }

  void _updateTrackProgressInMemory(
    String serverId,
    String trackId, {
    required int bytesReceived,
    required int totalBytes,
  }) {
    if (_disposed || _boundServerId != serverId) return;
    final current = _state.tracks[trackId];
    if (current == null) return;
    final updatedEntry = current.copyWith(
      status: DownloadTaskStatus.downloading,
      bytesReceived: bytesReceived,
      totalBytes: totalBytes,
    );
    _emit(_state.withTrackProgress(updatedEntry));
  }

  void _schedulePump() {
    if (_pumping || _disposed) return;
    _pumping = true;
    scheduleMicrotask(() {
      _pumping = false;
      _pump();
    });
  }

  void _pump() {
    if (_disposed || _isPaused || !DownloadStorage.isSupported) return;
    if (_pendingQueue.isEmpty) {
      _setWaitingForWifi(false);
      return;
    }
    if (_activeTokens.length >= maxConcurrent) return;
    if (_wifiOnlyDownloads) {
      if (!_checkingWifi) {
        unawaited(_pumpWithWifiCheck());
      }
      return;
    }
    _setWaitingForWifi(false);
    _startNextQueuedTransfers();
  }

  Future<void> _pumpWithWifiCheck() async {
    _checkingWifi = true;
    try {
      var onWifi = false;
      try {
        onWifi = await _isOnWifi();
      } catch (_) {
        onWifi = false;
      }
      if (_disposed) return;
      if (_pendingQueue.isEmpty) {
        _setWaitingForWifi(false);
        return;
      }
      if (!_wifiOnlyDownloads) {
        _setWaitingForWifi(false);
        _startNextQueuedTransfers();
        return;
      }
      if (!onWifi) {
        if (!_state.waitingForWifi) {
          _logger?.info(
            '[downloads] Deferred ${_pendingQueue.length} queued download(s): waiting for Wi-Fi',
          );
        }
        _setWaitingForWifi(true);
        return;
      }
      _setWaitingForWifi(false);
      _startNextQueuedTransfers();
    } finally {
      _checkingWifi = false;
    }
  }

  void _startNextQueuedTransfers() {
    if (_disposed || _isPaused || !DownloadStorage.isSupported) return;
    if (_pendingQueue.isEmpty) return;
    if (_getServer() == null || _getClient() == null) {
      _scheduleClientRetry();
      return;
    }
    while (_activeTokens.length < maxConcurrent && _pendingQueue.isNotEmpty) {
      final trackId = _pendingQueue.removeAt(0);
      if (_activeTokens.containsKey(trackId)) continue;
      final entry = _state.tracks[trackId];
      if (entry == null || entry.isCompleted) continue;
      final token = DownloadTransferCancelToken();
      _activeTokens[trackId] = token;
      late final Future<void> runFuture;
      runFuture = _runDownload(entry, token).whenComplete(() {
        if (identical(_activeTokens[trackId], token)) {
          _activeTokens.remove(trackId);
        }
        if (identical(_activeFutures[trackId], runFuture)) {
          _activeFutures.remove(trackId);
        }
        if (_clientRetryTimer == null) {
          _schedulePump();
        }
      });
      _activeFutures[trackId] = runFuture;
      unawaited(runFuture);
    }
  }

  Future<void> _runDownload(
    OfflineTrackEntry entry,
    DownloadTransferCancelToken token,
  ) async {
    final srv = _getServer();
    final client = _getClient();
    if (srv == null || client == null) {
      if (!token.cancelled && !_disposed && _boundServerId != null) {
        if (!_pendingQueue.contains(entry.track.id)) {
          _pendingQueue.add(entry.track.id);
        }
        _scheduleClientRetry();
      }
      return;
    }
    final serverId = srv.id;
    final epoch = _bindEpoch;
    bool isStale() =>
        token.cancelled ||
        _disposed ||
        _bindEpoch != epoch ||
        _boundServerId != serverId;

    final track = entry.track;
    final root = await _resolveRootDir();
    if (isStale()) return;
    final decodedProfile = TranscodeProfileSelection.tryDecode(
      entry.qualityPreset,
    );
    final preset = decodedProfile != null
        ? AudioQualityPreset.max
        : AudioQualityPreset.fromId(entry.qualityPreset);
    final quality = resolveEffectiveQuality(
      preset,
      track,
      serverProfile: decodedProfile,
    );
    final streamUri = buildStreamUri(
      srv,
      track.id,
      maxBitRate: quality.requestMaxBitRate,
      format: quality.requestFormat,
    );
    if (streamUri == null) {
      _logger?.warn(
        '[downloads] Failed "${track.title}" (${track.id}): Invalid stream URL',
      );
      await _db.updateDownloadProgress(
        serverId,
        track.id,
        status: 'failed',
        errorMessage: 'Invalid stream URL',
      );
      if (!isStale()) {
        await _refreshFromDb(serverId);
      }
      return;
    }

    final ext = _resolveExtension(track, quality);
    final isSafRoot = DownloadFolderService.isContentUri(root);
    final String? stagingRoot = isSafRoot
        ? await _resolveStagingRootDir()
        : null;
    if (isStale()) return;

    final String downloadTargetPath;
    if (isSafRoot) {
      downloadTargetPath = p.join(
        stagingRoot!,
        '_saf_staging',
        '${_sanitizeSegment(serverId)}_${_sanitizeSegment(track.id)}.$ext',
      );
    } else {
      downloadTargetPath =
          entry.localPath.isNotEmpty &&
              !DownloadFolderService.isContentUri(entry.localPath)
          ? entry.localPath
          : p.join(
              root,
              _sanitizeSegment(serverId),
              'tracks',
              '${_sanitizeSegment(track.id)}.$ext',
            );
    }

    _activeTargetPaths[track.id] = downloadTargetPath;
    if (quality.requestFormat != null && quality.requestFormat != 'raw') {
      await DownloadStorage.deleteFileQuietly('$downloadTargetPath.part');
    }

    await _db.updateDownloadProgress(
      serverId,
      track.id,
      status: 'downloading',
      localPath: isSafRoot ? '' : downloadTargetPath,
      errorMessage: null,
    );
    if (isStale()) return;
    _logger?.info(
      '[downloads] Started "${track.title}" (${track.id}, format=${quality.effectiveFormat})',
    );
    await _refreshFromDb(serverId);
    if (isStale()) return;

    final httpClient = _createHttpClient();
    token.onCancel(httpClient.close);
    var lastUiProgressEmit = DateTime.fromMillisecondsSinceEpoch(0);
    var lastDbProgressWrite = DateTime.fromMillisecondsSinceEpoch(0);
    Future<void>? inFlightProgressWrite;
    String? createdSafUri;
    var completedInDb = false;
    try {
      final res = await DownloadStorage.downloadToFile(
        client: httpClient,
        uri: streamUri,
        finalPath: downloadTargetPath,
        cancelToken: token,
        onProgress: (received, total) {
          if (isStale()) return;
          if (total > 0 && received >= total) return;
          final now = DateTime.now();
          if (now.difference(lastUiProgressEmit).inMilliseconds >= 150) {
            lastUiProgressEmit = now;
            _updateTrackProgressInMemory(
              serverId,
              track.id,
              bytesReceived: received,
              totalBytes: total,
            );
          }
          if (now.difference(lastDbProgressWrite).inMilliseconds < 1000) {
            return;
          }
          lastDbProgressWrite = now;
          final prev = inFlightProgressWrite;
          late final Future<void> writeFuture;
          writeFuture = () async {
            if (prev != null) {
              try {
                await prev;
              } catch (_) {}
            }
            if (isStale()) return;
            try {
              await _db.updateDownloadProgress(
                serverId,
                track.id,
                status: 'downloading',
                bytesReceived: received,
                totalBytes: total,
              );
            } catch (e) {
              _logger?.warn(
                '[downloads] Ignoring progress DB write error for "${track.title}" (${track.id}): $e',
              );
            }
          }();
          inFlightProgressWrite = writeFuture;
          unawaited(writeFuture);
        },
      );
      if (isStale()) return;

      var resolvedFinalPath = res.finalPath;
      if (isSafRoot) {
        final relativePath =
            '${_sanitizeSegment(serverId)}/tracks/${_sanitizeSegment(track.id)}.$ext';
        try {
          resolvedFinalPath = await _writeSafFile(
            treeUri: root,
            relativePath: relativePath,
            tempFilePath: res.finalPath,
          );
          if (resolvedFinalPath.isNotEmpty) {
            createdSafUri = resolvedFinalPath;
          }
        } finally {
          await DownloadStorage.deleteFileQuietly(res.finalPath);
        }
        if (isStale()) return;
      }

      // Best-effort offline cover art cache (kept on filesystem so Image.file works).
      String? coverPath = entry.coverPath;
      final coverRoot = isSafRoot ? stagingRoot! : root;
      final coverId = track.coverArt.isNotEmpty
          ? track.coverArt
          : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
      if (coverId.isNotEmpty) {
        final targetCover = p.join(
          coverRoot,
          _sanitizeSegment(serverId),
          'covers',
          '${_sanitizeSegment(coverId)}.img',
        );
        if (!DownloadStorage.fileExistsSync(targetCover)) {
          final coverUri = buildCoverArtUri(srv, coverId, size: 512);
          if (coverUri != null) {
            try {
              final resp = await httpClient
                  .get(coverUri)
                  .timeout(const Duration(seconds: 30));
              if (isStale()) return;
              if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
                await DownloadStorage.writeBytesAtomic(
                  targetCover,
                  resp.bodyBytes,
                );
                coverPath = targetCover;
              }
            } catch (_) {}
          }
        } else {
          coverPath = targetCover;
        }
      }
      if (isStale()) return;

      // Best-effort offline lyrics cache (reuse in-memory cache first, else fetch).
      String? lyricsJson = entry.lyricsJson;
      if (lyricsJson == null || lyricsJson.isEmpty) {
        final memCached = _getCachedLyrics?.call(serverId, track.id);
        if (memCached != null && memCached.isNotEmpty) {
          lyricsJson = jsonEncode([for (final l in memCached) l.toJson()]);
        } else {
          try {
            final srv = _getServer();
            final lyrics = await client.getLyricsBySongId(
              track.id,
              enhanced:
                  (getUseSongLyricsV2?.call() ?? true) &&
                  (srv?.supportsExtension('songLyrics', minVersion: 2) ?? false),
            );
            if (lyrics.isNotEmpty) {
              lyricsJson = jsonEncode([for (final l in lyrics) l.toJson()]);
            }
          } catch (e) {
            _logger?.warn('[downloads] Lyrics fetch skipped for "${track.title}": $e');
          }
        }
      }

      // Best-effort ReplayGain metadata persistence so offline local playback
      // always has ReplayGain immediately available with 0 network calls.
      if (!track.replayGain.hasAny) {
        try {
          final fullTrack = await client
              .getSong(track.id)
              .timeout(const Duration(seconds: 5));
          if (!isStale() && fullTrack.replayGain.hasAny) {
            final enriched = track.copyWith(replayGain: fullTrack.replayGain);
            await _db.updateDownloadTrackJson(
              serverId,
              track.id,
              jsonEncode(enriched.toJson()),
            );
          }
        } catch (e) {
          _logger?.info(
            '[downloads] ReplayGain metadata fetch skipped for "${track.title}": $e',
          );
        }
      }
      if (isStale()) return;

      if (inFlightProgressWrite != null) {
        try {
          await inFlightProgressWrite;
        } catch (_) {}
      }
      if (isStale()) return;

      await _db.markDownloadCompleted(
        serverId,
        track.id,
        localPath: resolvedFinalPath,
        fileBytes: res.bytes,
        coverPath: coverPath,
        lyricsJson: lyricsJson,
      );
      completedInDb = true;
      if (isStale()) return;
      _logger?.info(
        '[downloads] Completed "${track.title}" (${track.id}, ${res.bytes} bytes)',
      );
      await _refreshFromDb(serverId);
      if (isStale()) return;
      await enforceStorageCap(protectTrackId: track.id);
    } catch (e) {
      if (inFlightProgressWrite != null) {
        try {
          await inFlightProgressWrite;
        } catch (_) {}
      }
      if (isStale()) return;
      _logger?.warn('[downloads] Failed "${track.title}" (${track.id}): $e');
      await _db.updateDownloadProgress(
        serverId,
        track.id,
        status: 'failed',
        errorMessage: e.toString(),
      );
      if (isStale()) return;
      await _refreshFromDb(serverId);
    } finally {
      if (!completedInDb && createdSafUri != null && createdSafUri.isNotEmpty) {
        await DownloadStorage.deleteFileQuietly(createdSafUri);
      }
      if (_activeTargetPaths[track.id] == downloadTargetPath) {
        _activeTargetPaths.remove(track.id);
      }
      httpClient.close();
    }
  }

  Future<void> _pruneOrphanedCover(String serverId, String? coverPath) async {
    if (coverPath == null || coverPath.isEmpty) return;
    final stillUsed = await _db.hasCoverPathReference(serverId, coverPath);
    if (!stillUsed) {
      await DownloadStorage.deleteFileQuietly(coverPath);
    }
  }

  void _scheduleClientRetry() {
    if (_disposed || _clientRetryTimer != null) return;
    _clientRetryTimer = Timer(const Duration(seconds: 2), () {
      _clientRetryTimer = null;
      if (_disposed || _pendingQueue.isEmpty) return;
      _schedulePump();
    });
  }

  void _cancelAllActive() {
    if (_activeTokens.isNotEmpty) {
      _logger?.info(
        '[downloads] Cancelled ${_activeTokens.length} active download(s)',
      );
    }
    for (final token in _activeTokens.values) {
      token.cancel();
    }
    _activeTokens.clear();
    _activeFutures.clear();
    _activeTargetPaths.clear();
  }

  void _emit(DownloadsState next) {
    if (_disposed) return;
    _state = next;
    if (!_stateCtrl.isClosed) {
      _stateCtrl.add(next);
    }
    _onStateChanged?.call(next);
  }

  static String _resolveExtension(Track track, ResolvedQuality quality) {
    final fmt = quality.effectiveFormat.trim().toLowerCase();
    if (fmt == 'raw' || fmt.isEmpty) {
      final suf = track.suffix.trim().toLowerCase();
      return suf.isEmpty ? 'bin' : suf;
    }
    if (fmt == 'aac') return 'm4a';
    return fmt;
  }

  static String _sanitizeSegment(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  Future<void> dispose() async {
    _disposed = true;
    _clientRetryTimer?.cancel();
    _clientRetryTimer = null;
    _cancelAllActive();
    _pendingQueue.clear();
    _setWaitingForWifi(false);
    await _stateCtrl.close();
  }
}
