import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

const Set<String> _kAudioExts = {
  'flac',
  'mp3',
  'ogg',
  'opus',
  'm4a',
  'aac',
  'wav',
  'aiff',
  'ape',
  'wv',
  'dsf',
};

const Set<String> _kCompanionExts = {
  'lrc',
  'jpg',
  'jpeg',
  'png',
  'webp',
};

const Set<String> _kArchiveExts = {
  'zip',
  'tar',
  'gz',
  'tgz',
  'bz2',
  'tbz2',
};

const List<String> _kPickerExts = [
  'flac',
  'mp3',
  'ogg',
  'opus',
  'm4a',
  'aac',
  'wav',
  'aiff',
  'ape',
  'wv',
  'dsf',
  'zip',
  'tar',
  'gz',
  'tgz',
  'bz2',
  'tbz2',
  'lrc',
  'jpg',
  'jpeg',
  'png',
];

bool _isDesktopPlatform() =>
    !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows);

/// Formats a byte count into a human-readable file size string.
String formatUploadBytes(int? bytes) {
  if (bytes == null || bytes < 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

enum UploadQueueStatus {
  pending,
  uploading,
  queuedForBeets,
  done,
  skipped,
  error,
  cancelled,
}

/// A single queued file in the Music Upload dialog.
class UploadQueueItem {
  UploadQueueItem({
    required this.id,
    required this.filename,
    this.relativePath,
    this.sizeBytes,
    this.xFile,
    this.filePath,
    this.status = UploadQueueStatus.pending,
    this.sentBytes = 0,
    this.totalBytes = 0,
    this.statusDetail,
  });

  final String id;
  final String filename;
  final String? relativePath;
  final int? sizeBytes;
  final XFile? xFile;
  final String? filePath;
  UploadQueueStatus status;
  int sentBytes;
  int totalBytes;
  String? statusDetail;

  bool get isIngesting =>
      status == UploadQueueStatus.uploading &&
      totalBytes > 0 &&
      sentBytes >= totalBytes;

  double? get progress {
    if (totalBytes <= 0) return null;
    return (sentBytes / totalBytes).clamp(0.0, 1.0);
  }

  /// Folder portion of [relativePath] (without the filename), if present.
  String? get relativeFolder {
    final rp = relativePath;
    if (rp == null || rp.isEmpty) return null;
    final dir = p.posix.dirname(rp);
    return (dir.isEmpty || dir == '.') ? null : dir;
  }
}

/// Recursively collects audio, cover art, and `.lrc` files from [rootDir],
/// preserving POSIX-style [UploadQueueItem.relativePath] rooted at the
/// selected directory's own name.
Future<List<UploadQueueItem>> collectUploadableFilesFromDirectory(
  Directory rootDir,
) async {
  final rootName = p.basename(rootDir.path);
  final rootAbs = rootDir.absolute.path;
  final collected = <UploadQueueItem>[];
  final dirsToVisit = <Directory>[rootDir];

  while (dirsToVisit.isNotEmpty) {
    final current = dirsToVisit.removeLast();
    final List<FileSystemEntity> entries;
    try {
      entries = await current
          .list(recursive: false, followLinks: false)
          .toList();
    } on FileSystemException {
      continue;
    }

    for (final entity in entries) {
      final baseName = p.basename(entity.path);
      if (baseName.startsWith('.')) continue;

      if (entity is Directory) {
        dirsToVisit.add(entity);
        continue;
      }
      if (entity is! File) continue;

      final relNative = p.relative(entity.absolute.path, from: rootAbs);
      final segments = p.split(relNative);
      if (segments.any((seg) => seg.startsWith('.'))) continue;

      final ext = p.extension(entity.path).replaceFirst('.', '').toLowerCase();
      if (!_kAudioExts.contains(ext) && !_kCompanionExts.contains(ext)) {
        continue;
      }

      int? size;
      try {
        size = await entity.length();
      } catch (_) {
        size = null;
      }

      final relPosix = rootName.isNotEmpty
          ? p.posix.joinAll([rootName, ...segments])
          : p.posix.joinAll(segments);

      collected.add(
        UploadQueueItem(
          id: '${entity.absolute.path}::$relPosix',
          filename: baseName,
          relativePath: relPosix,
          sizeBytes: size,
          filePath: entity.absolute.path,
        ),
      );
    }
  }

  collected.sort(
    (a, b) => (a.relativePath ?? a.filename).toLowerCase().compareTo(
      (b.relativePath ?? b.filename).toLowerCase(),
    ),
  );
  return collected;
}

/// Collects uploadable audio, archive, cover art, and `.lrc` items from
/// desktop-dropped [droppedFiles] (which may include both files and folders).
Future<List<UploadQueueItem>> collectUploadableItemsFromDroppedFiles(
  List<XFile> droppedFiles,
) async {
  final collected = <UploadQueueItem>[];
  final seenIds = <String>{};

  for (final dropped in droppedFiles) {
    final rawPath = dropped.path;
    if (rawPath.isEmpty) continue;

    final entityType = await FileSystemEntity.type(rawPath, followLinks: false);
    if (entityType == FileSystemEntityType.directory) {
      final dirItems = await collectUploadableFilesFromDirectory(
        Directory(rawPath),
      );
      for (final item in dirItems) {
        if (seenIds.add(item.id)) {
          collected.add(item);
        }
      }
      continue;
    }

    if (entityType != FileSystemEntityType.file) continue;
    final ext = p.extension(rawPath).replaceFirst('.', '').toLowerCase();
    if (!_kAudioExts.contains(ext) &&
        !_kCompanionExts.contains(ext) &&
        !_kArchiveExts.contains(ext)) {
      continue;
    }

    final file = File(rawPath);
    final absPath = file.absolute.path;
    if (!seenIds.add(absPath)) continue;

    int? size;
    try {
      size = await file.length();
    } catch (_) {
      size = null;
    }

    collected.add(
      UploadQueueItem(
        id: absPath,
        filename: p.basename(rawPath),
        sizeBytes: size,
        xFile: dropped,
        filePath: absPath,
      ),
    );
  }

  return collected;
}

void _invalidateLibraryCaches(WidgetRef ref, String serverId) {
  ref.read(serverCacheProvider).invalidate(serverId, 'homeFeed');
  ref.read(serverCacheProvider).invalidate(serverId, 'libraryOverview');
  ref.read(serverCacheProvider).invalidate(serverId, 'playlists');
  ref.invalidate(onzokuUploadLibraryProvider);
  ref.invalidate(onzokuAdminLibrariesProvider);
  ref.invalidate(musicFoldersProvider);
  ref.invalidate(playlistsProvider);
  ref.invalidate(homeFeedProvider);
  ref.invalidate(libraryOverviewProvider);
}

/// Opens a dialog that downloads tracks from a remote share and uploads them
/// into the currently signed-in server's library (`upload.view`).
Future<void> showShareUploadDialog(
  BuildContext context,
  WidgetRef ref, {
  required ShareInfo share,
  required ShareKind kind,
  required String shareBaseUrl,
  String sharePassword = '',
  http.Client? httpClient,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ShareUploadDialog(
      share: share,
      kind: kind,
      shareBaseUrl: shareBaseUrl,
      sharePassword: sharePassword,
      httpClient: httpClient,
    ),
  );
}

/// Builds a safe audio filename for uploading a remote shared [track],
/// formatted as `<trackNumber> - <artist> - <title>.<suffix>` when artist and
/// track number are present.
String buildShareUploadFilename(
  Track track,
  Map<String, String> responseHeaders,
) {
  var ext = track.suffix.trim().toLowerCase().replaceAll('.', '');
  if (ext.isEmpty) {
    final cd = responseHeaders['content-disposition'] ?? '';
    final m = RegExp(r'filename="?([^";]+)"?', caseSensitive: false).firstMatch(cd);
    final headerName = m?.group(1) ?? '';
    final headerExt = p.extension(headerName).replaceFirst('.', '').toLowerCase();
    if (headerExt.isNotEmpty) {
      ext = headerExt;
    }
  }
  if (ext.isEmpty) {
    final ct = (responseHeaders['content-type'] ?? '').toLowerCase();
    if (ct.contains('flac')) {
      ext = 'flac';
    } else if (ct.contains('ogg')) {
      ext = 'ogg';
    } else if (ct.contains('opus')) {
      ext = 'opus';
    } else if (ct.contains('mp4') || ct.contains('aac')) {
      ext = 'm4a';
    } else if (ct.contains('wav')) {
      ext = 'wav';
    } else {
      ext = 'mp3';
    }
  }
  String sanitize(String input) =>
      input.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  final rawTitle = track.title.trim().isNotEmpty ? track.title.trim() : track.id;
  final safeTitle = sanitize(rawTitle);
  final rawArtist = track.formattedArtist.trim();
  final safeArtist = rawArtist.isNotEmpty ? sanitize(rawArtist) : '';
  final parts = <String>[
    if (track.track > 0) track.track.toString().padLeft(2, '0'),
    if (safeArtist.isNotEmpty) safeArtist,
    safeTitle,
  ];
  return '${parts.join(' - ')}.$ext';
}

/// Opens the Music Upload dialog.
Future<void> showUploadDialog(
  BuildContext context,
  WidgetRef ref, {
  String? initialFolderId,
  List<UploadQueueItem>? initialItems,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UploadDialog(
      initialFolderId: initialFolderId,
      initialItems: initialItems,
    ),
  );
}

class _UploadDialog extends ConsumerStatefulWidget {
  const _UploadDialog({this.initialFolderId, this.initialItems});

  final String? initialFolderId;
  final List<UploadQueueItem>? initialItems;

  @override
  ConsumerState<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends ConsumerState<_UploadDialog> {
  final List<UploadQueueItem> _queue = [];
  String _selectedFolderId = '';
  bool _uploading = false;
  bool _cancelled = false;
  http.Client? _activeCancelClient;
  int _doneCount = 0;
  int _totalCount = 0;
  String? _summaryMessage;
  bool _summaryIsError = false;
  bool _summaryIsBeets = false;
  int _tab = 0; // 0 = Upload, 1 = Manage
  String? _actionStatus;
  int? _browsingLibId;
  String? _browsingLibName;
  bool _loadingAlbums = false;
  List<Album> _browsedAlbums = const [];
  int _browseSeq = 0;
  int _itemSeq = 0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _selectedFolderId = widget.initialFolderId ?? '';
    if (widget.initialItems != null) {
      _queue.addAll(widget.initialItems!);
    }
  }

  @override
  void dispose() {
    _cancelled = true;
    _activeCancelClient?.close();
    _activeCancelClient = null;
    super.dispose();
  }

  Future<void> _browseLibraryAlbums(int libId, String libName) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final seq = ++_browseSeq;
    setState(() {
      _browsingLibId = libId;
      _browsingLibName = libName;
      _loadingAlbums = true;
      _browsedAlbums = const [];
    });
    try {
      final albums = await client.getAlbumList2(
        type: 'newest',
        size: 30,
        musicFolderId: '$libId',
      );
      if (!mounted || seq != _browseSeq) return;
      setState(() {
        _browsedAlbums = albums;
        _loadingAlbums = false;
      });
    } catch (e) {
      if (!mounted || seq != _browseSeq) return;
      setState(() {
        _loadingAlbums = false;
        _actionStatus = 'Failed to list albums: $e';
      });
    }
  }

  Future<void> _runLibAction(
    String message,
    Future<void> Function(SubsonicClient client) op,
  ) async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) return;
    setState(() => _actionStatus = null);
    try {
      await op(client);
      if (!mounted) return;
      _invalidateLibraryCaches(ref, srv.id);
      setState(() => _actionStatus = message);
    } on SubsonicException catch (e) {
      if (mounted) {
        setState(() => _actionStatus = 'Error: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _actionStatus = 'Error: $e');
      }
    }
  }

  Future<void> _handleDroppedFiles(List<XFile> files) async {
    if (_uploading || !mounted || files.isEmpty) return;
    final List<UploadQueueItem> items;
    try {
      items = await collectUploadableItemsFromDroppedFiles(files);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to read dropped files: $e')),
      );
      return;
    }
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No supported audio files, archives, cover art, or .lrc files found.',
          ),
        ),
      );
      return;
    }
    if (_tab != 0) {
      setState(() => _tab = 0);
    }
    _enqueueItems(items);
  }

  void _enqueueItems(List<UploadQueueItem> incoming) {
    if (incoming.isEmpty || !mounted) return;
    final existingIds = {for (final item in _queue) item.id};
    final toAdd = <UploadQueueItem>[];
    for (final item in incoming) {
      if (existingIds.add(item.id)) {
        toAdd.add(item);
      }
    }
    if (toAdd.isEmpty) return;
    setState(() {
      _queue.addAll(toAdd);
      _summaryMessage = null;
    });
  }

  Future<void> _pickFiles() async {
    const audioGroup = XTypeGroup(
      label: 'Audio, Archives & Companion Files',
      extensions: _kPickerExts,
    );
    try {
      final files = await openFiles(acceptedTypeGroups: const [audioGroup]);
      if (files.isNotEmpty && mounted) {
        final items = <UploadQueueItem>[];
        for (final f in files) {
          final name = f.name.isNotEmpty
              ? p.basename(f.name)
              : (f.path.isNotEmpty ? p.basename(f.path) : '');
          if (name.isEmpty) continue;
          int? size;
          try {
            size = await f.length();
          } catch (_) {
            size = null;
          }
          final key = f.path.isNotEmpty ? f.path : '${name}_${++_itemSeq}';
          items.add(
            UploadQueueItem(
              id: key,
              filename: name,
              sizeBytes: size,
              xFile: f,
              filePath: f.path.isNotEmpty ? f.path : null,
            ),
          );
        }
        _enqueueItems(items);
      }
      return;
    } catch (_) {
      // Fallback to OS chooser utilities on Linux if portal is unavailable.
    }

    if (!kIsWeb && Platform.isLinux) {
      for (final cmd in const [
        ('kdialog', ['--getopenfilename', '--multiple', '--separate-output']),
        ('zenity', ['--file-selection', '--multiple', '--separator=\n']),
      ]) {
        try {
          final which = await Process.run('which', [cmd.$1]);
          if (which.exitCode != 0) continue;
          final res = await Process.run(cmd.$1, cmd.$2);
          if (res.exitCode == 0) {
            final raw = res.stdout.toString().trim();
            if (raw.isNotEmpty && mounted) {
              final paths = raw
                  .split('\n')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty);
              final items = <UploadQueueItem>[];
              for (final filePath in paths) {
                final file = File(filePath);
                int? size;
                try {
                  if (await file.exists()) size = await file.length();
                } catch (_) {
                  size = null;
                }
                items.add(
                  UploadQueueItem(
                    id: filePath,
                    filename: p.basename(filePath),
                    sizeBytes: size,
                    filePath: filePath,
                  ),
                );
              }
              _enqueueItems(items);
            }
          }
          return;
        } catch (_) {}
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File picker is unavailable on this system.'),
        ),
      );
    }
  }

  Future<void> _pickFolder() async {
    if (!_isDesktopPlatform()) return;
    String? dirPath;
    try {
      dirPath = await getDirectoryPath(
        confirmButtonText: context.l10n.uploadAddFolder,
      );
    } catch (_) {
      dirPath = null;
    }

    if (dirPath == null && Platform.isLinux) {
      for (final cmd in const [
        ('kdialog', ['--getexistingdirectory']),
        ('zenity', ['--file-selection', '--directory']),
      ]) {
        try {
          final which = await Process.run('which', [cmd.$1]);
          if (which.exitCode != 0) continue;
          final res = await Process.run(cmd.$1, cmd.$2);
          if (res.exitCode == 0) {
            final raw = res.stdout.toString().trim();
            if (raw.isNotEmpty) dirPath = raw;
          }
          break;
        } catch (_) {}
      }
    }

    if (dirPath == null || dirPath.isEmpty || !mounted) return;
    final List<UploadQueueItem> collected;
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;
      collected = await collectUploadableFilesFromDirectory(dir);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to read folder "${p.basename(dirPath)}": $e'),
        ),
      );
      return;
    }
    if (!mounted) return;
    if (collected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No supported audio, cover art, or .lrc files found in "${p.basename(dirPath)}".',
          ),
        ),
      );
      return;
    }
    _enqueueItems(collected);
  }

  void _cancelUpload() {
    if (!_uploading) return;
    setState(() => _cancelled = true);
    _activeCancelClient?.close();
    _activeCancelClient = null;
  }

  String _generateBatchId() {
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = Random().nextInt(0xFFFFFF).toRadixString(36);
    return 'batch-$ts-$rand';
  }

  String _resolveDestinationLabel(List<MusicFolder> folders, bool isOnzoku) {
    for (final f in folders) {
      if (f.id == _selectedFolderId) return f.name;
    }
    if (isOnzoku && folders.isNotEmpty) {
      return folders.first.name;
    }
    return isOnzoku ? 'music library' : 'server library';
  }

  Future<void> _startUpload() async {
    final targets = _queue
        .where(
          (item) =>
              item.status == UploadQueueStatus.pending ||
              item.status == UploadQueueStatus.error ||
              item.status == UploadQueueStatus.cancelled,
        )
        .toList();
    if (targets.isEmpty) return;

    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) return;

    final folders = ref.read(musicFoldersProvider).asData?.value ?? const [];
    final isOnzoku = srv.isOnzoku;
    final validIds = <String>{
      if (!isOnzoku) '',
      for (final f in folders) f.id,
    };
    final effectiveFolderId = validIds.contains(_selectedFolderId)
        ? _selectedFolderId
        : (isOnzoku && folders.isNotEmpty ? folders.first.id : '');

    final useBatch =
        targets.length > 1 || targets.any((i) => i.relativePath != null);
    final batchId = useBatch ? _generateBatchId() : null;

    setState(() {
      _uploading = true;
      _cancelled = false;
      _doneCount = 0;
      _totalCount = targets.length;
      _summaryMessage = null;
      _summaryIsError = false;
      _summaryIsBeets = false;
      for (final item in targets) {
        item.status = UploadQueueStatus.pending;
        item.sentBytes = 0;
        item.totalBytes = item.sizeBytes ?? 0;
        item.statusDetail = null;
      }
    });

    var succeededCount = 0;
    var uploadedTrackCount = 0;
    var skippedCount = 0;
    var failedCount = 0;
    var anyBeetsQueued = false;
    var batchFinalized = false;

    for (var i = 0; i < targets.length; i++) {
      if (_cancelled || !mounted) break;
      final item = targets[i];
      final isLast = i == targets.length - 1;

      setState(() {
        item.status = UploadQueueStatus.uploading;
        item.sentBytes = 0;
        item.statusDetail = null;
      });

      final cancelClient = http.Client();
      _activeCancelClient = cancelClient;
      var lastProgressTick = 0;

      try {
        final Stream<List<int>> stream;
        final int length;
        if (item.xFile != null) {
          length = await item.xFile!.length();
          stream = item.xFile!.openRead();
        } else if (!kIsWeb && item.filePath != null) {
          final file = File(item.filePath!);
          if (!await file.exists()) {
            if (!mounted) break;
            setState(() {
              item.status = UploadQueueStatus.error;
              item.statusDetail = 'File does not exist';
            });
            failedCount++;
            continue;
          }
          length = await file.length();
          stream = file.openRead();
        } else {
          setState(() {
            item.status = UploadQueueStatus.error;
            item.statusDetail = 'Cannot read file stream';
          });
          failedCount++;
          continue;
        }

        if (mounted) {
          setState(() => item.totalBytes = length);
        }

        final res = await client.uploadFile(
          filename: item.filename,
          byteStream: stream,
          length: length,
          folderId: effectiveFolderId.isEmpty ? null : effectiveFolderId,
          cancelClient: cancelClient,
          relativePath: item.relativePath,
          batchId: batchId,
          batchComplete: batchId != null && isLast,
          onProgress: (sent, total) {
            if (!mounted) return;
            final now = DateTime.now().millisecondsSinceEpoch;
            if (sent >= total || now - lastProgressTick >= 50) {
              lastProgressTick = now;
              setState(() {
                item.sentBytes = sent;
                item.totalBytes = total;
              });
            }
          },
        );
        if (batchId != null && isLast) {
          batchFinalized = true;
        }

        if (!mounted) break;
        if (res.taggerStatus == 'queued') {
          anyBeetsQueued = true;
          succeededCount++;
          uploadedTrackCount +=
              res.uploads.isNotEmpty ? res.uploads.length : 1;
          setState(() {
            item.status = UploadQueueStatus.queuedForBeets;
            item.sentBytes = item.totalBytes;
          });
        } else if (res.uploads.isEmpty && res.skipped.isNotEmpty) {
          skippedCount++;
          setState(() {
            item.status = UploadQueueStatus.skipped;
            item.statusDetail = res.skipped
                .map((s) => s.reason)
                .where((r) => r.isNotEmpty)
                .join(', ');
          });
        } else {
          succeededCount++;
          uploadedTrackCount +=
              res.uploads.isNotEmpty ? res.uploads.length : 1;
          setState(() {
            item.status = UploadQueueStatus.done;
            item.sentBytes = item.totalBytes;
          });
        }
      } on SubsonicException catch (e) {
        if (_cancelled) {
          if (mounted) {
            setState(() {
              item.status = UploadQueueStatus.cancelled;
              item.statusDetail = 'Cancelled';
            });
          }
          break;
        }
        failedCount++;
        if (mounted) {
          setState(() {
            item.status = UploadQueueStatus.error;
            item.statusDetail = e.message;
          });
        }
      } catch (e) {
        if (_cancelled) {
          if (mounted) {
            setState(() {
              item.status = UploadQueueStatus.cancelled;
              item.statusDetail = 'Cancelled';
            });
          }
          break;
        }
        failedCount++;
        if (mounted) {
          setState(() {
            item.status = UploadQueueStatus.error;
            item.statusDetail = e.toString();
          });
        }
      } finally {
        cancelClient.close();
        if (_activeCancelClient == cancelClient) {
          _activeCancelClient = null;
        }
        if (mounted) {
          setState(() => _doneCount++);
        }
      }
    }

    if (batchId != null && succeededCount > 0 && !batchFinalized) {
      try {
        final finRes = await client.finalizeUploadBatch(
          batchId: batchId,
          folderId: effectiveFolderId.isEmpty ? null : effectiveFolderId,
        );
        if (finRes.taggerStatus == 'queued') {
          anyBeetsQueued = true;
        }
      } catch (_) {
        // Best-effort finalization; server may not have tagger batching active.
      }
    }

    if (!mounted) return;
    if (succeededCount > 0) {
      _invalidateLibraryCaches(ref, srv.id);
    }

    final destLabel = _resolveDestinationLabel(folders, srv.isOnzoku);
    final trackWord = uploadedTrackCount == 1 ? 'track' : 'tracks';
    String summary;
    var isErr = false;
    var isBeets = false;

    if (_cancelled) {
      summary = 'Upload cancelled ($succeededCount of ${targets.length} completed)';
      isErr = succeededCount == 0;
    } else if (failedCount > 0 && succeededCount == 0 && skippedCount == 0) {
      summary =
          'Upload failed ($failedCount ${failedCount == 1 ? 'file' : 'files'} failed)';
      isErr = true;
    } else if (anyBeetsQueued) {
      isBeets = true;
      summary =
          'Uploaded $uploadedTrackCount $trackWord — queued for Beets auto-tagging'
          '${failedCount > 0 ? ' ($failedCount failed)' : ''}';
    } else if (succeededCount > 0) {
      summary =
          'Uploaded $uploadedTrackCount $trackWord to $destLabel — library updated'
          '${failedCount > 0 ? ' ($failedCount failed)' : ''}';
    } else if (skippedCount > 0) {
      summary =
          'Skipped $skippedCount ${skippedCount == 1 ? 'file' : 'files'}';
    } else {
      summary = 'Upload finished';
    }

    setState(() {
      _uploading = false;
      _summaryMessage = summary;
      _summaryIsError = isErr;
      _summaryIsBeets = isBeets;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final isOnzoku = srv?.isOnzoku == true;
    final isAdmin = srv?.isAdmin == true;
    final foldersAsync = ref.watch(musicFoldersProvider);
    final pendingCount = _queue
        .where(
          (i) =>
              i.status == UploadQueueStatus.pending ||
              i.status == UploadQueueStatus.error ||
              i.status == UploadQueueStatus.cancelled,
        )
        .length;

    final dialogContent = ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.upload, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isOnzoku
                          ? 'Upload & manage music'
                          : context.l10n.settingsUploadMusic,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.commonClose,
                    onPressed:
                        _uploading ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              if (isOnzoku) ...[
                const SizedBox(height: AppTokens.spaceSm),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      label: Text(context.l10n.uploadFilesTitle),
                      icon: const Icon(LucideIcons.uploadCloud, size: 15),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text(
                        isAdmin ? 'Manage uploads' : 'My upload library',
                      ),
                      icon: const Icon(LucideIcons.folderCog, size: 15),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: _uploading
                      ? null
                      : (v) => setState(() => _tab = v.first),
                ),
              ],
              const SizedBox(height: AppTokens.spaceMd),
              if (_tab == 0 || !isOnzoku) ...[
                foldersAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (folders) {
                    if (isOnzoku) {
                      // Onzoku uploads directly into the user's music library;
                      // only show the selector when multiple libraries exist.
                      if (folders.length <= 1) return const SizedBox.shrink();
                      final validIds = <String>{for (final f in folders) f.id};
                      final effectiveValue = validIds.contains(_selectedFolderId)
                          ? _selectedFolderId
                          : folders.first.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(
                            'upload-folder-$effectiveValue-${folders.length}',
                          ),
                          initialValue: effectiveValue,
                          decoration: InputDecoration(
                            labelText: context.l10n.uploadDestination,
                          ),
                          items: [
                            for (final f in folders)
                              DropdownMenuItem(value: f.id, child: Text(f.name)),
                          ],
                          onChanged: _uploading
                              ? null
                              : (v) => setState(() => _selectedFolderId = v ?? ''),
                        ),
                      );
                    }
                    final validIds = <String>{
                      '',
                      for (final f in folders) f.id,
                    };
                    final effectiveValue = validIds.contains(_selectedFolderId)
                        ? _selectedFolderId
                        : '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                          'upload-folder-$effectiveValue-${folders.length}',
                        ),
                        initialValue: effectiveValue,
                        decoration: InputDecoration(
                          labelText: context.l10n.uploadDestination,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: '',
                            child: Text(context.l10n.uploadServerDefault),
                          ),
                          for (final f in folders)
                            DropdownMenuItem(value: f.id, child: Text(f.name)),
                        ],
                        onChanged: _uploading
                            ? null
                            : (v) => setState(() => _selectedFolderId = v ?? ''),
                      ),
                    );
                  },
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _uploading ? null : _pickFiles,
                      icon: const Icon(LucideIcons.filePlus, size: 15),
                      label: Text(context.l10n.uploadAddFiles),
                    ),
                    if (_isDesktopPlatform())
                      OutlinedButton.icon(
                        onPressed: _uploading ? null : _pickFolder,
                        icon: const Icon(LucideIcons.folderPlus, size: 15),
                        label: Text(context.l10n.uploadAddFolder),
                      ),
                    if (_queue.isNotEmpty && !_uploading)
                      TextButton(
                        onPressed: () => setState(() {
                          _queue.clear();
                          _summaryMessage = null;
                        }),
                        child: Text(
                          context.l10n.downloadsClearAll,
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Flexible(
                  child: _queue.isEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.spaceLg,
                            vertical: AppTokens.spaceXl,
                          ),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            border: Border.all(color: c.line),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.uploadCloud,
                                size: 28,
                                color: c.faint,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                context.l10n.uploadNoFilesQueued,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: c.text,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Add audio tracks, archives (.zip, .tar.gz, .tar.bz2), cover art, or .lrc lyrics.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: c.dim),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          constraints: const BoxConstraints(maxHeight: 280),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            border: Border.all(color: c.line),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: _queue.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: c.line),
                            itemBuilder: (context, idx) {
                              final item = _queue[idx];
                              return _UploadQueueTile(
                                item: item,
                                canRemove:
                                    !_uploading &&
                                    item.status != UploadQueueStatus.uploading,
                                onRemove: () => setState(() {
                                  _queue.removeAt(idx);
                                }),
                              );
                            },
                          ),
                        ),
                ),
                if (_summaryMessage != null) ...[
                  const SizedBox(height: AppTokens.spaceSm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _summaryIsError
                          ? c.err.withValues(alpha: 0.14)
                          : (_summaryIsBeets
                                ? c.accent.withValues(alpha: 0.16)
                                : c.ok.withValues(alpha: 0.14)),
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(
                        color: _summaryIsError
                            ? c.err.withValues(alpha: 0.35)
                            : (_summaryIsBeets
                                  ? c.accent.withValues(alpha: 0.4)
                                  : c.ok.withValues(alpha: 0.35)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _summaryIsError
                              ? LucideIcons.circleAlert
                              : (_summaryIsBeets
                                    ? LucideIcons.sparkles
                                    : LucideIcons.circleCheck),
                          size: 15,
                          color: _summaryIsError
                              ? c.err
                              : (_summaryIsBeets ? c.accent : c.ok),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _summaryMessage!,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: c.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppTokens.spaceMd),
                Row(
                  children: [
                    if (_queue.isNotEmpty)
                      Text(
                        '${_queue.length} ${_queue.length == 1 ? 'file' : 'files'}',
                        style: TextStyle(fontSize: 12, color: c.dim),
                      ),
                    const Spacer(),
                    if (_uploading) ...[
                      OutlinedButton.icon(
                        onPressed: _cancelled ? null : _cancelUpload,
                        icon: const Icon(LucideIcons.x, size: 15),
                        label: Text(
                          _cancelled ? 'Cancelling…' : context.l10n.commonCancel,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    FilledButton.icon(
                      onPressed:
                          (_uploading || pendingCount == 0)
                              ? null
                              : _startUpload,
                      icon: const Icon(LucideIcons.uploadCloud, size: 16),
                      label: Text(
                        _uploading
                            ? 'Uploading $_doneCount/$_totalCount…'
                            : 'Upload',
                      ),
                    ),
                  ],
                ),
              ] else
                Flexible(
                  child: _ManageUploadsPane(
                    isAdmin: isAdmin,
                    actionStatus: _actionStatus,
                    browsingLibId: _browsingLibId,
                    browsingLibName: _browsingLibName,
                    loadingAlbums: _loadingAlbums,
                    browsedAlbums: _browsedAlbums,
                    onBrowse: _browseLibraryAlbums,
                    onRunAction: _runLibAction,
                  ),
                ),
            ],
          ),
        ),
          if (_isDragging)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: c.elevated.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    border: Border.all(color: c.accent, width: 1.5),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.uploadCloud,
                          size: 32,
                          color: c.accent,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.l10n.uploadDropHint,
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return PopScope(
      canPop: !_uploading,
      child: Dialog(
        backgroundColor: c.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 680),
          child: _isDesktopPlatform()
              ? DropTarget(
                  enable: !_uploading,
                  onDragEntered: (_) {
                    if (mounted && !_isDragging) {
                      setState(() => _isDragging = true);
                    }
                  },
                  onDragExited: (_) {
                    if (mounted && _isDragging) {
                      setState(() => _isDragging = false);
                    }
                  },
                  onDragDone: (details) {
                    if (mounted && _isDragging) {
                      setState(() => _isDragging = false);
                    }
                    unawaited(_handleDroppedFiles(details.files));
                  },
                  child: dialogContent,
                )
              : dialogContent,
        ),
      ),
    );
  }
}

