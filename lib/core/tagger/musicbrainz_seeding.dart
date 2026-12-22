import '../api/onzoku_models.dart';

final RegExp _seedAudioExtPattern = RegExp(
  r'\.(flac|mp3|m4a|aac|ogg|opus|wav|aiff|aif|alac|wma|wv|ape|dsf|dff)$',
  caseSensitive: false,
);
final RegExp _seedLeadingTrackNumPattern = RegExp(
  r'^(?:d?\d+[-.\s_]+)?\d{1,3}\s*[-._)]\s*',
  caseSensitive: false,
);
final RegExp _seedUuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Strips audio file extensions and leading track numbers from a path or
/// filename to produce a clean human-readable track title hint.
String stripAudioFilenameNoise(String rawPath) {
  final base = rawPath.split('/').last.split(r'\').last.trim();
  final noExt = base.replaceFirst(_seedAudioExtPattern, '').trim();
  final noNum = noExt.replaceFirst(_seedLeadingTrackNumPattern, '').trim();
  return noNum.replaceAll('_', ' ').trim();
}

/// Formats a track duration in seconds as `M:SS` (matching Picard's
/// `format_time` used by MusicBrainz's `/recording/create` editor).
String formatMusicBrainzRecordingLength(int durationSeconds) {
  if (durationSeconds <= 0) return '';
  final minutes = durationSeconds ~/ 60;
  final seconds = durationSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// Builds the MusicBrainz editor form action URI (`https://musicbrainz.org<path>`)
/// with `tport=<taggerPort>` on the query string when active.
///
/// MusicBrainz reads `tport` from the URL query string (NOT from POST form body
/// parameters — `ReleaseEditor.pm` rejects `tport` if sent in the POST body).
Uri buildMusicBrainzSeedActionUri(String path, {int? taggerPort}) {
  final normalizedPath = path.startsWith('/') ? path : '/$path';
  final query = (taggerPort != null && taggerPort > 0)
      ? <String, String>{'tport': '$taggerPort'}
      : null;
  return Uri.https('musicbrainz.org', normalizedPath, query);
}

void _addArtistCreditFields(
  Map<String, String> fields,
  String prefix,
  String artistName,
) {
  final trimmed = artistName.trim();
  if (trimmed.isEmpty) return;
  // Match Picard's picard/browser/addrelease.py:
  // - `.name` sets the "Artist as credited" string once linked
  // - `.artist.name` pre-fills the MusicBrainz Artist entity search box
  fields['$prefix.names.0.name'] = trimmed;
  fields['$prefix.names.0.artist.name'] = trimmed;
}

class _SeedTrackEntry {
  const _SeedTrackEntry({
    required this.disc,
    required this.trackNumber,
    required this.originalIndex,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    this.year = 0,
    this.mbRecordingId = '',
  });

  final int disc;
  final int trackNumber;
  final int originalIndex;
  final String title;
  final String artist;
  final int durationSeconds;
  final int year;
  final String mbRecordingId;
}

class _ExtractedSeedData {
  const _ExtractedSeedData({
    required this.tracks,
    required this.releaseTitle,
    required this.releaseArtist,
    required this.unambiguousYear,
  });

  final List<_SeedTrackEntry> tracks;
  final String releaseTitle;
  final String releaseArtist;
  final int? unambiguousYear;
}

_ExtractedSeedData _extractSeedData(
  TaggerQueueItem item, {
  TaggerCandidate? activeCandidate,
  String? overrideAlbum,
  String? overrideArtist,
  int? overrideYear,
}) {
  final rawTracks = <_SeedTrackEntry>[];

  String? fallbackAlbum;
  String? fallbackAlbumArtist;
  String? fallbackTrackArtist;
  final distinctYears = <int>{};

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
      if ((fallbackAlbumArtist == null || fallbackAlbumArtist.isEmpty) &&
          tag.albumArtist.trim().isNotEmpty) {
        fallbackAlbumArtist = tag.albumArtist.trim();
      }
      if ((fallbackTrackArtist == null || fallbackTrackArtist.isEmpty) &&
          artist.isNotEmpty) {
        fallbackTrackArtist = artist;
      }
      if (tag.year >= 1900 && tag.year <= 2100) {
        distinctYears.add(tag.year);
      }

      final recId = tag.mbRecordingId.trim();
      rawTracks.add(
        _SeedTrackEntry(
          disc: tag.disc > 0 ? tag.disc : 1,
          trackNumber: tag.track > 0 ? tag.track : 0,
          originalIndex: i,
          title: title.isNotEmpty ? title : 'Track ${i + 1}',
          artist: artist,
          durationSeconds: tag.duration > 0 ? tag.duration : 0,
          year: tag.year,
          mbRecordingId: _seedUuidPattern.hasMatch(recId)
              ? recId.toLowerCase()
              : '',
        ),
      );
    }
  } else if (activeCandidate != null && activeCandidate.tracks.isNotEmpty) {
    fallbackAlbum = activeCandidate.album.trim();
    fallbackAlbumArtist = activeCandidate.artist.trim();
    if (activeCandidate.year >= 1900 && activeCandidate.year <= 2100) {
      distinctYears.add(activeCandidate.year);
    }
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
      final recId = t.mbRecordingId.trim().isNotEmpty
          ? t.mbRecordingId.trim()
          : b.mbRecordingId.trim();
      rawTracks.add(
        _SeedTrackEntry(
          disc: (t.disc > 0 ? t.disc : (b.disc > 0 ? b.disc : 1)),
          trackNumber: t.track > 0 ? t.track : b.track,
          originalIndex: i,
          title: title.isNotEmpty ? title : 'Track ${i + 1}',
          artist: artist,
          durationSeconds: duration > 0 ? duration : 0,
          year: t.year > 0 ? t.year : b.year,
          mbRecordingId: _seedUuidPattern.hasMatch(recId)
              ? recId.toLowerCase()
              : '',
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
      if ((fallbackTrackArtist == null || fallbackTrackArtist.isEmpty) &&
          artist.isNotEmpty) {
        fallbackTrackArtist = artist;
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

  var fallbackArtist = (fallbackAlbumArtist?.isNotEmpty == true)
      ? fallbackAlbumArtist
      : fallbackTrackArtist;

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

  final int? unambiguousYear;
  if (overrideYear != null && overrideYear >= 1900 && overrideYear <= 2100) {
    unambiguousYear = overrideYear;
  } else if (distinctYears.length == 1) {
    unambiguousYear = distinctYears.first;
  } else {
    unambiguousYear = null;
  }

  return _ExtractedSeedData(
    tracks: rawTracks,
    releaseTitle: releaseTitle,
    releaseArtist: releaseArtist,
    unambiguousYear: unambiguousYear,
  );
}

/// Builds the official MusicBrainz Release Editor `POST` seeding field map
/// (`https://musicbrainz.org/release/add`) for [item], matching MusicBrainz
/// Picard's `picard/browser/addrelease.py` and `ReleaseEditor.pm`.
///
/// NOTE: MusicBrainz's `/release/add` editor ONLY reads seeded release/track
/// parameters from the HTTP `POST` body (`$c->req->body_params`), and rejects
/// unknown body fields like `tport` — pass `tport` on the `<form action>` URL
/// query string via [buildMusicBrainzSeedActionUri] / [buildMusicBrainzSeedHtml].
Map<String, String> buildMusicBrainzReleaseSeedFields(
  TaggerQueueItem item, {
  TaggerCandidate? activeCandidate,
  String? overrideAlbum,
  String? overrideArtist,
  int? overrideYear,
  String? editNote,
}) {
  final extracted = _extractSeedData(
    item,
    activeCandidate: activeCandidate,
    overrideAlbum: overrideAlbum,
    overrideArtist: overrideArtist,
    overrideYear: overrideYear,
  );
  final rawTracks = extracted.tracks;

  final fields = <String, String>{};
  if (extracted.releaseTitle.isNotEmpty) {
    fields['name'] = extracted.releaseTitle;
  }
  _addArtistCreditFields(fields, 'artist_credit', extracted.releaseArtist);

  fields['status'] = 'official';
  fields['type'] = rawTracks.length == 1 ? 'Single' : 'Album';
  if (extracted.unambiguousYear != null) {
    fields['events.0.date.year'] = '${extracted.unambiguousYear}';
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
          : extracted.releaseArtist;
      _addArtistCreditFields(fields, '$prefix.artist_credit', trackArtist);
      if (track.mbRecordingId.isNotEmpty) {
        fields['$prefix.recording'] = track.mbRecordingId;
      }
    }
  }

  fields['edit_note'] = (editNote?.trim().isNotEmpty == true)
      ? editNote!.trim()
      : 'Seeded from Kikite';

  return fields;
}

/// Builds the MusicBrainz Standalone Recording seeding field map
/// (`https://musicbrainz.org/recording/create`) for a single-track [item],
/// matching Picard's `_get_file_as_recording_data`.
Map<String, String> buildMusicBrainzRecordingSeedFields(
  TaggerQueueItem item, {
  TaggerCandidate? activeCandidate,
  String? overrideTitle,
  String? overrideArtist,
}) {
  final extracted = _extractSeedData(
    item,
    activeCandidate: activeCandidate,
    overrideArtist: overrideArtist,
  );
  final firstTrack = extracted.tracks.isNotEmpty ? extracted.tracks.first : null;
  final title = (overrideTitle?.trim().isNotEmpty == true)
      ? overrideTitle!.trim()
      : (firstTrack?.title.trim().isNotEmpty == true
            ? firstTrack!.title.trim()
            : extracted.releaseTitle);
  final artist = (overrideArtist?.trim().isNotEmpty == true)
      ? overrideArtist!.trim()
      : (firstTrack?.artist.trim().isNotEmpty == true
            ? firstTrack!.artist.trim()
            : extracted.releaseArtist);

  final fields = <String, String>{};
  if (title.isNotEmpty) {
    fields['edit-recording.name'] = title;
  }
  _addArtistCreditFields(fields, 'edit-recording.artist_credit', artist);
  if (firstTrack != null && firstTrack.durationSeconds > 0) {
    fields['edit-recording.length'] = formatMusicBrainzRecordingLength(
      firstTrack.durationSeconds,
    );
  }
  return fields;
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

/// Renders a minimal self-submitting HTML `POST` form for seeding a release
/// (`/release/add`) or standalone recording (`/recording/create`) on
/// MusicBrainz, matching Picard's `picard/browser/addrelease.py`.
String buildMusicBrainzSeedHtml(
  Map<String, String> fields, {
  String path = '/release/add',
  int? taggerPort,
  String? title,
  String? submitLabel,
}) {
  final isRecording = path.contains('recording');
  final effectiveTitle =
      title ??
      (isRecording
          ? 'Sending recording to MusicBrainz…'
          : 'Sending release to MusicBrainz…');
  final effectiveLabel =
      submitLabel ??
      (isRecording
          ? 'Add recording to MusicBrainz…'
          : 'Add release to MusicBrainz…');
  final actionUri = buildMusicBrainzSeedActionUri(path, taggerPort: taggerPort);

  final buf = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="en"><head><meta charset="utf-8">')
    ..writeln('<title>${_escapeHtml(effectiveTitle)}</title>')
    ..writeln('</head><body>')
    ..writeln('<p>${_escapeHtml(effectiveTitle)}</p>')
    ..writeln(
      '<form id="mb-seed" method="POST" action="${_escapeHtml(actionUri.toString())}">',
    );
  for (final entry in fields.entries) {
    buf.writeln(
      '  <input type="hidden" name="${_escapeHtml(entry.key)}" value="${_escapeHtml(entry.value)}">',
    );
  }
  buf
    ..writeln(
      '  <noscript><button type="submit">${_escapeHtml(effectiveLabel)}</button></noscript>',
    )
    ..writeln('</form>')
    ..writeln('<script>document.getElementById("mb-seed").submit();</script>')
    ..writeln('</body></html>');
  return buf.toString();
}

/// Convenience wrapper for rendering a Release Editor (`/release/add`) POST form.
String buildMusicBrainzReleaseSeedHtml(
  Map<String, String> fields, {
  int? taggerPort,
}) => buildMusicBrainzSeedHtml(
  fields,
  path: '/release/add',
  taggerPort: taggerPort,
);
