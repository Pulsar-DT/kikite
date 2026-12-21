import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kikite/core/logging/app_logger.dart';

import 'download_folder_service.dart';

void _logFolderDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[download-folder] $message'));
  }
}

bool get isSupported => true;

bool get usesSaf => !kIsWeb && Platform.isAndroid;

bool get _isDesktop =>
    !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

PickedDownloadFolder? _parseNativeResult(Map<Object?, Object?>? raw) {
  if (raw == null) return null;
  final uri = (raw['uri'] as String?)?.trim() ?? '';
  if (uri.isEmpty) return null;
  final rawLabel = (raw['label'] as String?)?.trim() ?? '';
  return PickedDownloadFolder(
    uri: uri,
    label: rawLabel.isEmpty ? uri : rawLabel,
  );
}

Future<PickedDownloadFolder?> pickFolder() async {
  if (_isDesktop) {
    final dirPath = await getDirectoryPath(confirmButtonText: 'Choose folder');
    if (dirPath == null || dirPath.trim().isEmpty) return null;
    final cleaned = dirPath.trim();
    return PickedDownloadFolder(uri: cleaned, label: cleaned);
  }
  if (_isMobile) {
    try {
      final res = await DownloadFolderService.channel.invokeMapMethod<Object?, Object?>(
        'pickFolder',
      );
      return _parseNativeResult(res);
    } on PlatformException catch (e) {
      _logFolderDebug('pickFolder failed: ${e.code} ${e.message}');
      rethrow;
    }
  }
  return null;
}

Future<PickedDownloadFolder?> resolveSavedFolder(String? savedUri) async {
  final trimmed = savedUri?.trim() ?? '';
  if (Platform.isIOS) {
    try {
      final res = await DownloadFolderService.channel.invokeMapMethod<Object?, Object?>(
        'resolveSavedFolder',
      );
      return _parseNativeResult(res);
    } on PlatformException catch (e) {
      _logFolderDebug('resolveSavedFolder (iOS) failed: ${e.code} ${e.message}');
      return null;
    } on MissingPluginException {
      return trimmed.isEmpty
          ? null
          : PickedDownloadFolder(uri: trimmed, label: trimmed);
    }
  }
  if (trimmed.isEmpty) return null;
  if (Platform.isAndroid && trimmed.startsWith('content://')) {
    final ok = await existsUri(trimmed);
    if (!ok) return null;
    return PickedDownloadFolder(uri: trimmed, label: trimmed);
  }
  final dir = Directory(trimmed);
  if (await dir.exists()) {
    return PickedDownloadFolder(uri: trimmed, label: trimmed);
  }
  try {
    await dir.create(recursive: true);
    return PickedDownloadFolder(uri: trimmed, label: trimmed);
  } catch (e) {
    _logFolderDebug('Failed to access saved folder $trimmed: $e');
    return null;
  }
}

Future<void> clearSavedFolder() async {
  if (!Platform.isIOS) return;
  try {
    await DownloadFolderService.channel.invokeMethod<void>('clearSavedFolder');
  } on MissingPluginException {
    // Ignore in tests or platforms without native handler.
  } on PlatformException catch (e) {
    _logFolderDebug('clearSavedFolder failed: ${e.code} ${e.message}');
  }
}

Future<String> writeFileFromTemp({
  required String treeUri,
  required String relativePath,
  required String tempFilePath,
}) async {
  final result = await DownloadFolderService.channel.invokeMethod<String>(
    'writeFileFromTemp',
    <String, Object?>{
      'treeUri': treeUri,
      'relativePath': relativePath,
      'tempFilePath': tempFilePath,
    },
  );
  if (result == null || result.isEmpty) {
    throw const FileSystemException(
      'Native storage channel returned empty document URI',
    );
  }
  return result;
}

