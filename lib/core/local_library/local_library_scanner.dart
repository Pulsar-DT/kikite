import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../downloads/download_folder_service.dart';
import '../logging/app_logger.dart';
import '../persistence/app_database.dart';
import 'local_library_scanner_stub.dart'
    if (dart.library.io) 'local_library_scanner_io.dart'
    as io;
import 'local_metadata_reader.dart';

/// Immutable progress snapshot emitted by [LocalLibraryScanner].
@immutable
class LocalScanProgress {
  const LocalScanProgress({
    this.scanning = false,
    this.totalFiles = 0,
    this.processedFiles = 0,
    this.addedOrUpdated = 0,
    this.removed = 0,
    this.currentFolder = '',
    this.error,
  });

  final bool scanning;
  final int totalFiles;
  final int processedFiles;
  final int addedOrUpdated;
  final int removed;
  final String currentFolder;
  final String? error;

  double get fraction =>
      totalFiles > 0 ? (processedFiles / totalFiles).clamp(0.0, 1.0) : 0.0;

  LocalScanProgress copyWith({
    bool? scanning,
    int? totalFiles,
    int? processedFiles,
    int? addedOrUpdated,
    int? removed,
    String? currentFolder,
    String? error,
    bool clearError = false,
  }) => LocalScanProgress(
    scanning: scanning ?? this.scanning,
    totalFiles: totalFiles ?? this.totalFiles,
    processedFiles: processedFiles ?? this.processedFiles,
    addedOrUpdated: addedOrUpdated ?? this.addedOrUpdated,
    removed: removed ?? this.removed,
    currentFolder: currentFolder ?? this.currentFolder,
    error: clearError ? null : (error ?? this.error),
  );
}

String _sha1Hex16(String input) =>
    sha1.convert(utf8.encode(input)).toString().substring(0, 16);

/// Normalizes a folder path for deterministic ID generation and storage.
String normalizeLocalFolderPath(String rawPath) {
  var trimmed = rawPath.trim();
  if (trimmed.isEmpty || DownloadFolderService.isContentUri(trimmed)) {
    return trimmed;
  }
  while (trimmed.length > 1 &&
      (trimmed.endsWith('/') || trimmed.endsWith('\\')) &&
      !(trimmed.length == 3 && trimmed[1] == ':')) {
    trimmed = trimmed.substring(0, trimmed.length - 1);
  }
  return trimmed;
}

/// Deterministic ID for a local folder (`lf_<sha1>`).
String localFolderIdForPath(String path) =>
    'lf_${_sha1Hex16(normalizeLocalFolderPath(path))}';

/// Deterministic ID for a local track (`lt_<sha1>`).
String localTrackIdForPath(String filePath) => 'lt_${_sha1Hex16(filePath)}';

/// Deterministic ID for a local artist (`lar_<sha1>`).
String localArtistIdForName(String albumArtist) =>
    'lar_${_sha1Hex16(albumArtist.toLowerCase())}';

/// Deterministic ID for a local album (`la_<sha1>`).
String localAlbumIdFor(String albumArtist, String albumName) =>
    'la_${_sha1Hex16('${albumArtist.toLowerCase()}||${albumName.toLowerCase()}')}';

/// Deterministic ID for cached embedded cover bytes (`lc_<sha1>`).
String localCoverIdForBytes(List<int> bytes) =>
    'lc_${sha1.convert(bytes).toString().substring(0, 16)}';

/// Deterministic ID for a folder cover file path (`lc_<sha1>`).
String localCoverIdForPath(String coverPath) => 'lc_${_sha1Hex16(coverPath)}';

