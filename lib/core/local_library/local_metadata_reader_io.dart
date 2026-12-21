import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:path/path.dart' as p;

import '../api/subsonic_models.dart';
import 'local_metadata_reader.dart';

Future<LocalParsedMetadata> readLocalAudioMetadata(
  String filePath, {
  String? fallbackRelativePath,
  bool readCover = true,
}) async {
  final fallback = parseFilenameFallback(fallbackRelativePath ?? filePath);
  final suffix = extractAudioExtension(filePath).isNotEmpty
      ? extractAudioExtension(filePath)
      : fallback.suffix;
  final contentType = contentTypeForAudioExtension(suffix);

  if (filePath.isEmpty || filePath.startsWith('content://')) {
    return _fromFallback(fallback, suffix: suffix, contentType: contentType);
  }

  final file = File(filePath);
  if (!await file.exists()) {
    return _fromFallback(fallback, suffix: suffix, contentType: contentType);
  }

  try {
    final parsed = await _parseWithAudioMetadataReader(
      file,
      fallback: fallback,
      suffix: suffix,
      contentType: contentType,
      readCover: readCover,
    );
    if (parsed != null) return parsed;
  } catch (_) {
    // Fall through to graceful filename/folder fallback.
  }

  return _fromFallback(fallback, suffix: suffix, contentType: contentType);
}

