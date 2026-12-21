import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../api/subsonic_models.dart';
import 'local_metadata_reader_stub.dart'
    if (dart.library.io) 'local_metadata_reader_io.dart'
    as impl;

/// Lowercase audio file extensions (without leading dot) recognized by the
/// local folder scanner and metadata reader.
const Set<String> supportedLocalAudioExtensions = <String>{
  'mp3',
  'flac',
  'm4a',
  'mp4',
  'aac',
  'ogg',
  'oga',
  'opus',
  'wav',
  'aif',
  'aiff',
  'aifc',
  'ape',
  'wv',
  'wma',
  'webm',
  'mka',
  'alac',
  'caf',
  'dsf',
  'dff',
};

/// Prioritized base filenames (case-insensitive) searched when looking for
/// folder-level cover artwork next to an audio file.
const List<String> folderCoverBaseNames = <String>[
  'cover',
  'folder',
  'front',
  'album',
  'artwork',
  'albumart',
];

/// Prioritized image extensions (case-insensitive) accepted for folder artwork.
const List<String> folderCoverExtensions = <String>[
  'jpg',
  'jpeg',
  'png',
  'webp',
];

/// Embedded cover artwork bytes paired with their detected MIME type.
@immutable
class LocalCoverArtBytes {
  const LocalCoverArtBytes({
    required this.bytes,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String mimeType;

  bool get isEmpty => bytes.isEmpty;
  bool get isNotEmpty => bytes.isNotEmpty;
}

/// Metadata derived purely from a file's path, parent directories, and name.
@immutable
class FilenameFallbackMetadata {
  const FilenameFallbackMetadata({
    required this.title,
    this.artist = '',
    this.album = '',
    this.trackNumber = 0,
    this.discNumber = 0,
    this.year = 0,
    this.suffix = '',
  });

  final String title;
  final String artist;
  final String album;
  final int trackNumber;
  final int discNumber;
  final int year;
  final String suffix;
}

/// Normalized metadata extracted from a local audio file.
@immutable
class LocalParsedMetadata {
  const LocalParsedMetadata({
    required this.title,
    this.artist = '',
    this.albumArtist = '',
    this.album = '',
    this.genre = '',
    this.year = 0,
    this.trackNumber = 0,
    this.discNumber = 0,
    this.durationSec = 0,
    this.bitRate = 0,
    this.sampleRate,
    this.suffix = '',
    this.contentType = '',
    this.embeddedLyrics,
    this.replayGain = const ReplayGainInfo(),
    this.coverBytes,
    this.trackTotal,
    this.discTotal,
    this.usedFallback = false,
  });

  final String title;
  final String artist;
  final String albumArtist;
  final String album;
  final String genre;
  final int year;
  final int trackNumber;
  final int discNumber;
  final int durationSec;

  /// Bitrate normalized to kbps.
  final int bitRate;

  /// Sample rate in Hz when known.
  final int? sampleRate;

  /// Lowercase file extension without leading dot (e.g. `flac`, `mp3`).
  final String suffix;

  /// MIME type corresponding to [suffix] (e.g. `audio/flac`).
  final String contentType;

  final String? embeddedLyrics;
  final ReplayGainInfo replayGain;
  final LocalCoverArtBytes? coverBytes;
  final int? trackTotal;
  final int? discTotal;

  /// Whether container tag parsing failed or was skipped and only path/filename
  /// fallback metadata was returned.
  final bool usedFallback;

  bool get hasCover => coverBytes != null && coverBytes!.isNotEmpty;
}

/// Reads metadata, ReplayGain tags, embedded lyrics, and optional embedded
/// cover artwork from [filePath].
///
/// Never throws on corrupted or unsupported files: falls back gracefully to
/// metadata inferred from [fallbackRelativePath] (or [filePath]).
Future<LocalParsedMetadata> readLocalAudioMetadata(
  String filePath, {
  String? fallbackRelativePath,
  bool readCover = true,
}) => impl.readLocalAudioMetadata(
  filePath,
  fallbackRelativePath: fallbackRelativePath,
  readCover: readCover,
);

/// Searches the parent directory of [audioFilePath] for common album cover
/// image files (`cover`, `folder`, `front`, `album`, `artwork`, `albumart`
/// with `.jpg`/`.jpeg`/`.png`/`.webp`, case-insensitively).
Future<String?> findFolderCoverPath(String audioFilePath) =>
    impl.findFolderCoverPath(audioFilePath);

/// Returns `true` if [pathOrExtension] has a supported local audio extension.
bool isSupportedLocalAudioExtension(String pathOrExtension) {
  final ext = extractAudioExtension(pathOrExtension);
  return ext.isNotEmpty && supportedLocalAudioExtensions.contains(ext);
}

/// Extracts the lowercase extension (without leading dot) from a path or bare
/// extension string.
String extractAudioExtension(String pathOrExtension) {
  final trimmed = pathOrExtension.trim();
  if (trimmed.isEmpty) return '';
  final normalized = trimmed.replaceAll('\\', '/');
  final slashIdx = normalized.lastIndexOf('/');
  final base = slashIdx >= 0 ? normalized.substring(slashIdx + 1) : normalized;
  final dotIdx = base.lastIndexOf('.');
  if (dotIdx < 0) {
    // Allow callers to pass bare extensions like `'flac'`.
    if (slashIdx < 0 && !base.contains(' ')) {
      return base.toLowerCase();
    }
    return '';
  }
  if (dotIdx == base.length - 1) return '';
  return base.substring(dotIdx + 1).toLowerCase();
}

/// Returns the MIME content type for a lowercase audio file extension.
String contentTypeForAudioExtension(String extension) {
  return switch (extension.trim().toLowerCase().replaceFirst(RegExp(r'^\.'), '')) {
    'mp3' => 'audio/mpeg',
    'flac' => 'audio/flac',
    'm4a' || 'mp4' || 'alac' => 'audio/mp4',
    'aac' => 'audio/aac',
    'ogg' || 'oga' => 'audio/ogg',
    'opus' => 'audio/opus',
    'wav' => 'audio/wav',
    'aif' || 'aiff' || 'aifc' => 'audio/aiff',
    'ape' => 'audio/x-ape',
    'wv' => 'audio/x-wavpack',
    'wma' => 'audio/x-ms-wma',
    'webm' || 'mka' => 'audio/webm',
    'caf' => 'audio/x-caf',
    'dsf' || 'dff' => 'audio/dsd',
    _ => 'audio/octet-stream',
  };
}

/// Normalizes a bitrate value reported by metadata parsers into kbps.
///
/// `audio_metadata_reader` reports bits-per-second on several formats
/// (e.g. `320000`, `1411200`), while some tags report kbps directly.
int normalizeBitrateToKbps(int? rawBitrate) {
  if (rawBitrate == null || rawBitrate <= 0) return 0;
  if (rawBitrate > 10000) {
    return (rawBitrate / 1000).round();
  }
  return rawBitrate;
}

/// Detects an image MIME type from magic bytes, falling back to
/// [fallbackMimeType] or `image/jpeg`.
String sniffImageMimeType(Uint8List bytes, {String? fallbackMimeType}) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return 'image/gif';
  }
  final clean = fallbackMimeType?.trim().toLowerCase() ?? '';
  if (clean.startsWith('image/')) {
    return clean == 'image/jpg' ? 'image/jpeg' : clean;
  }
  return 'image/jpeg';
}

