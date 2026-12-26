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

/// Web/stub implementation: local filesystem scanning is unsupported.
Future<List<ScannedAudioFile>> listFolderAudioFiles(String folderPath) async =>
    const <ScannedAudioFile>[];

/// Web/stub implementation: local file existence check always returns false.
Future<bool> fileExistsAtPath(String path) async => false;

/// Web/stub implementation: no local cover cache directory available.
Future<String?> resolveDefaultCoverCacheDirPath() async => null;

/// Web/stub implementation: embedded cover caching is unavailable.
Future<String?> writeEmbeddedCoverToCache(
  String coverCacheDirPath,
  String coverId,
  LocalCoverArtBytes cover,
) async => null;

/// Web/stub implementation: embedded cover caching is unavailable.
Future<int> pruneUnreferencedCoverCacheFiles(
  String coverCacheDirPath,
  Set<String> referencedPaths,
) async => 0;

/// Web/stub implementation: reading arbitrary local text files is unsupported.
Future<String> readTextFileAtPath(String filePath) {
  throw UnsupportedError(
    'Reading local files is not supported on this platform: $filePath',
  );
}