Future<LocalParsedMetadata?> _parseWithAudioMetadataReader(
  File file, {
  required FilenameFallbackMetadata fallback,
  required String suffix,
  required String contentType,
  required bool readCover,
}) async {
  Object? rawTag;
  AudioMetadata? genericMeta;

  try {
    rawTag = readAllMetadata(file, getImage: readCover);
  } catch (_) {
    try {
      genericMeta = readMetadata(file, getImage: readCover);
    } catch (_) {
      return null;
    }
  }

  String? title;
  String? artist;
  String? albumArtist;
  String? album;
  String? genre;
  int year = 0;
  int trackNumber = 0;
  int? trackTotal;
  int discNumber = 0;
  int? discTotal;
  int durationSec = 0;
  int bitRate = 0;
  int? sampleRate;
  String? embeddedLyrics;
  ReplayGainInfo replayGain = const ReplayGainInfo();
  LocalCoverArtBytes? coverBytes;

  if (rawTag != null) {
    switch (rawTag) {
      case VorbisMetadata v:
        title = _firstNonEmpty(v.title);
        artist = _firstNonEmpty(v.artist) ?? _firstNonEmpty(v.performer);
        albumArtist = _firstNonEmpty(v.albumArtist);
        album = _firstNonEmpty(v.album);
        genre = _firstNonEmpty(v.genres);
        year = _extractYear(v.date.firstOrNull);
        trackNumber = _positiveOrZero(v.trackNumber.firstOrNull);
        trackTotal = _positiveOrNull(v.trackTotal);
        discNumber = _positiveOrZero(v.discNumber);
        discTotal = _positiveOrNull(v.discTotal);
        durationSec = _durationToSec(v.duration);
        bitRate = normalizeBitrateToKbps(v.bitrate);
        sampleRate = _positiveOrNull(v.sampleRate);
        embeddedLyrics = _cleanNonEmpty(v.lyric) ??
            _lookupCaseInsensitive(v.unknowns, const [
              'unsyncedlyrics',
              'syncedlyrics',
              'lyric',
            ]);
        replayGain = extractReplayGainFromKeyValues(
          v.unknowns,
          trackGain: parseReplayGainDb(v.replayGainTrackGain.firstOrNull),
          albumGain: parseReplayGainDb(v.replayGainAlbumGain.firstOrNull),
          trackPeak: parseReplayGainPeak(v.replayGainTrackPeak.firstOrNull),
          albumPeak: parseReplayGainPeak(v.replayGainAlbumPeak.firstOrNull),
        );
        if (readCover) {
          coverBytes = _pickBestPicture(v.pictures);
        }

      case Mp3Metadata m:
        title = _cleanNonEmpty(m.songName);
        artist = _cleanNonEmpty(m.leadPerformer) ??
            _cleanNonEmpty(m.bandOrOrchestra) ??
            _cleanNonEmpty(m.originalArtist);
        albumArtist = _cleanNonEmpty(m.bandOrOrchestra) ??
            _lookupCaseInsensitive(m.customMetadata, const [
              'albumartist',
              'album artist',
              'album_artist',
            ]);
        album = _cleanNonEmpty(m.album);
        genre = _firstNonEmpty(m.genres) ?? _cleanNonEmpty(m.contentType);
        year = _validYear(m.year) ??
            _validYear(m.originalReleaseYear) ??
            _parseYearFromString(
              _lookupCaseInsensitive(m.customMetadata, const [
                'tdrc',
                'tyer',
                'date',
                'year',
              ]),
            ) ??
            0;
        trackNumber = _positiveOrZero(m.trackNumber);
        trackTotal = _positiveOrNull(m.trackTotal);
        discNumber =
            _positiveOrZero(m.discNumber) > 0
                ? m.discNumber!
                : _parseSlashPart(m.partOfSet, 0);
        discTotal = _positiveOrNull(m.totalDics) ??
            _positiveOrNull(_parseSlashPart(m.partOfSet, 1));
        durationSec = _durationToSec(m.duration);
        bitRate = normalizeBitrateToKbps(m.bitrate);
        sampleRate = _positiveOrNull(m.samplerate);
        embeddedLyrics = _cleanNonEmpty(m.lyric) ??
            _lookupCaseInsensitive(m.customMetadata, const [
              'lyrics',
              'unsyncedlyrics',
              'syncedlyrics',
            ]);
        replayGain = extractReplayGainFromKeyValues(m.customMetadata);
        if (readCover) {
          coverBytes = _pickBestPicture(m.pictures);
        }

      case Mp4Metadata m:
        title = _cleanNonEmpty(m.title);
        artist = _cleanNonEmpty(m.artist);
        album = _cleanNonEmpty(m.album);
        genre = _cleanNonEmpty(m.genre);
        year = _extractYear(m.year);
        trackNumber = _positiveOrZero(m.trackNumber);
        trackTotal = _positiveOrNull(m.totalTracks);
        discNumber = _positiveOrZero(m.discNumber);
        discTotal = _positiveOrNull(m.totalDiscs);
        durationSec = _durationToSec(m.duration);
        bitRate = normalizeBitrateToKbps(m.bitrate);
        sampleRate = _positiveOrNull(m.sampleRate);
        embeddedLyrics = _cleanNonEmpty(m.lyrics);
        if (readCover && m.picture != null) {
          coverBytes = _pickBestPicture([m.picture!]);
        }
        // audio_metadata_reader 1.8.1's Mp4Metadata omits `aART` and custom
        // `----` freeform ReplayGain atoms; inspect them safely when present.
        final extraMp4 = _readMp4ExtraAtoms(file);
        if (extraMp4.isNotEmpty) {
          albumArtist = _lookupCaseInsensitive(extraMp4, const [
            'aart',
            'albumartist',
            'album artist',
            'album_artist',
          ]);
          replayGain = extractReplayGainFromKeyValues(extraMp4);
        }

      case ApeMetadata a:
        title = _cleanNonEmpty(a.title);
        artist = _cleanNonEmpty(a.artist) ?? _firstNonEmpty(a.performer);
        albumArtist = _cleanNonEmpty(a.albumArtist);
        album = _cleanNonEmpty(a.album);
        genre = _firstNonEmpty(a.genres);
        year = _extractYear(a.date);
        trackNumber = _positiveOrZero(a.trackNumber);
        trackTotal = _positiveOrNull(a.trackTotal);
        discNumber = _positiveOrZero(a.discNumber);
        discTotal = _positiveOrNull(a.discTotal);
        durationSec = _durationToSec(a.duration);
        bitRate = normalizeBitrateToKbps(a.bitrate);
        sampleRate = _positiveOrNull(a.sampleRate);
        embeddedLyrics = _cleanNonEmpty(a.lyric) ??
            _lookupCaseInsensitive(a.unknowns, const [
              'unsyncedlyrics',
              'syncedlyrics',
            ]);
        replayGain = extractReplayGainFromKeyValues(a.unknowns);
        if (readCover) {
          coverBytes = _pickBestPicture(a.pictures);
        }

      case RiffMetadata r:
        title = _cleanNonEmpty(r.title);
        artist = _cleanNonEmpty(r.artist);
        albumArtist = _lookupCaseInsensitive(r.unknowns, const [
          'albumartist',
          'album artist',
          'album_artist',
        ]);
        album = _cleanNonEmpty(r.album);
        genre = _cleanNonEmpty(r.genre);
        year = _extractYear(r.year);
        trackNumber = _positiveOrZero(r.trackNumber);
        durationSec = _durationToSec(r.duration);
        bitRate = normalizeBitrateToKbps(r.bitrate);
        sampleRate = _positiveOrNull(r.samplerate);
        replayGain = extractReplayGainFromKeyValues(r.unknowns);
        if (readCover) {
          coverBytes = _pickBestPicture(r.pictures);
        }

      default:
        break;
    }
  } else if (genericMeta != null) {
    title = _cleanNonEmpty(genericMeta.title);
    artist = _cleanNonEmpty(genericMeta.artist) ??
        _firstNonEmpty(genericMeta.performers);
    albumArtist = _cleanNonEmpty(genericMeta.albumArtist);
    album = _cleanNonEmpty(genericMeta.album);
    genre = _firstNonEmpty(genericMeta.genres);
    year = _extractYear(genericMeta.year);
    trackNumber = _positiveOrZero(genericMeta.trackNumber);
    trackTotal = _positiveOrNull(genericMeta.trackTotal);
    discNumber = _positiveOrZero(genericMeta.discNumber);
    discTotal = _positiveOrNull(genericMeta.totalDisc);
    durationSec = _durationToSec(genericMeta.duration);
    bitRate = normalizeBitrateToKbps(genericMeta.bitrate);
    sampleRate = _positiveOrNull(genericMeta.sampleRate);
    embeddedLyrics = _cleanNonEmpty(genericMeta.lyrics);
    if (readCover) {
      coverBytes = _pickBestPicture(genericMeta.pictures);
    }
  }

  // Estimate bitrate for containers like M4A where the parser omits bitrate.
  if (bitRate == 0 && durationSec > 0) {
    try {
      final length = await file.length();
      final coverLen = coverBytes?.bytes.length ?? 0;
      final audioBytes = length > coverLen ? length - coverLen : length;
      if (audioBytes > 0) {
        bitRate = ((audioBytes * 8) / durationSec / 1000).round();
      }
    } catch (_) {
      // Ignore stat errors.
    }
  }

  final effectiveArtist = artist ?? albumArtist ?? fallback.artist;
  final effectiveAlbumArtist = albumArtist ?? artist ?? fallback.artist;

  return LocalParsedMetadata(
    title: title ?? fallback.title,
    artist: effectiveArtist,
    albumArtist: effectiveAlbumArtist,
    album: album ?? fallback.album,
    genre: genre ?? '',
    year: year > 0 ? year : fallback.year,
    trackNumber: trackNumber > 0 ? trackNumber : fallback.trackNumber,
    discNumber: discNumber > 0 ? discNumber : fallback.discNumber,
    durationSec: durationSec,
    bitRate: bitRate,
    sampleRate: sampleRate,
    suffix: suffix,
    contentType: contentType,
    embeddedLyrics: embeddedLyrics,
    replayGain: replayGain,
    coverBytes: coverBytes,
    trackTotal: trackTotal,
    discTotal: discTotal,
    usedFallback: false,
  );
}