final RegExp _replayGainDbRe = RegExp(
  r'^\s*([+-]?\d+(?:[.,]\d+)?)\s*(?:db)?\s*$',
  caseSensitive: false,
);

/// Parses a ReplayGain dB string such as `"-6.52 dB"`, `"+1.25 dB"`, or `"-7.0"`.
///
/// Returns `null` when [raw] is empty, malformed, or out of a sane dB range.
double? parseReplayGainDb(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll('\u0000', '').trim();
  if (cleaned.isEmpty) return null;
  final match = _replayGainDbRe.firstMatch(cleaned);
  if (match == null) return null;
  final numStr = match.group(1)!.replaceAll(',', '.');
  final parsed = double.tryParse(numStr);
  if (parsed == null || !parsed.isFinite) return null;
  if (parsed < -100.0 || parsed > 100.0) return null;
  return parsed;
}

/// Parses a ReplayGain linear peak value (e.g. `"0.988525"`).
double? parseReplayGainPeak(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll('\u0000', '').trim().replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  final parsed = double.tryParse(cleaned);
  if (parsed == null || !parsed.isFinite || parsed < 0.0 || parsed > 10.0) {
    return null;
  }
  return parsed;
}

/// Parses an RFC 7845 Opus `R128_TRACK_GAIN` / `R128_ALBUM_GAIN` Q7.8 integer
/// string into ReplayGain-equivalent dB using `val / 256.0 + 5.0` (converting
/// the -23 LUFS R128 reference to the -18 LUFS ReplayGain reference).
double? parseR128GainDb(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll('\u0000', '').trim();
  if (cleaned.isEmpty) return null;
  final q78 = int.tryParse(cleaned);
  if (q78 == null || q78 < -32768 || q78 > 32767) return null;
  return (q78 / 256.0) + 5.0;
}