class _UploadQueueTile extends StatelessWidget {
  const _UploadQueueTile({
    required this.item,
    required this.canRemove,
    required this.onRemove,
  });

  final UploadQueueItem item;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final folder = item.relativeFolder;
    final sizeLabel = formatUploadBytes(
      item.totalBytes > 0 ? item.totalBytes : item.sizeBytes,
    );
    final isUploading = item.status == UploadQueueStatus.uploading;
    final progress = item.progress;
    final pct = progress != null ? (progress * 100).round() : null;

    final (pillLabel, pillBg, pillFg) = switch (item.status) {
      UploadQueueStatus.pending => (
        'Pending',
        c.text.withValues(alpha: 0.08),
        c.dim,
      ),
      UploadQueueStatus.uploading => (
        item.isIngesting ? 'Ingesting…' : 'Uploading',
        c.accentDim,
        c.accent,
      ),
      UploadQueueStatus.queuedForBeets => (
        'Queued for Beets',
        c.accent.withValues(alpha: 0.16),
        c.accent,
      ),
      UploadQueueStatus.done => (
        context.l10n.commonDone,
        c.ok.withValues(alpha: 0.16),
        c.ok,
      ),
      UploadQueueStatus.skipped => (
        'Skipped',
        c.warn.withValues(alpha: 0.16),
        c.warn,
      ),
      UploadQueueStatus.error => (
        context.l10n.commonError,
        c.err.withValues(alpha: 0.16),
        c.err,
      ),
      UploadQueueStatus.cancelled => (
        'Cancelled',
        c.warn.withValues(alpha: 0.16),
        c.warn,
      ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.filename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    if (folder != null || sizeLabel.isNotEmpty)
                      Text(
                        [
                          ?folder,
                          if (sizeLabel.isNotEmpty) sizeLabel,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.dim),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  pillLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: pillFg,
                  ),
                ),
              ),
              if (canRemove) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Remove ${item.filename}',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onRemove,
                  icon: Icon(LucideIcons.x, size: 15, color: c.dim),
                ),
              ],
            ],
          ),
          if (isUploading) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      minHeight: 5,
                      value: item.isIngesting ? null : progress,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  item.isIngesting
                      ? 'Ingesting…'
                      : (pct != null ? '$pct%' : '…'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.accent,
                  ),
                ),
              ],
            ),
          ],
          if (item.statusDetail != null &&
              item.statusDetail!.isNotEmpty &&
              (item.status == UploadQueueStatus.error ||
                  item.status == UploadQueueStatus.skipped)) ...[
            const SizedBox(height: 4),
            Text(
              item.statusDetail!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: item.status == UploadQueueStatus.error ? c.err : c.warn,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ManageUploadsPane extends ConsumerWidget {
  const _ManageUploadsPane({
    required this.isAdmin,
    required this.actionStatus,
    required this.browsingLibId,
    required this.browsingLibName,
    required this.loadingAlbums,
    required this.browsedAlbums,
    required this.onBrowse,
    required this.onRunAction,
  });

  final bool isAdmin;
  final String? actionStatus;
  final int? browsingLibId;
  final String? browsingLibName;
  final bool loadingAlbums;
  final List<Album> browsedAlbums;
  final Future<void> Function(int libId, String libName) onBrowse;
  final Future<void> Function(
    String message,
    Future<void> Function(SubsonicClient client) op,
  ) onRunAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ownAsync = ref.watch(onzokuUploadLibraryProvider);
    final adminLibsAsync = isAdmin ? ref.watch(onzokuAdminLibrariesProvider) : null;

    return ListView(
      shrinkWrap: true,
      children: [
        if (actionStatus != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            margin: const EdgeInsets.only(bottom: AppTokens.spaceSm),
            decoration: BoxDecoration(
              color: actionStatus!.startsWith('Error:')
                  ? c.err.withValues(alpha: 0.14)
                  : c.accentDim,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            child: Text(
              actionStatus!,
              style: TextStyle(
                fontSize: 12,
                color: actionStatus!.startsWith('Error:') ? c.err : c.accent,
              ),
            ),
          ),
        ],
        Text(
          context.l10n.uploadYourLibrary,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: c.dim,
          ),
        ),
        const SizedBox(height: 6),
        ownAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text(
            'Could not load upload library: $e',
            style: TextStyle(color: c.err, fontSize: 12),
          ),
          data: (own) {
            if (own == null) {
              return Container(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: c.line),
                ),
                child: Text(
                  'No personal upload library created yet — upload a track to create one.',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              );
            }
            return Container(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          own.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: own.shared
                              ? c.accentDim
                              : c.text.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          own.shared
                              ? 'Public to all'
                              : context.l10n.uploadPrivate,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: own.shared ? c.accent : c.dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${own.songs} songs · ${own.accessCount}/${own.userCount} users',
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => onRunAction(
                          'Force scan started for ${own.name}',
                          (cl) => cl.forceScanOnzokuLibrary(own.id),
                        ),
                        icon: const Icon(LucideIcons.refreshCw, size: 13),
                        label: Text(context.l10n.uploadScan),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onRunAction(
                          own.shared
                              ? '${own.name} is now private'
                              : '${own.name} is now visible to all users',
                          (cl) => cl.setOnzokuUploadLibraryShared(!own.shared),
                        ),
                        icon: Icon(
                          own.shared ? LucideIcons.lock : LucideIcons.globe,
                          size: 13,
                        ),
                        label: Text(
                          own.shared ? 'Make private' : 'Make public to all',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onBrowse(own.id, own.name),
                        icon: const Icon(LucideIcons.disc3, size: 13),
                        label: Text(context.l10n.uploadBrowse),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        if (isAdmin && adminLibsAsync != null) ...[
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            "All users' upload libraries (Admin)",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.dim,
            ),
          ),
          const SizedBox(height: 6),
          adminLibsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text(
              'Could not load admin upload libraries: $e',
              style: TextStyle(color: c.err, fontSize: 12),
            ),
            data: (libs) {
              if (libs.isEmpty) {
                return Text(
                  'No per-user upload libraries found.',
                  style: TextStyle(color: c.dim, fontSize: 12),
                );
              }
              return Column(
                children: [
                  for (final lib in libs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(AppTokens.spaceSm + 4),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${lib.name} · @${lib.owner}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${lib.songs} songs · ${lib.albums} albums · ${lib.path}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.dim),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  'Scan started for ${lib.name}',
                                  (cl) => cl.forceScanOnzokuLibrary(lib.id),
                                ),
                                child: Text(context.l10n.uploadScan),
                              ),
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  '${lib.name} shared with all users',
                                  (cl) => cl.setOnzokuLibraryShared(lib.id, true),
                                ),
                                child: Text(context.l10n.uploadVisibleToAll),
                              ),
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  '${lib.name} set to private',
                                  (cl) =>
                                      cl.setOnzokuLibraryShared(lib.id, false),
                                ),
                                child: Text(context.l10n.uploadPrivate),
                              ),
                              OutlinedButton(
                                onPressed: () => onBrowse(lib.id, lib.name),
                                child: Text(context.l10n.uploadBrowse),
                              ),
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  'Removed library entry ${lib.name}',
                                  (cl) => cl.removeOnzokuLibrary(lib.id),
                                ),
                                child: Text(
                                  context.l10n.commonRemove,
                                  style: TextStyle(color: c.err),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        if (browsingLibId != null) ...[
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            'Albums in ${browsingLibName ?? 'library'}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.accent,
            ),
          ),
          const SizedBox(height: 6),
          if (loadingAlbums)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (browsedAlbums.isEmpty)
            Text(
              'No albums indexed in this library yet.',
              style: TextStyle(color: c.dim, fontSize: 12),
            )
          else
            for (final alb in browsedAlbums)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.disc3, size: 16),
                title: Text(
                  alb.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  alb.formattedArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/album/${alb.id}');
                },
              ),
        ],
      ],
    );
  }
}

