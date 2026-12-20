import '../api/onzoku_models.dart';

final RegExp _seedAudioExtPattern = RegExp(
  r'\.(flac|mp3|m4a|aac|ogg|opus|wav|aiff|aif|alac|wma|wv|ape|dsf|dff)$',
  caseSensitive: false,
);
final RegExp _seedLeadingTrackNumPattern = RegExp(
  r'^(?:d?\d+[-.\s_]+)?\d{1,3}\s*[-._)]\s*',
  caseSensitive: false,
);

/// Strips audio file extensions and leading track numbers from a path or
/// filename to produce a clean human-readable track title hint.
String stripAudioFilenameNoise(String rawPath) {
  final base = rawPath.split('/').last.split(r'\').last.trim();
  final noExt = base.replaceFirst(_seedAudioExtPattern, '').trim();
  final noNum = noExt.replaceFirst(_seedLeadingTrackNumPattern, '').trim();
  return noNum.replaceAll('_', ' ').trim();
}

/// Safe maximum GET URL length before switching to a local auto-POST form (when
/// available) so Windows `rundll32`/browser URL limits are never hit.
const int kMusicBrainzSafeGetUrlLength = 1900;

class _SeedTrackEntry {
  const _SeedTrackEntry({
    required this.disc,
    required this.trackNumber,
    required this.originalIndex,
    required this.title,
    required this.artist,
    required this.durationSeconds,
  });

  final int disc;
  final int trackNumber;
  final int originalIndex;
  final String title;
  final String artist;
  final int durationSeconds;
}

/// Builds the official MusicBrainz Release Editor seeding field map
/// (`https://musicbrainz.org/release/add`) for [item], matching MusicBrainz
/// Picard's "Add Cluster As Release…" workflow.
///
/// The resulting map works identically for both `GET` query parameters and
/// `POST` form submissions.
Map<String, String> buildMusicBrainzReleaseSeedFields(
  TaggerQueueItem item, {
  TaggerCandidate? activeCandidate,
  String? overrideAlbum,
  String? overrideArtist,
  int? overrideYear,
  String? editNote,
  int? taggerPort,
}) {
  final rawTracks = <_SeedTrackEntry>[];

  String? fallbackAlbum;
  String? fallbackArtist;
  var fallbackYear = 0;

  if (item.currentTags.isNotEmpty) {
    for (var i = 0; i < item.currentTags.length; i++) {
      final tag = item.currentTags[i];
      final path = tag.path.isNotEmpty
          ? tag.path
          : (tag.filename.isNotEmpty
                ? tag.filename
                : (i < item.files.length ? item.files[i] : ''));
      final cleanName = path.isNotEmpty ? stripAudioFilenameNoise(path) : '';

      var title = tag.title.trim();
      var artist = tag.artist.trim();
      if (title.isEmpty && cleanName.isNotEmpty) {
        final split = cleanName.split(RegExp(r'\s+[-–—]\s+'));
        if (split.length >= 2) {
          if (artist.isEmpty) artist = split.first.trim();
          title = split.sublist(1).join(' - ').trim();
        } else {
          title = cleanName;
        }
      }

      if ((fallbackAlbum == null || fallbackAlbum.isEmpty) &&
          tag.album.trim().isNotEmpty) {
        fallbackAlbum = tag.album.trim();
      }
      if (fallbackArtist == null || fallbackArtist.isEmpty) {
        if (tag.albumArtist.trim().isNotEmpty) {
          fallbackArtist = tag.albumArtist.trim();
        } else if (artist.isNotEmpty) {
          fallbackArtist = artist;
        }
      }
      if (fallbackYear <= 0 && tag.year > 0) {
        fallbackYear = tag.year;
      }

      rawTracks.add(
        _SeedTrackEntry(
          disc: tag.disc > 0 ? tag.disc : 1,
          trackNumber: tag.track > 0 ? tag.track : 0,
          originalIndex: i,
          title: title.isNotEmpty ? title : 'Track ${i + 1}',
          artist: artist,
          durationSeconds: tag.duration > 0 ? tag.duration : 0,
        ),
      );
    }
  } else if (activeCandidate != null && activeCandidate.tracks.isNotEmpty) {
    fallbackAlbum = activeCandidate.album.trim();
    fallbackArtist = activeCandidate.artist.trim();
    fallbackYear = activeCandidate.year;
    for (var i = 0; i < activeCandidate.tracks.length; i++) {
      final match = activeCandidate.tracks[i];
      final t = match.after;
      final b = match.before;
      final title = t.title.trim().isNotEmpty
          ? t.title.trim()
          : (b.title.trim().isNotEmpty
                ? b.title.trim()
                : stripAudioFilenameNoise(match.sourcePath));
      final artist = t.artist.trim().isNotEmpty
          ? t.artist.trim()
          : b.artist.trim();
      final duration = t.duration > 0 ? t.duration : b.duration;
      rawTracks.add(
        _SeedTrackEntry(
          disc: (t.disc > 0 ? t.disc : (b.disc > 0 ? b.disc : 1)),
          trackNumber: t.track > 0 ? t.track : b.track,
          originalIndex: i,
          title: title.isNotEmpty ? title : 'Track ${i + 1}',
          artist: artist,
          durationSeconds: duration > 0 ? duration : 0,
        ),
      );
    }
  } else if (item.files.isNotEmpty) {
    for (var i = 0; i < item.files.length; i++) {
      final clean = stripAudioFilenameNoise(item.files[i]);
      var title = clean;
      var artist = '';
      final split = clean.split(RegExp(r'\s+[-–—]\s+'));
      if (split.length >= 2) {
        artist = split.first.trim();
        title = split.sublist(1).join(' - ').trim();
      }
      if ((fallbackArtist == null || fallbackArtist.isEmpty) &&
          artist.isNotEmpty) {
        fallbackArtist = artist;
      }
      rawTracks.add(
        _SeedTrackEntry(
          disc: 1,
          trackNumber: i + 1,
          originalIndex: i,
          title: title.isNotEmpty ? title : 'Track ${i + 1}',
          artist: artist,
          durationSeconds: 0,
        ),
      );
    }
  }

  // Fallback release name / artist from folder / queue label when tags are blank.
  final folderHint = item.label.trim().isNotEmpty
      ? item.label.trim()
      : (item.sourceDir.isNotEmpty
            ? item.sourceDir
                  .split('/')
                  .where((s) => s.isNotEmpty)
                  .lastOrNull ??
                  ''
            : '');
  if ((fallbackAlbum == null || fallbackAlbum.isEmpty) &&
      folderHint.isNotEmpty) {
    final cleanFolder = folderHint
        .replaceAll(RegExp(r'\s*[\[\(][^\]\)]*[\]\)]\s*'), ' ')
        .replaceAll('_', ' ')
        .trim();
    final parts = cleanFolder.split(RegExp(r'\s+[-–—]\s+'));
    if (parts.length >= 2) {
      if (fallbackArtist == null || fallbackArtist.isEmpty) {
        fallbackArtist = parts.first.trim();
      }
      fallbackAlbum = parts.sublist(1).join(' - ').trim();
    } else if (rawTracks.length > 1) {
      fallbackAlbum = cleanFolder;
    }
  }

  final releaseTitle = (overrideAlbum?.trim().isNotEmpty == true)
      ? overrideAlbum!.trim()
      : ((fallbackAlbum != null && fallbackAlbum.isNotEmpty)
            ? fallbackAlbum
            : (rawTracks.length == 1 ? rawTracks.first.title : folderHint));
  final releaseArtist = (overrideArtist?.trim().isNotEmpty == true)
      ? overrideArtist!.trim()
      : (fallbackArtist ?? '');
  final year = (overrideYear != null && overrideYear > 0)
      ? overrideYear
      : fallbackYear;

  final fields = <String, String>{};
  if (releaseTitle.isNotEmpty) {
    fields['name'] = releaseTitle;
  }
  if (releaseArtist.isNotEmpty) {
    fields['artist_credit.names.0.name'] = releaseArtist;
  }
  fields['status'] = 'official';
  fields['type'] = rawTracks.length == 1 ? 'Single' : 'Album';
  if (year >= 1900 && year <= 2100) {
    fields['date.year'] = '$year';
  }

  // Group tracks by disc number while preserving track order.
  final byDisc = <int, List<_SeedTrackEntry>>{};
  for (final t in rawTracks) {
    byDisc.putIfAbsent(t.disc, () => <_SeedTrackEntry>[]).add(t);
  }
  final discNumbers = byDisc.keys.toList()..sort();

  for (var mIdx = 0; mIdx < discNumbers.length; mIdx++) {
    final discTracks = byDisc[discNumbers[mIdx]]!;
    discTracks.sort((a, b) {
      if (a.trackNumber > 0 && b.trackNumber > 0) {
        final cmp = a.trackNumber.compareTo(b.trackNumber);
        if (cmp != 0) return cmp;
      }
      return a.originalIndex.compareTo(b.originalIndex);
    });

    fields['mediums.$mIdx.format'] = 'Digital Media';
    for (var tIdx = 0; tIdx < discTracks.length; tIdx++) {
      final track = discTracks[tIdx];
      final prefix = 'mediums.$mIdx.track.$tIdx';
      fields['$prefix.name'] = track.title;
      fields['$prefix.number'] =
          '${track.trackNumber > 0 ? track.trackNumber : (tIdx + 1)}';
      if (track.durationSeconds > 0) {
        fields['$prefix.length'] = '${track.durationSeconds * 1000}';
      }
      final trackArtist = track.artist.isNotEmpty
          ? track.artist
          : releaseArtist;
      if (trackArtist.isNotEmpty) {
        fields['$prefix.artist_credit.names.0.name'] = trackArtist;
      }
    }
  }

  fields['edit_note'] = (editNote?.trim().isNotEmpty == true)
      ? editNote!.trim()
      : 'Seeded from Kikite';

  if (taggerPort != null && taggerPort > 0) {
    fields['tport'] = '$taggerPort';
  }

  return fields;
}

/// Builds the MusicBrainz Release Editor URL (`https://musicbrainz.org/release/add?...`)
/// seeded with [item]'s metadata and optional [taggerPort].
Uri buildMusicBrainzReleaseSeedUri(
  TaggerQueueItem item, {
  TaggerCandidate? activeCandidate,
  String? overrideAlbum,
  String? overrideArtist,
  int? overrideYear,
  String? editNote,
  int? taggerPort,
}) {
  final fields = buildMusicBrainzReleaseSeedFields(
    item,
    activeCandidate: activeCandidate,
    overrideAlbum: overrideAlbum,
    overrideArtist: overrideArtist,
    overrideYear: overrideYear,
    editNote: editNote,
    taggerPort: taggerPort,
  );
  return Uri.https('musicbrainz.org', '/release/add', fields);
}

/// Builds a MusicBrainz web search URL (`https://musicbrainz.org/search?...`),
/// optionally passing `tport=<taggerPort>` so MusicBrainz enables its green
/// `[Tagger]` browser integration button.
Uri buildMusicBrainzSearchUri({
  String? artist,
  String? album,
  String? title,
  String? query,
  bool isRecording = false,
  int? taggerPort,
}) {
  final cleanQuery = query?.trim() ?? '';
  final cleanArtist = artist?.trim() ?? '';
  final cleanAlbum = album?.trim() ?? '';
  final cleanTitle = title?.trim() ?? '';

  final terms = <String>[];
  if (cleanQuery.isNotEmpty) {
    terms.add(cleanQuery);
  } else {
    if (cleanArtist.isNotEmpty) terms.add(cleanArtist);
    if (isRecording) {
      if (cleanTitle.isNotEmpty) terms.add(cleanTitle);
      if (cleanAlbum.isNotEmpty) terms.add(cleanAlbum);
    } else {
      if (cleanAlbum.isNotEmpty) terms.add(cleanAlbum);
      if (cleanTitle.isNotEmpty && cleanAlbum.isEmpty) terms.add(cleanTitle);
    }
  }

  final params = <String, String>{
    'type': isRecording ? 'recording' : 'release',
    'method': 'indexed',
    if (terms.isNotEmpty) 'query': terms.join(' '),
    if (taggerPort != null && taggerPort > 0) 'tport': '$taggerPort',
  };
  return Uri.https('musicbrainz.org', '/search', params);
}

String _escapeHtml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Renders a minimal self-submitting HTML POST form for seeding large releases
/// onto `https://musicbrainz.org/release/add` without exceeding browser or OS
/// GET URL length limits.
String buildMusicBrainzReleaseSeedHtml(Map<String, String> fields) {
  final buf = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="en"><head><meta charset="utf-8">')
    ..writeln('<title>Sending release to MusicBrainz…</title>')
    ..writeln('</head><body>')
    ..writeln('<p>Opening MusicBrainz Release Editor…</p>')
    ..writeln(
      '<form id="mb-seed" method="POST" action="https://musicbrainz.org/release/add">',
    );
  for (final entry in fields.entries) {
    buf.writeln(
      '  <input type="hidden" name="${_escapeHtml(entry.key)}" value="${_escapeHtml(entry.value)}">',
    );
  }
  buf
    ..writeln('  <noscript><button type="submit">Continue to MusicBrainz</button></noscript>')
    ..writeln('</form>')
    ..writeln('<script>document.getElementById("mb-seed").submit();</script>')
    ..writeln('</body></html>');
  return buf.toString();
}
