import '../api/subsonic_models.dart';
import 'local_lyrics.dart';

Future<List<StructuredLyrics>> readLocalTrackLyrics(
  String audioFilePath, {
  String? embeddedLyrics,
  String displayArtist = '',
  String displayTitle = '',
}) async {
  if (embeddedLyrics == null || embeddedLyrics.trim().isEmpty) {
    return const [];
  }
  final parsed = parseLocalLyricsText(
    embeddedLyrics,
    source: 'embedded',
    displayArtist: displayArtist,
    displayTitle: displayTitle,
  );
  return parsed == null ? const [] : <StructuredLyrics>[parsed];
}

Future<LocalRawLyrics> readLocalRawLyricsForEditor(
  String audioFilePath, {
  String? embeddedLyrics,
}) async {
  final embedded = embeddedLyrics?.trim() ?? '';
  return LocalRawLyrics(
    lrc: embedded,
    lyricsfileYaml: '',
    source: embedded.isNotEmpty ? 'embedded' : '',
    writable: false,
    sidecarPath: '',
  );
}

Future<String> saveLocalSidecarLyrics(
  String audioFilePath, {
  required String lrc,
  String lyricsfileYaml = '',
}) {
  throw UnsupportedError('Sidecar lyrics writing is not supported on Web');
}