class _UploadLogView extends StatelessWidget {
  const _UploadLogView({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(maxHeight: 160),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final line in lines)
            Text(
              line,
              style: TextStyle(
                fontSize: 11.5,
                color: line.startsWith('FAIL')
                    ? c.err
                    : (line.startsWith('SKIP') ? c.warn : c.text),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShareUploadDialog extends ConsumerStatefulWidget {
  const _ShareUploadDialog({
    required this.share,
    required this.kind,
    required this.shareBaseUrl,
    required this.sharePassword,
    this.httpClient,
  });

  final ShareInfo share;
  final ShareKind kind;
  final String shareBaseUrl;
  final String sharePassword;
  final http.Client? httpClient;

  @override
  ConsumerState<_ShareUploadDialog> createState() => _ShareUploadDialogState();
}

class _ShareUploadDialogState extends ConsumerState<_ShareUploadDialog> {
  String _selectedFolderId = '';
  late bool _createPlaylist = widget.kind == ShareKind.playlist;
  bool _uploading = false;
  bool _cancelled = false;
  bool _finished = false;
  int _doneCount = 0;
  http.Client? _activeDownloadClient;
  bool _ownsDownloadClient = false;
  http.Client? _activeUploadCancelClient;
  final List<String> _logLines = [];

  @override
  void dispose() {
    _cancelled = true;
    _activeUploadCancelClient?.close();
    _activeUploadCancelClient = null;
    if (_ownsDownloadClient) {
      _activeDownloadClient?.close();
    }
    _activeDownloadClient = null;
    super.dispose();
  }

  void _cancelTransfer() {
    if (!_uploading) return;
    setState(() => _cancelled = true);
    _activeUploadCancelClient?.close();
    _activeUploadCancelClient = null;
    if (_ownsDownloadClient) {
      _activeDownloadClient?.close();
    }
  }

  Future<void> _startTransfer() async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null || widget.share.entries.isEmpty) return;

    setState(() {
      _uploading = true;
      _cancelled = false;
      _finished = false;
      _doneCount = 0;
      _logLines.clear();
    });

    final folders = ref.read(musicFoldersProvider).asData?.value ?? const [];
    final validIds = <String>{for (final f in folders) f.id};
    final effectiveFolderId = validIds.contains(_selectedFolderId)
        ? _selectedFolderId
        : (folders.isNotEmpty ? folders.first.id : '');

    final ownedHttp = widget.httpClient == null;
    final downloader = widget.httpClient ?? http.Client();
    _activeDownloadClient = downloader;
    _ownsDownloadClient = ownedHttp;
    final uploadedIds = <String>[];
    var importedTrackCount = 0;
    try {
      for (final track in widget.share.entries) {
        if (_cancelled || !mounted) break;
        final streamUri = buildPublicShareStreamUri(
          widget.shareBaseUrl,
          widget.share.id,
          track.id,
          password: widget.sharePassword,
        );
        if (streamUri == null) {
          _logLines.add('FAIL ${track.title}: invalid stream URL');
          if (mounted) setState(() => _doneCount++);
          continue;
        }
        final uploadCancelClient = ownedHttp ? http.Client() : null;
        _activeUploadCancelClient = uploadCancelClient;
        try {
          final dlResp = await downloader
              .get(streamUri)
              .timeout(const Duration(minutes: 5));
          if (_cancelled || !mounted) break;
          if (dlResp.statusCode < 200 || dlResp.statusCode >= 300) {
            _logLines.add(
              'FAIL ${track.title}: download HTTP ${dlResp.statusCode}',
            );
            continue;
          }
          final filename = buildShareUploadFilename(track, dlResp.headers);
          final res = await client.uploadFile(
            filename: filename,
            bytes: dlResp.bodyBytes,
            folderId: effectiveFolderId.isEmpty ? null : effectiveFolderId,
            cancelClient: uploadCancelClient,
          );
          if (_cancelled || !mounted) break;
          for (final up in res.uploads) {
            if (up.id.isNotEmpty) uploadedIds.add(up.id);
            importedTrackCount++;
            _logLines.add(
              'OK ${up.title.isNotEmpty ? up.title : filename}',
            );
          }
          for (final sk in res.skipped) {
            _logLines.add('SKIP ${sk.name}: ${sk.reason}');
          }
          if (res.uploads.isEmpty && res.skipped.isEmpty) {
            importedTrackCount++;
            _logLines.add('OK $filename uploaded');
          }
        } on SubsonicException catch (e) {
          if (_cancelled) break;
          _logLines.add('FAIL ${track.title}: ${e.message}');
        } catch (e) {
          if (_cancelled) break;
          _logLines.add('FAIL ${track.title}: $e');
        } finally {
          uploadCancelClient?.close();
          if (uploadCancelClient != null &&
              identical(_activeUploadCancelClient, uploadCancelClient)) {
            _activeUploadCancelClient = null;
          }
          if (mounted && !_cancelled) {
            setState(() => _doneCount++);
          }
        }
      }

      if (_cancelled) {
        _logLines.add('SKIP Import cancelled');
      } else if (_createPlaylist && uploadedIds.isNotEmpty) {
        final plName = widget.share.description.trim().isNotEmpty
            ? widget.share.description.trim()
            : 'Shared Playlist';
        try {
          await client.createPlaylist(name: plName, songIds: uploadedIds);
          _logLines.add(
            'OK Saved playlist "$plName" (${uploadedIds.length} tracks)',
          );
        } catch (e) {
          _logLines.add('FAIL Playlist "$plName": $e');
        }
      }
      if (!mounted) return;
      if (importedTrackCount > 0) {
        _invalidateLibraryCaches(ref, srv.id);
        if (!_cancelled) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                'Imported $importedTrackCount ${importedTrackCount == 1 ? 'track' : 'tracks'} to ${srv.name}',
              ),
            ),
          );
        }
      }
    } finally {
      if (ownedHttp) downloader.close();
      if (identical(_activeDownloadClient, downloader)) {
        _activeDownloadClient = null;
        _ownsDownloadClient = false;
      }
      if (mounted) {
        setState(() {
          _uploading = false;
          _finished = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final foldersAsync = ref.watch(musicFoldersProvider);
    final total = widget.share.entries.length;
    final targetName = srv?.name ?? 'server';
    final shareLabel = widget.share.description.trim().isNotEmpty
        ? widget.share.description.trim()
        : (widget.kind == ShareKind.track
              ? (widget.share.entries.firstOrNull?.title ?? 'Shared items')
              : 'Shared items');

    return PopScope(
      canPop: !_uploading,
      child: Dialog(
        backgroundColor: c.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.uploadCloud, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Upload to $targetName',
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _uploading ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Transfer $total ${total == 1 ? 'track' : 'tracks'} from "$shareLabel" to your $targetName library.',
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              foldersAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
                data: (folders) {
                  if (folders.length <= 1) return const SizedBox.shrink();
                  final validIds = <String>{for (final f in folders) f.id};
                  final effectiveValue = validIds.contains(_selectedFolderId)
                      ? _selectedFolderId
                      : folders.first.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(
                        'share-folder-$effectiveValue-${folders.length}',
                      ),
                      initialValue: effectiveValue,
                      decoration: InputDecoration(
                        labelText: context.l10n.uploadDestinationFolder,
                      ),
                      items: [
                        for (final f in folders)
                          DropdownMenuItem(value: f.id, child: Text(f.name)),
                      ],
                      onChanged: _uploading
                          ? null
                          : (v) => setState(() => _selectedFolderId = v ?? ''),
                    ),
                  );
                },
              ),
              if (widget.kind == ShareKind.playlist)
                CheckboxListTile(
                  value: _createPlaylist,
                  enabled: !_uploading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    'Create playlist "${widget.share.description.trim().isNotEmpty ? widget.share.description.trim() : 'Shared Playlist'}" after upload',
                    style: const TextStyle(fontSize: 13),
                  ),
                  onChanged: (v) => setState(() => _createPlaylist = v ?? true),
                ),
              const SizedBox(height: AppTokens.spaceSm),
              if (_uploading && total > 0) ...[
                Text(
                  'Importing ${_doneCount < total ? _doneCount + 1 : total} / $total…',
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: _doneCount / total),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              if (_logLines.isNotEmpty) ...[
                _UploadLogView(lines: _logLines),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _uploading
                        ? _cancelTransfer
                        : () => Navigator.of(context).pop(),
                    child: Text(
                      _uploading
                          ? context.l10n.commonCancel
                          : (_finished
                                ? context.l10n.commonDone
                                : context.l10n.commonCancel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _uploading ? null : _startTransfer,
                    icon: const Icon(LucideIcons.uploadCloud, size: 16),
                    label: Text(
                      _uploading
                          ? 'Importing ${_doneCount < total ? _doneCount + 1 : total} / $total…'
                          : (_finished ? 'Upload again' : 'Start upload'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
