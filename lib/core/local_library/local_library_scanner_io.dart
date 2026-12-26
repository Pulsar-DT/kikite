import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../downloads/download_folder_service.dart';
import 'local_metadata_reader.dart';

/// Descriptor for an audio file discovered during a local folder scan.
class ScannedAudioFile {
  const ScannedAudioFile({
    required this.filePath,
    required this.relativePath,
    required this.fileSize,
    required this.modifiedAtMs,
    this.isSaf = false,
    this.safMimeType = '',
  });

  final String filePath;
  final String relativePath;
  final int fileSize;
  final int modifiedAtMs;
  final bool isSaf;
  final String safMimeType;
}

/// Recursively lists supported audio files inside [folderPath], supporting
/// both standard filesystem directories and Android SAF `content://` tree URIs.
///
/// Hidden dot-folders and dot-files are skipped, and symlinks are not followed.
Future<List<ScannedAudioFile>> listFolderAudioFiles(String folderPath) async {
  final trimmed = folderPath.trim();
  if (trimmed.isEmpty) return const <ScannedAudioFile>[];

  if (DownloadFolderService.isContentUri(trimmed)) {
    final entries = await DownloadFolderService.listFilesInTree(trimmed);
    final results = <ScannedAudioFile>[];
    for (final entry in entries) {
      final candidateName =
          entry.name.isNotEmpty ? entry.name : entry.relativePath;
      if (candidateName.startsWith('.')) continue;
      if (!isSupportedLocalAudioExtension(candidateName)) continue;
      results.add(
        ScannedAudioFile(
          filePath: entry.uri,
          relativePath: entry.relativePath.replaceAll('\\', '/'),
          fileSize: entry.size,
          modifiedAtMs: entry.lastModified,
          isSaf: true,
          safMimeType: entry.mimeType,
        ),
      );
    }
    return results;
  }

  final rootDir = Directory(trimmed);
  if (!await rootDir.exists()) {
    throw FileSystemException('Local folder does not exist', trimmed);
  }

  final results = <ScannedAudioFile>[];
  final pendingDirs = <Directory>[rootDir];

  while (pendingDirs.isNotEmpty) {
    final current = pendingDirs.removeLast();
    List<FileSystemEntity> children;
    try {
      children = await current.list(recursive: false, followLinks: false).toList();
    } catch (_) {
      // Skip unreadable subdirectories without aborting the rest of the scan.
      continue;
    }

    for (final entity in children) {
      final base = p.basename(entity.path);
      if (base.isEmpty || base.startsWith('.')) continue;

      if (entity is Directory) {
        pendingDirs.add(entity);
      } else if (entity is File) {
        if (!isSupportedLocalAudioExtension(base)) continue;
        try {
          final stat = await entity.stat();
          final rel = p.relative(entity.path, from: trimmed).replaceAll('\\', '/');
          results.add(
            ScannedAudioFile(
              filePath: entity.path,
              relativePath: rel,
              fileSize: stat.size,
              modifiedAtMs: stat.modified.millisecondsSinceEpoch,
            ),
          );
        } catch (_) {
          // Skip files that vanish or fail stat mid-scan.
        }
      }
    }
  }

  results.sort((a, b) => a.relativePath.compareTo(b.relativePath));
  return results;
}

/// Returns `true` if [path] exists on disk or as an accessible SAF URI.
Future<bool> fileExistsAtPath(String path) async {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return false;
  if (DownloadFolderService.isContentUri(trimmed)) {
    return DownloadFolderService.existsUri(trimmed);
  }
  try {
    return await File(trimmed).exists();
  } catch (_) {
    return false;
  }
}

/// Resolves the default application-support directory used to cache extracted
/// embedded cover art images.
Future<String?> resolveDefaultCoverCacheDirPath() async {
  try {
    final supportDir = await getApplicationSupportDirectory();
    return p.join(supportDir.path, 'local_cover_cache');
  } catch (_) {
    return null;
  }
}

/// Writes embedded cover art [cover] into `<coverCacheDirPath>/<coverId>.<ext>`
/// if not already present on disk, deduplicating identical covers across tracks.
Future<String?> writeEmbeddedCoverToCache(
  String coverCacheDirPath,
  String coverId,
  LocalCoverArtBytes cover,
) async {
  if (coverCacheDirPath.trim().isEmpty || coverId.isEmpty || cover.isEmpty) {
    return null;
  }

  final ext = switch (cover.mimeType.trim().toLowerCase()) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    'image/gif' => 'gif',
    _ => 'jpg',
  };

  try {
    final cacheDir = Directory(coverCacheDirPath);
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final targetPath = p.join(cacheDir.path, '$coverId.$ext');
    final targetFile = File(targetPath);
    if (await targetFile.exists()) {
      return targetPath;
    }

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final tmpFile = File('$targetPath.tmp.$stamp');
    try {
      await tmpFile.writeAsBytes(cover.bytes, flush: true);
      await tmpFile.rename(targetPath);
    } catch (_) {
      try {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      } catch (_) {}
      // If a concurrent write already landed the file, treat it as success.
      if (await targetFile.exists()) {
        return targetPath;
      }
      rethrow;
    }
    return targetPath;
  } catch (_) {
    return null;
  }
}

/// Deletes files in [coverCacheDirPath] that are not in [referencedPaths].
/// Returns the number of deleted files.
Future<int> pruneUnreferencedCoverCacheFiles(
  String coverCacheDirPath,
  Set<String> referencedPaths,
) async {
  if (coverCacheDirPath.trim().isEmpty) return 0;
  final cacheDir = Directory(coverCacheDirPath);
  if (!await cacheDir.exists()) return 0;
  final normalizedRefs = <String>{
    for (final path in referencedPaths)
      if (path.trim().isNotEmpty) p.normalize(path),
  };
  var deleted = 0;
  try {
    await for (final entity in cacheDir.list(
      recursive: false,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      if (normalizedRefs.contains(p.normalize(entity.path))) continue;
      try {
        await entity.delete();
        deleted++;
      } catch (_) {}
    }
  } catch (_) {}
  return deleted;
}

/// Reads a UTF-8 (with Latin-1 fallback) text file from [filePath].
Future<String> readTextFileAtPath(String filePath) async {
  final file = File(filePath);
  final bytes = await file.readAsBytes();
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}