/// Extracts a [ReplayGainInfo] from an arbitrary key/value tag map (such as
/// Vorbis `unknowns`, ID3v2 TXXX `customMetadata`, APE `unknowns`, or MP4
/// freeform `----` atoms), matching keys case-insensitively.
ReplayGainInfo extractReplayGainFromKeyValues(
  Map<String, String> tags, {
  double? trackGain,
  double? albumGain,
  double? trackPeak,
  double? albumPeak,
}) {
  var rgTrackGain = trackGain;
  var rgAlbumGain = albumGain;
  var rgTrackPeak = trackPeak;
  var rgAlbumPeak = albumPeak;
  double? r128TrackGain;
  double? r128AlbumGain;

  for (final entry in tags.entries) {
    final key = entry.key
        .replaceAll('\u0000', '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s-]+'), '_');
    final val = entry.value;
    switch (key) {
      case 'replaygain_track_gain':
        rgTrackGain ??= parseReplayGainDb(val);
      case 'replaygain_album_gain':
        rgAlbumGain ??= parseReplayGainDb(val);
      case 'replaygain_track_peak':
        rgTrackPeak ??= parseReplayGainPeak(val);
      case 'replaygain_album_peak':
        rgAlbumPeak ??= parseReplayGainPeak(val);
      case 'r128_track_gain':
        r128TrackGain ??= parseR128GainDb(val);
      case 'r128_album_gain':
        r128AlbumGain ??= parseR128GainDb(val);
    }
  }

  return ReplayGainInfo(
    trackGain: rgTrackGain ?? r128TrackGain,
    albumGain: rgAlbumGain ?? r128AlbumGain,
    trackPeak: rgTrackPeak,
    albumPeak: rgAlbumPeak,
  );
}

const Set<String> _genericFolderNames = <String>{
  'music',
  'audio',
  'songs',
  'tracks',
  'downloads',
  'download',
  'library',
  'media',
  'storage',
  'emulated',
  '0',
  'sdcard',
  'external',
  'home',
  'users',
  'user',
  'mnt',
  'volumes',
  'var',
  'tmp',
  'temp',
  'documents',
  'desktop',
  'shared',
  'public',
  'local',
  'files',
};

const Set<String> _compilationFolderNames = <String>{
  'various artists',
  'various',
  'va',
  'compilations',
  'compilation',
  'soundtracks',
  'soundtrack',
  'ost',
};

final RegExp _discFolderRe = RegExp(
  r'^(?:cd|disc|disk|d)\s*0*(\d{1,2})(?:\b.*)?$',
  caseSensitive: false,
);
final RegExp _discTrackPrefixRe = RegExp(
  r'^0*(\d{1,2})\s*[-]\s*0*(\d{1,3})(?:\s*[-._)]\s*|\s+)(.+)$',
);
final RegExp _trackSepPrefixRe = RegExp(
  r'^0*(\d{1,3})\s*(?:-\s+|\.\s*|\)\s+|_\s*)(.+)$',
);
final RegExp _trackTwoDigitSpaceRe = RegExp(r'^(\d{2})\s+(.+)$');
final RegExp _leadingYearFolderRe = RegExp(
  r'^(?:\[(\d{4})\]|\((\d{4})\)|(\d{4})\s*-\s*)\s*(.+)$',
);
final RegExp _trailingYearFolderRe = RegExp(
  r'^(.+?)\s*(?:\[(\d{4})\]|\((\d{4})\))$',
);
final RegExp _driveSegmentRe = RegExp(r'^[A-Za-z]:$');