LocalParsedMetadata _fromFallback(
  FilenameFallbackMetadata fallback, {
  required String suffix,
  required String contentType,
}) {
  return LocalParsedMetadata(
    title: fallback.title,
    artist: fallback.artist,
    albumArtist: fallback.artist,
    album: fallback.album,
    year: fallback.year,
    trackNumber: fallback.trackNumber,
    discNumber: fallback.discNumber,
    suffix: suffix,
    contentType: contentType,
    usedFallback: true,
  );
}

Future<String?> findFolderCoverPath(String audioFilePath) async {
  if (audioFilePath.isEmpty || audioFilePath.startsWith('content://')) {
    return null;
  }

  try {
    final parent = File(audioFilePath).parent;
    if (!await parent.exists()) return null;

    // Map lowercased filename -> actual file path for deterministic priority
    // matching regardless of filesystem listing order.
    final candidates = <String, String>{};
    await for (final entity in parent.list(followLinks: false)) {
      if (entity is! File) continue;
      final base = p.basename(entity.path).toLowerCase();
      candidates[base] = entity.path;
    }

    for (final name in folderCoverBaseNames) {
      for (final ext in folderCoverExtensions) {
        final match = candidates['$name.$ext'];
        if (match != null) return match;
      }
    }
  } catch (_) {
    return null;
  }
  return null;
}

