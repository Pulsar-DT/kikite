import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const String kAppDatabaseFileName = 'kikite_db.sqlite';
const List<String> _kSqliteSidecarSuffixes = <String>[
  '-wal',
  '-shm',
  '-journal',
];

/// Resolves the native database directory for `kikite_db.sqlite`.
///
/// On Linux, uses [getApplicationSupportDirectory] (`$XDG_DATA_HOME` /
/// `~/.local/share`) instead of [getApplicationDocumentsDirectory] so minimal
/// systems without `xdg-user-dirs` can always create the database and
/// `kikite_db.sqlite` stays out of `~/Documents`.
///
/// When migrating an existing Linux installation, any `kikite_db.sqlite` (and
/// SQLite `-wal`/`-shm`/`-journal` sidecars) found in the legacy documents
/// directory is transparently moved into the support directory on first run.
Future<Directory> resolveAppDatabaseDirectory({
  bool? isLinuxOverride,
  Future<Directory> Function()? getSupportDirectory,
  Future<Directory> Function()? getDocumentsDirectory,
}) async {
  final isLinux = isLinuxOverride ?? Platform.isLinux;
  final fetchDocs = getDocumentsDirectory ?? getApplicationDocumentsDirectory;
  if (!isLinux) {
    return fetchDocs();
  }

  final fetchSupport = getSupportDirectory ?? getApplicationSupportDirectory;
  final targetDir = await fetchSupport();
  if (!targetDir.existsSync()) {
    await targetDir.create(recursive: true);
  }

  final targetDb = File(p.join(targetDir.path, kAppDatabaseFileName));
  if (targetDb.existsSync()) {
    return targetDir;
  }

  Directory legacyDir;
  try {
    legacyDir = await fetchDocs();
  } catch (_) {
    // Expected on minimal Linux systems without `xdg-user-dirs` installed.
    return targetDir;
  }

  if (p.equals(p.normalize(legacyDir.path), p.normalize(targetDir.path))) {
    return targetDir;
  }

  final legacyDb = File(p.join(legacyDir.path, kAppDatabaseFileName));
  if (!legacyDb.existsSync()) {
    return targetDir;
  }

  final migrated = await _migrateLegacyDatabaseFiles(
    legacyDir: legacyDir,
    targetDir: targetDir,
  );
  if (!migrated && legacyDb.existsSync() && !targetDb.existsSync()) {
    return legacyDir;
  }
  return targetDir;
}

Future<bool> _migrateLegacyDatabaseFiles({
  required Directory legacyDir,
  required Directory targetDir,
}) async {
  final fileNames = <String>[
    kAppDatabaseFileName,
    for (final suffix in _kSqliteSidecarSuffixes)
      '$kAppDatabaseFileName$suffix',
  ];

  final existingNames = <String>[
    for (final name in fileNames)
      if (File(p.join(legacyDir.path, name)).existsSync()) name,
  ];
  if (existingNames.isEmpty) return false;

  // Fast path: try atomic same-filesystem renames.
  final moved = <String>[];
  var renameFailed = false;
  for (final name in existingNames) {
    final src = File(p.join(legacyDir.path, name));
    final dst = File(p.join(targetDir.path, name));
    try {
      await src.rename(dst.path);
      moved.add(name);
    } on FileSystemException {
      renameFailed = true;
      break;
    }
  }

  if (!renameFailed) {
    return true;
  }

  // Roll back any partial same-FS rename before trying copy+rename fallback
  // (e.g. when ~/Documents and ~/.local/share live on different mounts).
  for (final name in moved.reversed) {
    final src = File(p.join(targetDir.path, name));
    final dst = File(p.join(legacyDir.path, name));
    try {
      if (src.existsSync() && !dst.existsSync()) {
        await src.rename(dst.path);
      }
    } catch (_) {}
  }

  final staged = <String>[];
  try {
    for (final name in existingNames) {
      final src = File(p.join(legacyDir.path, name));
      final tmpDst = File(p.join(targetDir.path, '$name.migrating'));
      await src.copy(tmpDst.path);
      staged.add(name);
    }
    for (final name in staged) {
      final tmpDst = File(p.join(targetDir.path, '$name.migrating'));
      final finalDst = File(p.join(targetDir.path, name));
      await tmpDst.rename(finalDst.path);
    }
  } catch (e) {
    debugPrint('[db] legacy Linux database migration failed: $e');
    for (final name in staged) {
      final tmpDst = File(p.join(targetDir.path, '$name.migrating'));
      try {
        if (tmpDst.existsSync()) {
          await tmpDst.delete();
        }
      } catch (_) {}
    }
    return false;
  }

  for (final name in existingNames) {
    final src = File(p.join(legacyDir.path, name));
    try {
      if (src.existsSync()) {
        await src.delete();
      }
    } catch (_) {}
  }
  return true;
}
