import 'local_metadata_reader.dart';

Future<LocalParsedMetadata> readLocalAudioMetadata(
  String filePath, {
  String? fallbackRelativePath,
  bool readCover = true,
}) async {
  final fallback = parseFilenameFallback(fallbackRelativePath ?? filePath);
  final suffix = fallback.suffix.isNotEmpty
      ? fallback.suffix
      : extractAudioExtension(filePath);
  return LocalParsedMetadata(
    title: fallback.title,
    artist: fallback.artist,
    albumArtist: fallback.artist,
    album: fallback.album,
    year: fallback.year,
    trackNumber: fallback.trackNumber,
    discNumber: fallback.discNumber,
    suffix: suffix,
    contentType: contentTypeForAudioExtension(suffix),
    usedFallback: true,
  );
}

Future<String?> findFolderCoverPath(String audioFilePath) async => null;