LocalCoverArtBytes? _pickBestPicture(List<Picture> pictures) {
  if (pictures.isEmpty) return null;
  Picture? chosen;
  for (final pic in pictures) {
    if (pic.bytes.isEmpty) continue;
    if (pic.pictureType == PictureType.coverFront) {
      chosen = pic;
      break;
    }
    chosen ??= pic;
  }
  if (chosen == null || chosen.bytes.isEmpty) return null;
  final mime = sniffImageMimeType(
    chosen.bytes,
    fallbackMimeType: chosen.mimetype,
  );
  return LocalCoverArtBytes(bytes: chosen.bytes, mimeType: mime);
}

String? _cleanNonEmpty(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll('\u0000', '').trim();
  return cleaned.isEmpty ? null : cleaned;
}

String? _firstNonEmpty(List<String> values) {
  for (final v in values) {
    final cleaned = _cleanNonEmpty(v);
    if (cleaned != null) return cleaned;
  }
  return null;
}

String? _lookupCaseInsensitive(
  Map<String, String> map,
  List<String> candidateKeys,
) {
  if (map.isEmpty) return null;
  final normalized = <String, String>{};
  for (final entry in map.entries) {
    final k = entry.key.replaceAll('\u0000', '').trim().toLowerCase();
    final v = _cleanNonEmpty(entry.value);
    if (k.isNotEmpty && v != null) {
      normalized.putIfAbsent(k, () => v);
    }
  }
  for (final candidate in candidateKeys) {
    final hit = normalized[candidate.toLowerCase()];
    if (hit != null) return hit;
  }
  return null;
}

int _positiveOrZero(int? value) => (value != null && value > 0) ? value : 0;

int? _positiveOrNull(int? value) => (value != null && value > 0) ? value : null;

int? _validYear(int? year) =>
    (year != null && year >= 1800 && year <= 2200) ? year : null;

int _extractYear(DateTime? dt) => _validYear(dt?.year) ?? 0;

int? _parseYearFromString(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'(\d{4})').firstMatch(raw);
  if (m == null) return null;
  return _validYear(int.tryParse(m.group(1)!));
}

int _parseSlashPart(String? raw, int index) {
  if (raw == null || raw.isEmpty) return 0;
  final parts = raw.split('/');
  if (index >= parts.length) return 0;
  return _positiveOrZero(int.tryParse(parts[index].trim()));
}

int _durationToSec(Duration? duration) {
  if (duration == null || duration.inMilliseconds <= 0) return 0;
  return (duration.inMilliseconds / 1000).round();
}

/// Lightweight, bounded ISO-BMFF atom reader that extracts `aART` and `----`
/// freeform metadata (e.g. ReplayGain tags) from MP4/M4A `moov/udta/meta/ilst`.
Map<String, String> _readMp4ExtraAtoms(File file) {
  final out = <String, String>{};
  RandomAccessFile? raf;
  try {
    raf = file.openSync();
    final fileLen = raf.lengthSync();
    if (fileLen < 16) return out;
    _scanMp4Container(raf, 0, fileLen, out, depth: 0);
  } catch (_) {
    // Never fail metadata reading on malformed MP4 atoms.
  } finally {
    try {
      raf?.closeSync();
    } catch (_) {}
  }
  return out;
}

const Set<String> _mp4ContainerBoxes = <String>{
  'moov',
  'udta',
  'meta',
  'ilst',
};

