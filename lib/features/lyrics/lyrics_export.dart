import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lrc_editor_model.dart';

/// Structured track metadata + serialized lyrics produced by the Lyrics Editor
/// for file export, clipboard copy, or any optional external lyrics publisher.
@immutable
class LyricsExportPayload {
  const LyricsExportPayload({
    required this.trackId,
    required this.trackTitle,
    required this.artistName,
    required this.albumName,
    required this.durationSeconds,
    required this.plainLyrics,
    required this.syncedLyrics,
    required this.taggedLrc,
    required this.lyricsfileYaml,
    required this.hasLineSync,
    required this.hasWordSync,
  });

  final String trackId;
  final String trackTitle;
  final String artistName;
  final String albumName;
  final int durationSeconds;

  /// Plain lyrics text with timestamps and metadata tags removed.
  final String plainLyrics;

  /// Line-synced `[mm:ss.xx] text` lines without metadata headers (empty if unsynced).
  final String syncedLyrics;

  /// Complete `.lrc` file including `[ti:]`, `[ar:]`, `[al:]`, `[length:]` tags.
  final String taggedLrc;

  /// Onzoku `.lyricsfile.yaml` payload when word timestamps exist, otherwise empty.
  final String lyricsfileYaml;

  final bool hasLineSync;
  final bool hasWordSync;

  /// Standard JSON representation of the track metadata and lyric variants.
  Map<String, dynamic> toStandardJson() => {
    'trackName': trackTitle,
    'artistName': artistName,
    'albumName': albumName,
    'duration': durationSeconds,
    'plainLyrics': plainLyrics,
    'syncedLyrics': syncedLyrics,
  };
}

/// Optional hook for an external lyrics publisher registered by another module.
///
/// Return a human-readable status message on completion, or `null` for default
/// confirmation. Throw to surface an error message in the editor snackbar.
typedef ExternalLyricsPublisher = Future<String?> Function(
  LyricsExportPayload payload,
);

/// Descriptor for an optional external lyrics publisher shown in the editor's
/// Export / Share menu when provided via [externalLyricsPublisherProvider].
@immutable
class ExternalLyricsPublisherConfig {
  const ExternalLyricsPublisherConfig({
    required this.label,
    required this.publish,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final ExternalLyricsPublisher publish;
}

/// Optional extension point for registering an external lyrics publisher.
///
/// Defaults to `null` (export and copy actions only).
final externalLyricsPublisherProvider =
    Provider<ExternalLyricsPublisherConfig?>((ref) => null);

/// Builds a [LyricsExportPayload] from the current editor [doc] and track metadata.
LyricsExportPayload buildLyricsExportPayload({
  required LrcDocument doc,
  required String trackId,
  String trackTitle = '',
  String artistName = '',
  String albumName = '',
  int durationSeconds = 0,
}) {
  final plainLines = <String>[];
  final syncedLines = <String>[];

  for (final line in doc.lines) {
    final cleanText = line.text.trim();
    if (cleanText.isNotEmpty) {
      plainLines.add(cleanText);
    }
    if (line.timeMs != null) {
      final ts = formatLrcTimestamp(line.timeMs!);
      syncedLines.add(cleanText.isEmpty ? ts : '$ts $cleanText');
    }
  }

  final mergedMeta = <LrcMetaTag>[];
  final existingKeys = <String>{};
  for (final tag in doc.metaTags) {
    final k = tag.key.trim().toLowerCase();
    if (k.isEmpty) continue;
    existingKeys.add(k);
    mergedMeta.add(tag);
  }
  if (!existingKeys.contains('ti') && trackTitle.trim().isNotEmpty) {
    mergedMeta.insert(0, LrcMetaTag(key: 'ti', value: trackTitle.trim()));
  }
  if (!existingKeys.contains('ar') && artistName.trim().isNotEmpty) {
    mergedMeta.insert(0, LrcMetaTag(key: 'ar', value: artistName.trim()));
  }
  if (!existingKeys.contains('al') && albumName.trim().isNotEmpty) {
    mergedMeta.add(LrcMetaTag(key: 'al', value: albumName.trim()));
  }
  if (!existingKeys.contains('length') && durationSeconds > 0) {
    final mins = (durationSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (durationSeconds % 60).toString().padLeft(2, '0');
    mergedMeta.add(LrcMetaTag(key: 'length', value: '$mins:$secs'));
  }

  final taggedDoc = doc.copyWith(metaTags: mergedMeta);
  final taggedLrc = serializeLrcDocument(taggedDoc);
  final hasLineSync = syncedLines.isNotEmpty;
  final hasWordSync = doc.hasWordTimestamps;
  final yaml = hasWordSync ? serializeLyricsfileYaml(doc) : '';

  return LyricsExportPayload(
    trackId: trackId,
    trackTitle: trackTitle.trim(),
    artistName: artistName.trim(),
    albumName: albumName.trim(),
    durationSeconds: durationSeconds < 0 ? 0 : durationSeconds,
    plainLyrics: plainLines.join('\n'),
    syncedLyrics: syncedLines.join('\n'),
    taggedLrc: taggedLrc,
    lyricsfileYaml: yaml,
    hasLineSync: hasLineSync,
    hasWordSync: hasWordSync,
  );
}

/// Builds a filesystem-safe suggested filename such as `Artist - Title.lrc`.
String suggestedLyricsFileName({
  required String artistName,
  required String trackTitle,
  required String extension,
}) {
  String clean(String s) => s
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final a = clean(artistName);
  final t = clean(trackTitle);
  final base = switch ((a.isNotEmpty, t.isNotEmpty)) {
    (true, true) => '$a - $t',
    (false, true) => t,
    (true, false) => a,
    (false, false) => 'lyrics',
  };
  final ext = extension.startsWith('.') ? extension.substring(1) : extension;
  return '$base.$ext';
}