String _deriveFolderDisplayName(String folderPath) {
  final trimmed = folderPath.trim();
  if (trimmed.isEmpty) return 'Local Folder';
  if (DownloadFolderService.isContentUri(trimmed)) {
    final decoded = Uri.decodeComponent(trimmed);
    final colonIdx = decoded.lastIndexOf(':');
    final tail = colonIdx >= 0 ? decoded.substring(colonIdx + 1) : decoded;
    final clean = tail.replaceAll('\\', '/').split('/').where((s) => s.isNotEmpty);
    if (clean.isNotEmpty) return clean.last;
    return 'Local Folder';
  }
  final normalized = trimmed.replaceAll('\\', '/');
  final base = p.posix.basename(normalized);
  return base.isNotEmpty && base != '/' ? base : trimmed;
}

/// Incremental scanner for local music folders (desktop filesystem paths and
/// Android SAF `content://` trees).
class LocalLibraryScanner {
  LocalLibraryScanner(
    this.db, {
    this.coverCacheDirPath,
    this.logger,
    this.onProgress,
    this.onLibraryChanged,
  });

  final AppDatabase db;
  final String? coverCacheDirPath;
  final AppLogger? logger;
  final void Function(LocalScanProgress)? onProgress;
  final void Function()? onLibraryChanged;

  static const int _upsertBatchSize = 100;
  static const int _progressEmitStride = 8;

  LocalScanProgress _progress = const LocalScanProgress();
  Future<LocalScanProgress>? _inFlightScan;
  bool _inFlightIsAll = false;
  bool _inFlightForceRescan = false;
  Set<String> _inFlightFolderIds = const <String>{};
  bool _pendingScanAll = false;
  final Map<String, LocalFolder> _pendingFolders = <String, LocalFolder>{};
  bool _pendingForceRescan = false;
  Completer<LocalScanProgress>? _pendingScanCompleter;

  bool get isScanning => _inFlightScan != null;
  LocalScanProgress get progress => _progress;

  /// Registers (or updates) a local folder in Drift and returns the saved row.
  Future<LocalFolder> addFolder(String path, {String? name}) async {
    final normalizedPath = normalizeLocalFolderPath(path);
    if (normalizedPath.isEmpty) {
      throw ArgumentError.value(path, 'path', 'Folder path cannot be empty');
    }
    final id = localFolderIdForPath(normalizedPath);
    final existing = await db.getLocalFolder(id);
    final resolvedName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (existing?.name ?? _deriveFolderDisplayName(normalizedPath));

    await db.upsertLocalFolder(
      LocalFoldersCompanion.insert(
        id: id,
        name: resolvedName,
        path: normalizedPath,
        enabled: Value(existing?.enabled ?? true),
        addedAt: Value(existing?.addedAt ?? DateTime.now()),
        lastScannedAt: Value(existing?.lastScannedAt),
        trackCount: Value(existing?.trackCount ?? 0),
      ),
    );
    onLibraryChanged?.call();
    return (await db.getLocalFolder(id))!;
  }

  /// Removes a local folder and cascades deletion of its indexed tracks.
  Future<void> removeFolder(String folderId) async {
    _pendingFolders.remove(folderId);
    await db.deleteLocalFolder(folderId);
    await pruneUnreferencedCoverCache();
    onLibraryChanged?.call();
  }

  /// Clears all local library database rows and prunes cached cover art.
  Future<void> clearLocalLibrary() async {
    _pendingScanAll = false;
    _pendingFolders.clear();
    await db.clearLocalLibrary();
    await pruneUnreferencedCoverCache();
    onLibraryChanged?.call();
  }

  /// Deletes any cached cover files in `local_cover_cache` that are no longer
  /// referenced by any row in `local_tracks`.
  Future<int> pruneUnreferencedCoverCache() async {
    final resolvedCoverCacheDir =
        coverCacheDirPath ?? await io.resolveDefaultCoverCacheDirPath();
    if (resolvedCoverCacheDir == null || resolvedCoverCacheDir.isEmpty) {
      return 0;
    }
    final allTracks = await db.loadLocalTracks(includeDisabledFolders: true);
    final referenced = <String>{
      for (final t in allTracks)
        if (t.coverPath != null && t.coverPath!.isNotEmpty) t.coverPath!,
    };
    return io.pruneUnreferencedCoverCacheFiles(
      resolvedCoverCacheDir,
      referenced,
    );
  }

