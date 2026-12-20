import 'package:flutter/services.dart';

import 'download_folder_service_stub.dart'
    if (dart.library.io) 'download_folder_service_io.dart' as impl;

/// Result of picking or resolving a custom offline downloads folder.
class PickedDownloadFolder {
  const PickedDownloadFolder({required this.uri, required this.label});

  /// Filesystem path on Desktop/iOS, or a SAF `content://` tree URI on Android.
  final String uri;

  /// Human-readable label shown in Settings.
  final String label;

  bool get isContentUri => uri.startsWith('content://');

  @override
  bool operator ==(Object other) =>
      other is PickedDownloadFolder && other.uri == uri && other.label == label;

  @override
  int get hashCode => Object.hash(uri, label);
}

/// Cross-platform custom Downloads folder abstraction:
/// - Desktop (Linux/Windows/macOS): `file_selector` `getDirectoryPath()` + `dart:io`
/// - Android: Storage Access Framework via `MethodChannel('kikite/storage')`
/// - iOS: `UIDocumentPickerViewController` + security-scoped bookmark via `MethodChannel('kikite/storage')`
/// - Web: unsupported no-op stub
abstract final class DownloadFolderService {
  static const MethodChannel channel = MethodChannel('kikite/storage');

  static bool get isSupported => impl.isSupported;

  static bool get usesSaf => impl.usesSaf;

  static bool isContentUri(String? path) =>
      path != null && path.startsWith('content://');

  /// Opens the platform folder picker. Returns `null` if the user cancels.
  static Future<PickedDownloadFolder?> pickFolder() => impl.pickFolder();

  /// Resolves a previously saved custom folder (e.g. re-activating an iOS
  /// security-scoped bookmark on startup or validating an Android SAF tree URI).
  static Future<PickedDownloadFolder?> resolveSavedFolder(String? savedUri) =>
      impl.resolveSavedFolder(savedUri);

  /// Clears any platform-level saved bookmark (iOS UserDefaults).
  static Future<void> clearSavedFolder() => impl.clearSavedFolder();

  /// Copies a completed temporary file into an Android SAF document tree at
  /// [relativePath] (creating intermediate directories as needed) and returns
  /// the resulting `content://` document URI.
  static Future<String> writeFileFromTemp({
    required String treeUri,
    required String relativePath,
    required String tempFilePath,
  }) => impl.writeFileFromTemp(
    treeUri: treeUri,
    relativePath: relativePath,
    tempFilePath: tempFilePath,
  );

  /// Deletes a SAF `content://` document URI.
  static Future<bool> deleteUri(String uri) => impl.deleteUri(uri);

  /// Checks whether a SAF `content://` document or tree URI exists & is readable.
  static Future<bool> existsUri(String uri) => impl.existsUri(uri);

  /// Computes total bytes stored under a SAF `content://` tree URI.
  static Future<int> getTreeSize(String treeUri) => impl.getTreeSize(treeUri);

  /// Deletes all children inside a SAF `content://` tree URI.
  static Future<bool> clearTree(String treeUri) => impl.clearTree(treeUri);

  /// Stages a SAF `content://` URI into a temporary local file readable by
  /// `dart:io` (used e.g. for local HTTP Cast relay of SAF-downloaded tracks).
  static Future<String?> copyUriToTemp(
    String uri, {
    String? fileExtension,
  }) => impl.copyUriToTemp(uri, fileExtension: fileExtension);

  /// Deletes a temporary file previously created by [copyUriToTemp].
  static Future<void> deleteTempFile(String path) => impl.deleteTempFile(path);
}
