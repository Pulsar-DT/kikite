import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../features/lyrics/lrc_editor_model.dart';
import '../../features/lyrics/lyrics_file_importer.dart';
import '../api/subsonic_models.dart';
import 'local_lyrics.dart';

Future<List<StructuredLyrics>> readLocalTrackLyrics(
  String audioFilePath, {
  String? embeddedLyrics,
  String displayArtist = '',
  String displayTitle = '',
}) async {
  if (audioFilePath.isNotEmpty && !audioFilePath.startsWith('content://')) {
    final basePath = p.withoutExtension(audioFilePath);

    // Priority 1: `.lyricsfile.yaml` (optionally enriched with sibling `.lrc`
    // metadata tags & unstamped lines).
    final yamlFile = File('$basePath.lyricsfile.yaml');
    if (await yamlFile.exists()) {
      final yamlText = await _readFileDecoded(yamlFile);
      if (yamlText != null && yamlText.trim().isNotEmpty) {
        LrcDocument? lrcDoc;
        final lrcFile = File('$basePath.lrc');
        if (await lrcFile.exists()) {
          final lrcText = await _readFileDecoded(lrcFile);
          if (lrcText != null && lrcText.trim().isNotEmpty) {
            lrcDoc = parseLrcDocument(lrcText);
          }
        }
        final yamlDoc = parseLyricsfileYaml(yamlText, fallbackDoc: lrcDoc);
        final effectiveDoc = lrcDoc != null
            ? mergeWordSyncIntoLrcDocument(lrcDoc, yamlDoc)
            : yamlDoc;
        final structured = lrcDocumentToStructuredLyrics(
          effectiveDoc,
          source: 'sidecar-yaml',
          displayArtist: displayArtist,
          displayTitle: displayTitle,
        );
        if (structured != null) {
          return <StructuredLyrics>[structured];
        }
      }
    }

    // Priority 2..7: `.lrc`, `.elrc`, `.srt`, `.vtt`, `.ttml`, `.txt`
    for (final suffix in localLyricsSidecarSuffixes.skip(1)) {
      final candidate = File('$basePath$suffix');
      if (!await candidate.exists()) continue;
      final text = await _readFileDecoded(candidate);
      if (text == null || text.trim().isEmpty) continue;
      final extLabel = suffix.replaceFirst(RegExp(r'^\.'), '');
      final structured = parseLocalLyricsText(
        text,
        fileName: p.basename(candidate.path),
        source: 'sidecar-$extLabel',
        displayArtist: displayArtist,
        displayTitle: displayTitle,
      );
      if (structured != null) {
        return <StructuredLyrics>[structured];
      }
    }
  }

  // Fallback: embedded lyrics tag.
  if (embeddedLyrics != null && embeddedLyrics.trim().isNotEmpty) {
    final structured = parseLocalLyricsText(
      embeddedLyrics,
      source: 'embedded',
      displayArtist: displayArtist,
      displayTitle: displayTitle,
    );
    if (structured != null) {
      return <StructuredLyrics>[structured];
    }
  }

  return const [];
}

Future<LocalRawLyrics> readLocalRawLyricsForEditor(
  String audioFilePath, {
  String? embeddedLyrics,
}) async {
  final writable =
      audioFilePath.isNotEmpty && !audioFilePath.startsWith('content://');
  if (!writable) {
    final embedded = embeddedLyrics?.trim() ?? '';
    return LocalRawLyrics(
      lrc: embedded,
      lyricsfileYaml: '',
      source: embedded.isNotEmpty ? 'embedded' : '',
      writable: false,
      sidecarPath: '',
    );
  }

  final basePath = p.withoutExtension(audioFilePath);
  final lrcPath = '$basePath.lrc';
  final yamlPath = '$basePath.lyricsfile.yaml';

  final lrcFile = File(lrcPath);
  final yamlFile = File(yamlPath);

  final lrcRaw = await lrcFile.exists() ? await _readFileDecoded(lrcFile) : null;
  final yamlRaw =
      await yamlFile.exists() ? await _readFileDecoded(yamlFile) : null;

  final hasLrc = lrcRaw != null && lrcRaw.trim().isNotEmpty;
  final hasYaml = yamlRaw != null && yamlRaw.trim().isNotEmpty;

  if (hasYaml || hasLrc) {
    final effectiveLrc = hasLrc
        ? lrcRaw
        : serializeLrcDocument(parseLyricsfileYaml(yamlRaw!));
    return LocalRawLyrics(
      lrc: effectiveLrc,
      lyricsfileYaml: hasYaml ? yamlRaw : '',
      source: hasYaml ? 'sidecar-yaml' : 'sidecar-lrc',
      writable: true,
      sidecarPath: lrcPath,
    );
  }

  // Check remaining sidecar formats (`.elrc`, `.srt`, `.vtt`, `.ttml`, `.txt`).
  for (final suffix in localLyricsSidecarSuffixes.skip(2)) {
    final candidate = File('$basePath$suffix');
    if (!await candidate.exists()) continue;
    final text = await _readFileDecoded(candidate);
    if (text == null || text.trim().isEmpty) continue;
    final imported = importLyricsFromString(
      text,
      fileName: p.basename(candidate.path),
    );
    final extLabel = suffix.replaceFirst(RegExp(r'^\.'), '');
    return LocalRawLyrics(
      lrc: serializeLrcDocument(imported.document),
      lyricsfileYaml: imported.hasWordTimestamps
          ? serializeLyricsfileYaml(imported.document)
          : '',
      source: 'sidecar-$extLabel',
      writable: true,
      sidecarPath: lrcPath,
    );
  }

  final embedded = embeddedLyrics?.trim() ?? '';
  return LocalRawLyrics(
    lrc: embedded,
    lyricsfileYaml: '',
    source: embedded.isNotEmpty ? 'embedded' : '',
    writable: true,
    sidecarPath: lrcPath,
  );
}

Future<String> saveLocalSidecarLyrics(
  String audioFilePath, {
  required String lrc,
  String lyricsfileYaml = '',
}) async {
  if (audioFilePath.isEmpty || audioFilePath.startsWith('content://')) {
    throw UnsupportedError(
      'Cannot save sidecar lyrics for non-filesystem path: $audioFilePath',
    );
  }

  final basePath = p.withoutExtension(audioFilePath);
  final lrcPath = '$basePath.lrc';
  final yamlPath = '$basePath.lyricsfile.yaml';

  await _atomicWriteUtf8(lrcPath, lrc);

  final yamlFile = File(yamlPath);
  if (lyricsfileYaml.trim().isNotEmpty) {
    await _atomicWriteUtf8(yamlPath, lyricsfileYaml);
  } else if (await yamlFile.exists()) {
    await yamlFile.delete();
  }

  return lrcPath;
}

Future<String?> _readFileDecoded(File file) async {
  try {
    final bytes = await file.readAsBytes();
    return decodeLyricsBytes(bytes);
  } catch (_) {
    return null;
  }
}

Future<void> _atomicWriteUtf8(String targetPath, String content) async {
  final targetFile = File(targetPath);
  final parent = targetFile.parent;
  if (!await parent.exists()) {
    await parent.create(recursive: true);
  }

  final stamp = DateTime.now().microsecondsSinceEpoch;
  final tmpFile = File('$targetPath.tmp.$stamp');
  try {
    await tmpFile.writeAsBytes(utf8.encode(content), flush: true);
    await tmpFile.rename(targetPath);
  } catch (_) {
    try {
      if (await tmpFile.exists()) {
        await tmpFile.delete();
      }
    } catch (_) {}
    rethrow;
  }
}