void _scanMp4Container(
  RandomAccessFile raf,
  int start,
  int end,
  Map<String, String> out, {
  required int depth,
}) {
  if (depth > 8 || start >= end) return;
  var offset = start;
  final header = Uint8List(8);

  while (offset + 8 <= end) {
    raf.setPositionSync(offset);
    if (raf.readIntoSync(header) < 8) break;
    final bd = ByteData.sublistView(header);
    final rawSize = bd.getUint32(0);
    final type = String.fromCharCodes(header.sublist(4, 8));

    int boxSize = rawSize;
    int headerSize = 8;
    if (rawSize == 0) {
      boxSize = end - offset;
    } else if (rawSize == 1) {
      if (offset + 16 > end) break;
      final ext = Uint8List(8);
      if (raf.readIntoSync(ext) < 8) break;
      final extBd = ByteData.sublistView(ext);
      boxSize = (extBd.getUint32(0) << 32) | extBd.getUint32(4);
      headerSize = 16;
    }

    if (boxSize < headerSize || offset + boxSize > end) break;
    final payloadStart = offset + headerSize;
    final boxEnd = offset + boxSize;

    if (type == 'meta') {
      // `meta` is normally a FullBox (4-byte version/flags), though some
      // muxers omit the 4-byte prefix.
      var childStart = payloadStart;
      if (payloadStart + 12 <= boxEnd) {
        final probe = Uint8List(8);
        raf.setPositionSync(payloadStart);
        if (raf.readIntoSync(probe) == 8) {
          final firstType = String.fromCharCodes(probe.sublist(4, 8));
          if (firstType != 'hdlr' && firstType != 'ilst') {
            childStart = payloadStart + 4;
          }
        }
      }
      _scanMp4Container(raf, childStart, boxEnd, out, depth: depth + 1);
    } else if (_mp4ContainerBoxes.contains(type)) {
      _scanMp4Container(raf, payloadStart, boxEnd, out, depth: depth + 1);
    } else if (type == 'aART') {
      final value = _readMp4DataAtomText(raf, payloadStart, boxEnd);
      if (value != null && value.isNotEmpty) {
        out['aART'] = value;
      }
    } else if (type == '----') {
      _parseMp4FreeformAtom(raf, payloadStart, boxEnd, out);
    }

    offset = boxEnd;
  }
}

String? _readMp4DataAtomText(RandomAccessFile raf, int start, int end) {
  final payloadLen = end - start;
  if (payloadLen <= 16 || payloadLen > 65536) return null;
  raf.setPositionSync(start);
  final buf = Uint8List(payloadLen);
  if (raf.readIntoSync(buf) < payloadLen) return null;
  if (String.fromCharCodes(buf.sublist(4, 8)) == 'data') {
    return _decodeUtf8OrLatin1(buf.sublist(16));
  }
  return null;
}

void _parseMp4FreeformAtom(
  RandomAccessFile raf,
  int start,
  int end,
  Map<String, String> out,
) {
  final payloadLen = end - start;
  if (payloadLen < 24 || payloadLen > 65536) return;
  raf.setPositionSync(start);
  final buf = Uint8List(payloadLen);
  if (raf.readIntoSync(buf) < payloadLen) return;

  String? name;
  String? value;
  var offset = 0;
  final bd = ByteData.sublistView(buf);

  while (offset + 8 <= payloadLen) {
    final childSize = bd.getUint32(offset);
    if (childSize < 8 || offset + childSize > payloadLen) break;
    final childType = String.fromCharCodes(buf.sublist(offset + 4, offset + 8));
    if (childType == 'name' && childSize > 12) {
      name = _decodeUtf8OrLatin1(buf.sublist(offset + 12, offset + childSize));
    } else if (childType == 'data' && childSize > 16) {
      value = _decodeUtf8OrLatin1(buf.sublist(offset + 16, offset + childSize));
    }
    offset += childSize;
  }

  if (name != null && name.isNotEmpty && value != null && value.isNotEmpty) {
    out[name] = value;
  }
}

String _decodeUtf8OrLatin1(Uint8List bytes) {
  try {
    return utf8.decode(bytes).replaceAll('\u0000', '').trim();
  } on FormatException {
    return latin1.decode(bytes).replaceAll('\u0000', '').trim();
  }
}