/// Infers fallback track metadata (title, artist, album, track/disc number,
/// year, suffix) from an audio file's path and filename.
///
/// Handles common layouts such as:
/// - `01 - Song.flac`
/// - `Artist/Album/02. Track.mp3`
/// - `Artist/(2021) Album/CD 2/2-05 - Song Title.m4a`
/// - `Artist - Album/01 Song.ogg`
FilenameFallbackMetadata parseFilenameFallback(String filePath) {
  var normalized = filePath.trim();
  if (normalized.toLowerCase().startsWith('file://')) {
    final uri = Uri.tryParse(normalized);
    if (uri != null && uri.scheme.toLowerCase() == 'file') {
      normalized = Uri.decodeComponent(uri.path);
    }
  }
  normalized = normalized.replaceAll('\\', '/');

  final segments = normalized
      .split('/')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  if (segments.isEmpty) {
    return const FilenameFallbackMetadata(title: 'Unknown Track');
  }

  final fileName = segments.last;
  final suffix = extractAudioExtension(fileName);
  final rawStem = suffix.isNotEmpty &&
          fileName.length > suffix.length + 1 &&
          fileName.toLowerCase().endsWith('.$suffix')
      ? fileName.substring(0, fileName.length - suffix.length - 1)
      : p.posix.basenameWithoutExtension(fileName);

  // Collect parent directory segments from immediate parent outward.
  final parentDirs = segments.length > 1
      ? segments.sublist(0, segments.length - 1).reversed.toList()
      : <String>[];

  var discNumber = 0;
  var dirIdx = 0;

  // Check if immediate parent is a disc folder (e.g. "CD 1", "Disc 2").
  if (dirIdx < parentDirs.length) {
    final discMatch = _discFolderRe.firstMatch(parentDirs[dirIdx]);
    if (discMatch != null) {
      discNumber = int.tryParse(discMatch.group(1)!) ?? 0;
      dirIdx++;
    }
  }

  String album = '';
  String artist = '';
  int year = 0;

  bool isUsableFolder(String folder) {
    if (folder.isEmpty) return false;
    if (_driveSegmentRe.hasMatch(folder)) return false;
    if (folder.startsWith('.')) return false;
    return !_genericFolderNames.contains(folder.toLowerCase());
  }

  if (dirIdx < parentDirs.length && isUsableFolder(parentDirs[dirIdx])) {
    album = parentDirs[dirIdx];
    dirIdx++;
  }
  if (dirIdx < parentDirs.length && isUsableFolder(parentDirs[dirIdx])) {
    artist = parentDirs[dirIdx];
  }

  // Extract optional year from album folder name (e.g. "(2021) Album" or
  // "Album [2021]" or "2021 - Album").
  if (album.isNotEmpty) {
    final leadYear = _leadingYearFolderRe.firstMatch(album);
    if (leadYear != null) {
      final y = int.tryParse(
        leadYear.group(1) ?? leadYear.group(2) ?? leadYear.group(3) ?? '',
      );
      final rest = leadYear.group(4)?.trim() ?? '';
      if (y != null && y >= 1900 && y <= 2100 && rest.isNotEmpty) {
        year = y;
        album = rest;
      }
    } else {
      final trailYear = _trailingYearFolderRe.firstMatch(album);
      if (trailYear != null) {
        final y = int.tryParse(trailYear.group(2) ?? trailYear.group(3) ?? '');
        final rest = trailYear.group(1)?.trim() ?? '';
        if (y != null && y >= 1900 && y <= 2100 && rest.isNotEmpty) {
          year = y;
          album = rest;
        }
      }
    }
  }

  // If album folder is "Artist - Album" and no grandparent artist exists, split.
  if (artist.isEmpty && album.contains(' - ')) {
    final idx = album.indexOf(' - ');
    final left = album.substring(0, idx).trim();
    final right = album.substring(idx + 3).trim();
    if (left.isNotEmpty && right.isNotEmpty) {
      artist = left;
      album = right;
    }
  }

  // Parse track/disc number and title from filename stem.
  var stem = rawStem.trim();
  var trackNumber = 0;

  final discTrackMatch = _discTrackPrefixRe.firstMatch(stem);
  if (discTrackMatch != null) {
    final d = int.tryParse(discTrackMatch.group(1)!) ?? 0;
    final t = int.tryParse(discTrackMatch.group(2)!) ?? 0;
    final rest = discTrackMatch.group(3)!.trim();
    if (d > 0 && t > 0 && rest.isNotEmpty) {
      if (discNumber == 0) discNumber = d;
      trackNumber = t;
      stem = rest;
    }
  } else {
    final trackMatch = _trackSepPrefixRe.firstMatch(stem);
    if (trackMatch != null) {
      final t = int.tryParse(trackMatch.group(1)!) ?? 0;
      final rest = trackMatch.group(2)!.trim();
      if (t > 0 && t <= 999 && rest.isNotEmpty) {
        trackNumber = t;
        stem = rest;
      }
    } else {
      final twoDigitMatch = _trackTwoDigitSpaceRe.firstMatch(stem);
      if (twoDigitMatch != null) {
        final t = int.tryParse(twoDigitMatch.group(1)!) ?? 0;
        final rest = twoDigitMatch.group(2)!.trim();
        if (t > 0 && rest.isNotEmpty) {
          trackNumber = t;
          stem = rest;
        }
      }
    }
  }

  // Replace underscores with spaces if the filename uses underscores instead
  // of spaces.
  if (!stem.contains(' ') && stem.contains('_')) {
    stem = stem.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // Split "Artist - Title" from filename when artist is unknown or folder is a
  // compilation directory.
  if (stem.contains(' - ') &&
      (artist.isEmpty ||
          _compilationFolderNames.contains(artist.toLowerCase()))) {
    final idx = stem.indexOf(' - ');
    final left = stem.substring(0, idx).trim();
    final right = stem.substring(idx + 3).trim();
    if (left.isNotEmpty && right.isNotEmpty) {
      artist = left;
      stem = right;
    }
  }

  final title = stem.isNotEmpty
      ? stem
      : (rawStem.trim().isNotEmpty ? rawStem.trim() : 'Unknown Track');

  return FilenameFallbackMetadata(
    title: title,
    artist: artist,
    album: album,
    trackNumber: trackNumber,
    discNumber: discNumber,
    year: year,
    suffix: suffix,
  );
}