  /// Toggles whether [folderId] is enabled in library queries and scans.
  Future<void> setFolderEnabled(String folderId, bool enabled) async {
    await db.setLocalFolderEnabled(folderId, enabled);
    onLibraryChanged?.call();
  }

  /// Scans all enabled local folders incrementally (or forces re-parsing when
  /// [forceRescan] is `true`).
  ///
  /// Identical concurrent calls coalesce onto the in-flight scan future;
  /// requests not covered by the in-flight scan (e.g. a full scan while a
  /// single-folder scan is running, or `forceRescan: true` during an
  /// incremental scan) are queued for a follow-up pass.
  Future<LocalScanProgress> scanAll({bool forceRescan = false}) {
    final active = _inFlightScan;
    if (active != null) {
      if (_inFlightIsAll &&
          (!forceRescan || _inFlightForceRescan) &&
          _pendingScanCompleter == null) {
        return active;
      }
      _pendingScanAll = true;
      _pendingFolders.clear();
      _pendingForceRescan = _pendingForceRescan || forceRescan;
      final completer =
          _pendingScanCompleter ??= Completer<LocalScanProgress>();
      return completer.future;
    }

    return _startScan(
      () => _executeScanAll(forceRescan: forceRescan),
      isAll: true,
      forceRescan: forceRescan,
      folderIds: const <String>{},
    );
  }

  /// Scans a single [folder] incrementally (or forces re-parsing when
  /// [forceRescan] is `true`).
  ///
  /// Requests already covered by the in-flight scan coalesce onto it;
  /// uncovered folders or stronger `forceRescan: true` requests are queued for
  /// a follow-up pass instead of being dropped.
  Future<LocalScanProgress> scanFolder(
    LocalFolder folder, {
    bool forceRescan = false,
  }) {
    final active = _inFlightScan;
    if (active != null) {
      if ((_inFlightIsAll || _inFlightFolderIds.contains(folder.id)) &&
          (!forceRescan || _inFlightForceRescan) &&
          _pendingScanCompleter == null) {
        return active;
      }
      if (!_pendingScanAll) {
        _pendingFolders[folder.id] = folder;
      }
      _pendingForceRescan = _pendingForceRescan || forceRescan;
      final completer =
          _pendingScanCompleter ??= Completer<LocalScanProgress>();
      return completer.future;
    }

    return _startScan(
      () => _executeScanFolders(<LocalFolder>[folder], forceRescan: forceRescan),
      isAll: false,
      forceRescan: forceRescan,
      folderIds: <String>{folder.id},
    );
  }

  Future<LocalScanProgress> _startScan(
    Future<LocalScanProgress> Function() run, {
    required bool isAll,
    required bool forceRescan,
    required Set<String> folderIds,
  }) {
    final future = run();
    _inFlightScan = future;
    _inFlightIsAll = isAll;
    _inFlightForceRescan = forceRescan;
    _inFlightFolderIds = folderIds;
    future.whenComplete(() {
      if (!identical(_inFlightScan, future)) return;
      _inFlightScan = null;
      _inFlightIsAll = false;
      _inFlightForceRescan = false;
      _inFlightFolderIds = const <String>{};
      _drainPendingScan();
    });
    return future;
  }