Future<bool> deleteUri(String uri) async {
  if (uri.isEmpty) return false;
  try {
    final res = await DownloadFolderService.channel.invokeMethod<bool>(
      'deleteUri',
      <String, Object?>{'uri': uri},
    );
    return res ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException catch (e) {
    _logFolderDebug('deleteUri failed for $uri: ${e.code} ${e.message}');
    return false;
  }
}

Future<bool> existsUri(String uri) async {
  if (uri.isEmpty) return false;
  try {
    final res = await DownloadFolderService.channel.invokeMethod<bool>(
      'existsUri',
      <String, Object?>{'uri': uri},
    );
    return res ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException catch (e) {
    _logFolderDebug('existsUri failed for $uri: ${e.code} ${e.message}');
    return false;
  }
}

Future<int> getTreeSize(String treeUri) async {
  if (treeUri.isEmpty) return 0;
  try {
    final res = await DownloadFolderService.channel.invokeMethod<int>(
      'getTreeSize',
      <String, Object?>{'treeUri': treeUri},
    );
    return res ?? 0;
  } on MissingPluginException {
    return 0;
  } on PlatformException catch (e) {
    _logFolderDebug('getTreeSize failed for $treeUri: ${e.code} ${e.message}');
    return 0;
  }
}

Future<bool> clearTree(String treeUri) async {
  if (treeUri.isEmpty) return false;
  try {
    final res = await DownloadFolderService.channel.invokeMethod<bool>(
      'clearTree',
      <String, Object?>{'treeUri': treeUri},
    );
    return res ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException catch (e) {
    _logFolderDebug('clearTree failed for $treeUri: ${e.code} ${e.message}');
    return false;
  }
}

Future<String?> copyUriToTemp(
  String uri, {
  String? fileExtension,
}) async {
  if (uri.isEmpty || !Platform.isAndroid) return null;
  try {
    final res = await DownloadFolderService.channel.invokeMethod<String>(
      'copyUriToTemp',
      <String, Object?>{
        'uri': uri,
        if (fileExtension != null && fileExtension.isNotEmpty)
          'fileExtension': fileExtension,
      },
    );
    if (res == null || res.trim().isEmpty) return null;
    return res.trim();
  } on MissingPluginException {
    return null;
  } on PlatformException catch (e) {
    _logFolderDebug('copyUriToTemp failed for $uri: ${e.code} ${e.message}');
    return null;
  }
}

Future<void> deleteTempFile(String path) async {
  if (path.isEmpty) return;
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

Future<List<SafFileEntry>> listFilesInTree(String treeUri) async {
  if (treeUri.isEmpty || !Platform.isAndroid) return const [];
  try {
    final rawList = await DownloadFolderService.channel
        .invokeListMethod<Object?>(
          'listFilesInTree',
          <String, Object?>{'treeUri': treeUri},
        );
    if (rawList == null || rawList.isEmpty) return const [];
    final entries = <SafFileEntry>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final uri = (item['uri'] as String?)?.trim() ?? '';
      final name = (item['name'] as String?)?.trim() ?? '';
      if (uri.isEmpty || name.isEmpty) continue;
      final relativePath = (item['relativePath'] as String?)?.trim() ?? name;
      final rawSize = item['size'];
      final size = rawSize is int
          ? rawSize
          : (rawSize is num ? rawSize.toInt() : 0);
      final rawModified = item['lastModified'];
      final lastModified = rawModified is int
          ? rawModified
          : (rawModified is num ? rawModified.toInt() : 0);
      final mimeType = (item['mimeType'] as String?)?.trim() ?? '';
      entries.add(
        SafFileEntry(
          uri: uri,
          name: name,
          relativePath: relativePath.isEmpty ? name : relativePath,
          size: size,
          lastModified: lastModified,
          mimeType: mimeType,
        ),
      );
    }
    return entries;
  } on MissingPluginException {
    return const [];
  } on PlatformException catch (e) {
    _logFolderDebug(
      'listFilesInTree failed for $treeUri: ${e.code} ${e.message}',
    );
    return const [];
  }
}
