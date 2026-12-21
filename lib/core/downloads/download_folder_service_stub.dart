import 'download_folder_service.dart';

bool get isSupported => false;

bool get usesSaf => false;

Future<PickedDownloadFolder?> pickFolder() async => null;

Future<PickedDownloadFolder?> resolveSavedFolder(String? savedUri) async =>
    null;

Future<void> clearSavedFolder() async {}

Future<String> writeFileFromTemp({
  required String treeUri,
  required String relativePath,
  required String tempFilePath,
}) {
  throw UnsupportedError('Custom download folders are not supported on Web');
}

Future<bool> deleteUri(String uri) async => false;

Future<bool> existsUri(String uri) async => false;

Future<int> getTreeSize(String treeUri) async => 0;

Future<bool> clearTree(String treeUri) async => false;

Future<String?> copyUriToTemp(
  String uri, {
  String? fileExtension,
}) async => null;

Future<void> deleteTempFile(String path) async {}

Future<List<SafFileEntry>> listFilesInTree(String treeUri) async => const [];