  void _drainPendingScan() {
    final completer = _pendingScanCompleter;
    if (completer == null) return;
    final scanAllRequested = _pendingScanAll;
    final queuedFolders = List<LocalFolder>.of(_pendingFolders.values);
    final force = _pendingForceRescan;
    _pendingScanAll = false;
    _pendingFolders.clear();
    _pendingForceRescan = false;
    _pendingScanCompleter = null;

    if (!scanAllRequested && queuedFolders.isEmpty) {
      completer.complete(_progress);
      return;
    }

    final nextFuture = _startScan(
      () => scanAllRequested
          ? _executeScanAll(forceRescan: force)
          : _executeScanFolders(queuedFolders, forceRescan: force),
      isAll: scanAllRequested,
      forceRescan: force,
      folderIds: scanAllRequested
          ? const <String>{}
          : <String>{for (final f in queuedFolders) f.id},
    );
    nextFuture.then(
      (result) {
        if (!completer.isCompleted) completer.complete(result);
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.completeError(error, stack);
      },
    );
  }

  Future<LocalScanProgress> _executeScanAll({required bool forceRescan}) async {
    final folders = await db.loadLocalFolders(enabledOnly: true);
    return _executeScanFolders(folders, forceRescan: forceRescan);
  }

  Future<LocalScanProgress> _executeScanFolders(
    List<LocalFolder> folders, {
    required bool forceRescan,
  }) async {
    _emit(const LocalScanProgress(scanning: true));

    final resolvedCoverCacheDir =
        coverCacheDirPath ?? await io.resolveDefaultCoverCacheDirPath();

    // Phase 1: Discover audio files across all target folders so totalFiles is
    // accurate from the start.
    final discoveredByFolder = <LocalFolder, List<io.ScannedAudioFile>>{};
    var totalFiles = 0;
    String? lastError;

    for (final folder in folders) {
      _emit(
        LocalScanProgress(
          scanning: true,
          totalFiles: totalFiles,
          currentFolder: folder.name,
          error: lastError,
        ),
      );
      try {
        final files = await io.listFolderAudioFiles(folder.path);
        discoveredByFolder[folder] = files;
        totalFiles += files.length;
      } catch (e) {
        lastError = 'Failed to list "${folder.name}": $e';
        logger?.warn('[local-scan] $lastError');
      }
    }

    var processedFiles = 0;
    var addedOrUpdated = 0;
    var removed = 0;

    // Phase 2: Incrementally parse changed/new files, cache covers, batch
    // upsert into Drift, and prune disappeared files per folder.
    for (final entry in discoveredByFolder.entries) {
      final folder = entry.key;
      final files = entry.value;

      if (await db.getLocalFolder(folder.id) == null) {
        continue;
      }

      _emit(
        LocalScanProgress(
          scanning: true,
          totalFiles: totalFiles,
          processedFiles: processedFiles,
          addedOrUpdated: addedOrUpdated,
          removed: removed,
          currentFolder: folder.name,
          error: lastError,
        ),
      );

      final existingTracks = await db.loadLocalTracks(
        folderId: folder.id,
        includeDisabledFolders: true,
      );
      final existingById = <String, LocalTrack>{
        for (final t in existingTracks) t.id: t,
      };

      final presentTrackIds = <String>{};
      final pendingUpserts = <LocalTracksCompanion>[];
      final folderCoverCache = <String, String?>{};
      var sinceLastEmit = 0;
      var folderRemoved = false;

      for (final file in files) {
        final trackId = localTrackIdForPath(file.filePath);
        presentTrackIds.add(trackId);

        final existing = existingById[trackId];
        if (!forceRescan &&
            existing != null &&
            existing.fileSize == file.fileSize &&
            existing.modifiedAtMs == file.modifiedAtMs) {
          final existingCoverPath = existing.coverPath?.trim() ?? '';
          final coverStillPresent = existingCoverPath.isEmpty ||
              await io.fileExistsAtPath(existingCoverPath);
          if (coverStillPresent) {
            processedFiles++;
            sinceLastEmit++;
            if (sinceLastEmit >= _progressEmitStride) {
              sinceLastEmit = 0;
              _emit(
                LocalScanProgress(
                  scanning: true,
                  totalFiles: totalFiles,
                  processedFiles: processedFiles,
                  addedOrUpdated: addedOrUpdated,
                  removed: removed,
                  currentFolder: folder.name,
                  error: lastError,
                ),
              );
            }
            continue;
          }
        }

        final parsed = await _readMetadataForFile(file);
        final effectiveAlbumArtist = parsed.albumArtist.trim().isNotEmpty
            ? parsed.albumArtist.trim()
            : (parsed.artist.trim().isNotEmpty
                  ? parsed.artist.trim()
                  : 'Unknown Artist');
        final effectiveArtist = parsed.artist.trim().isNotEmpty
            ? parsed.artist.trim()
            : effectiveAlbumArtist;
        final artistId = localArtistIdForName(effectiveAlbumArtist);
        final albumName = parsed.album.trim().isNotEmpty
            ? parsed.album.trim()
            : 'Unknown Album';
        final albumId = localAlbumIdFor(effectiveAlbumArtist, albumName);

        String coverId = '';
        String? coverPath;
        final embeddedCover = parsed.coverBytes;
        if (embeddedCover != null && embeddedCover.isNotEmpty) {
          final cid = localCoverIdForBytes(embeddedCover.bytes);
          if (resolvedCoverCacheDir != null &&
              resolvedCoverCacheDir.isNotEmpty) {
            final cachedPath = await io.writeEmbeddedCoverToCache(
              resolvedCoverCacheDir,
              cid,
              embeddedCover,
            );
            if (cachedPath != null && cachedPath.isNotEmpty) {
              coverId = cid;
              coverPath = cachedPath;
            }
          }
        } else if (!file.isSaf) {
          final parentDir = p.dirname(file.filePath);
          final folderCover = folderCoverCache.containsKey(parentDir)
              ? folderCoverCache[parentDir]
              : (folderCoverCache[parentDir] =
                    await findFolderCoverPath(file.filePath));
          if (folderCover != null && folderCover.isNotEmpty) {
            coverId = localCoverIdForPath(folderCover);
            coverPath = folderCover;
          }
        }

        final title = parsed.title.trim().isNotEmpty
            ? parsed.title.trim()
            : p.basenameWithoutExtension(file.relativePath);
        final suffix = parsed.suffix.isNotEmpty
            ? parsed.suffix
            : extractAudioExtension(file.relativePath);
        final contentType = parsed.contentType.isNotEmpty
            ? parsed.contentType
            : contentTypeForAudioExtension(suffix);

        pendingUpserts.add(
          LocalTracksCompanion.insert(
            id: trackId,
            folderId: folder.id,
            filePath: file.filePath,
            relativePath: Value(file.relativePath),
            fileSize: Value(file.fileSize),
            modifiedAtMs: Value(file.modifiedAtMs),
            title: title,
            artist: Value(effectiveArtist),
            albumArtist: Value(effectiveAlbumArtist),
            album: Value(albumName),
            artistId: Value(artistId),
            albumId: Value(albumId),
            genre: Value(parsed.genre.trim()),
            year: Value(parsed.year),
            trackNumber: Value(parsed.trackNumber),
            discNumber: Value(parsed.discNumber),
            durationSec: Value(parsed.durationSec),
            bitRate: Value(parsed.bitRate),
            sampleRate: Value(parsed.sampleRate),
            bitDepth: Value(existing?.bitDepth),
            channels: Value(existing?.channels),
            suffix: Value(suffix),
            contentType: Value(contentType),
            rgTrackGain: Value(parsed.replayGain.trackGain),
            rgAlbumGain: Value(parsed.replayGain.albumGain),
            rgTrackPeak: Value(parsed.replayGain.trackPeak),
            rgAlbumPeak: Value(parsed.replayGain.albumPeak),
            coverId: Value(coverId),
            coverPath: Value(coverPath),
            embeddedLyrics: Value(parsed.embeddedLyrics),
            // Preserve user state across incremental & forced rescans.
            starred: Value(existing?.starred ?? false),
            starredAt: Value(existing?.starredAt),
            userRating: Value(existing?.userRating ?? 0),
            playCount: Value(existing?.playCount ?? 0),
            lastPlayedAt: Value(existing?.lastPlayedAt),
            addedAt: Value(existing?.addedAt ?? DateTime.now()),
          ),
        );

        addedOrUpdated++;
        processedFiles++;
        sinceLastEmit++;

        if (pendingUpserts.length >= _upsertBatchSize) {
          if (await db.getLocalFolder(folder.id) == null) {
            pendingUpserts.clear();
            folderRemoved = true;
            break;
          }
          await db.upsertLocalTracks(pendingUpserts);
          pendingUpserts.clear();
          if (await db.getLocalFolder(folder.id) == null) {
            await db.deleteLocalTracksInFolder(folder.id);
            folderRemoved = true;
            break;
          }
        }
        if (sinceLastEmit >= _progressEmitStride) {
          sinceLastEmit = 0;
          _emit(
            LocalScanProgress(
              scanning: true,
              totalFiles: totalFiles,
              processedFiles: processedFiles,
              addedOrUpdated: addedOrUpdated,
              removed: removed,
              currentFolder: folder.name,
              error: lastError,
            ),
          );
        }
      }

      if (folderRemoved || await db.getLocalFolder(folder.id) == null) {
        pendingUpserts.clear();
        continue;
      }

      if (pendingUpserts.isNotEmpty) {
        await db.upsertLocalTracks(pendingUpserts);
        pendingUpserts.clear();
        if (await db.getLocalFolder(folder.id) == null) {
          await db.deleteLocalTracksInFolder(folder.id);
          continue;
        }
      }

      final deletedInFolder = await db.deleteMissingLocalTracksInFolder(
        folder.id,
        presentTrackIds,
      );
      removed += deletedInFolder;

      if (await db.getLocalFolder(folder.id) == null) {
        await db.deleteLocalTracksInFolder(folder.id);
        continue;
      }

      final folderTrackCount = await db.countLocalTracksInFolder(folder.id);
      await db.updateLocalFolderScanMetadata(
        folder.id,
        scannedAt: DateTime.now(),
        trackCount: folderTrackCount,
      );
    }

    await pruneUnreferencedCoverCache();

    final finalProgress = LocalScanProgress(
      scanning: false,
      totalFiles: totalFiles,
      processedFiles: processedFiles,
      addedOrUpdated: addedOrUpdated,
      removed: removed,
      currentFolder: '',
      error: lastError,
    );
    _emit(finalProgress);
    onLibraryChanged?.call();
    return finalProgress;
  }

  Future<LocalParsedMetadata> _readMetadataForFile(
    io.ScannedAudioFile file,
  ) async {
    if (!file.isSaf) {
      return readLocalAudioMetadata(
        file.filePath,
        fallbackRelativePath: file.relativePath,
        readCover: true,
      );
    }

    final ext = extractAudioExtension(file.relativePath);
    String? tempPath;
    try {
      tempPath = await DownloadFolderService.copyUriToTemp(
        file.filePath,
        fileExtension: ext.isNotEmpty ? '.$ext' : null,
      );
      return await readLocalAudioMetadata(
        tempPath ?? file.filePath,
        fallbackRelativePath: file.relativePath,
        readCover: true,
      );
    } catch (e) {
      logger?.warn('[local-scan] SAF metadata read failed for ${file.relativePath}: $e');
      return readLocalAudioMetadata(
        file.filePath,
        fallbackRelativePath: file.relativePath,
        readCover: false,
      );
    } finally {
      if (tempPath != null && tempPath.isNotEmpty) {
        await DownloadFolderService.deleteTempFile(tempPath);
      }
    }
  }

  void _emit(LocalScanProgress next) {
    _progress = next;
    onProgress?.call(next);
  }
}
