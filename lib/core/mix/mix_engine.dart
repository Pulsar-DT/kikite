import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import '../api/subsonic_models.dart';

@immutable
class QuickPick {
  const QuickPick({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.seedTrack,
    required this.collageCoverIds,
    required this.heuristicPool,
  });

  final String id;
  final String title;
  final String subtitle;
  final Track seedTrack;

  /// Up to 4 cover art IDs used for the 2x2 collage card.
  final List<String> collageCoverIds;

  /// Local offline fallback mix pool tied to this recipe.
  final List<Track> heuristicPool;

  String localizedTitle(AppLocalizations l10n) => switch (id) {
    'for_you' => l10n.finMixForYou,
    'fresh' => l10n.finMixFresh,
    'rewind' => l10n.finMixRewind,
    'deep_cuts' => l10n.finMixDeepCuts,
    'chill_focus' => l10n.finMixChillFocus,
    _ => title,
  };

  String localizedSubtitle(AppLocalizations l10n) => switch ((id, subtitle)) {
    ('for_you', 'Plays & favorites') => l10n.finMixPlaysFavorites,
    ('for_you', 'Cold-start mix') => l10n.finMixColdStart,
    ('fresh', 'Newly added picks') => l10n.finMixNewlyAddedPicks,
    ('rewind', 'Most-played rotation') => l10n.brwMixOnRepeatSub,
    ('deep_cuts', 'Less-played gems') => l10n.brwMixForgottenSub,
    ('chill_focus', 'Mood & genre blend') => l10n.finMixMoodGenreBlend,
    _ => subtitle,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'seedTrack': seedTrack.toJson(),
    'collageCoverIds': collageCoverIds,
    'heuristicPool': [for (final t in heuristicPool) t.toJson()],
  };

  factory QuickPick.fromJson(Map<String, dynamic> json) {
    final coversRaw = json['collageCoverIds'] as List<dynamic>? ?? const [];
    final poolRaw = json['heuristicPool'] as List<dynamic>? ?? const [];
    return QuickPick(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      seedTrack: Track.fromJson(
        (json['seedTrack'] as Map<String, dynamic>?) ?? const {},
      ),
      collageCoverIds: [
        for (final c in coversRaw)
          if (c != null && c.toString().isNotEmpty) c.toString(),
      ],
      heuristicPool: poolRaw
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(),
    );
  }
}

/// Computes a deterministic integer seed for the calendar day + account so Quick Pick cards remain stable until midnight.
int dailyPickSeed(DateTime day, {String serverId = '', String username = ''}) {
  final dateStr =
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}|$serverId|$username';
  var hash = 2166136261;
  for (final code in dateStr.codeUnits) {
    hash ^= code;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return hash;
}

/// Matches distinct recording versions that should NOT be collapsed as
/// duplicates of the studio/album version.
final RegExp _distinctVersionRe = RegExp(
  r'\b(live|remix|remixed|acoustic|instrumental|demo|unplugged|karaoke|a\s*capella|acapella|cover|sped\s*up|slowed|chopped|extended|dub|vip|orchestral|symphonic|stripped)\b',
  caseSensitive: false,
);

/// Matches edition / release / featuring tags inside parens, brackets, or
/// trailing dash suffixes that represent the same recording.
final RegExp _editionTagRe = RegExp(
  r'\b(feat\.?|ft\.?|featuring|remaster(?:ed)?|single|album|radio\s*edit|deluxe|explicit|clean|bonus|edition|version|mono|stereo|anniversary|reissue|original|lp|digital(?:ly)?|mix|edit|master(?:ed)?|explicit\s*version|single\s*version)\b|\b(?:19|20)\d{2}\b',
  caseSensitive: false,
);

final RegExp _artistFeatSplitRe = RegExp(
  r'\s*(?:\b(?:feat\.?|ft\.?|featuring)\b|[,;])\s*',
  caseSensitive: false,
);

final RegExp _inlineFeatSuffixRe = RegExp(
  r'\s+(?:feat\.?|ft\.?|featuring)\b.*$',
  caseSensitive: false,
);

final RegExp _parenOrBracketGroupRe = RegExp(r'[\(\[]([^\)\]]+)[\)\]]');
final RegExp _trailingDashSuffixRe = RegExp(r'\s+[-–—]\s+([^-–—]+)$');
final RegExp _nonAlnumSpaceRe = RegExp(r'[^\p{L}\p{N}\s]+', unicode: true);
final RegExp _multiSpaceRe = RegExp(r'\s+');

String _normalizePrimaryArtist(Track track) {
  final raw = track.artist.trim();
  if (raw.isEmpty) return '';
  final lower = raw.toLowerCase();
  final parts = lower.split(_artistFeatSplitRe);
  final primary = parts.isNotEmpty ? parts.first : lower;
  return primary
      .replaceAll(_nonAlnumSpaceRe, ' ')
      .replaceAll(_multiSpaceRe, ' ')
      .trim();
}

String _normalizeCanonicalTitle(String rawTitle) {
  var s = rawTitle.trim().toLowerCase();
  if (s.isEmpty) return '';

  final keptDistinctTags = <String>[];

  // Inspect parenthetical/bracketed tags: strip edition/feat tags, keep
  // distinct recording version tags (live, remix, acoustic, instrumental, etc.).
  s = s.replaceAllMapped(_parenOrBracketGroupRe, (m) {
    final inner = (m.group(1) ?? '').trim();
    if (inner.isEmpty) return ' ';
    if (_distinctVersionRe.hasMatch(inner)) {
      final cleaned = inner
          .replaceAll(_nonAlnumSpaceRe, ' ')
          .replaceAll(_multiSpaceRe, ' ')
          .trim();
      if (cleaned.isNotEmpty) keptDistinctTags.add(cleaned);
      return ' ';
    }
    if (_editionTagRe.hasMatch(inner)) {
      return ' ';
    }
    return ' $inner ';
  });

  // Strip trailing " - Remastered", " - Single Version", etc., while keeping
  // distinct version suffixes like " - Live" or " - Acoustic".
  while (true) {
    final match = _trailingDashSuffixRe.firstMatch(s);
    if (match == null) break;
    final suffix = (match.group(1) ?? '').trim();
    if (suffix.isEmpty) {
      s = s.substring(0, match.start).trimRight();
      continue;
    }
    if (_distinctVersionRe.hasMatch(suffix)) {
      final cleaned = suffix
          .replaceAll(_nonAlnumSpaceRe, ' ')
          .replaceAll(_multiSpaceRe, ' ')
          .trim();
      if (cleaned.isNotEmpty) keptDistinctTags.add(cleaned);
      s = s.substring(0, match.start).trimRight();
      continue;
    }
    if (_editionTagRe.hasMatch(suffix)) {
      s = s.substring(0, match.start).trimRight();
      continue;
    }
    break;
  }

  // Strip inline "feat. ..." suffix outside parens.
  s = s.replaceAll(_inlineFeatSuffixRe, '');

  final base = s
      .replaceAll(_nonAlnumSpaceRe, ' ')
      .replaceAll(_multiSpaceRe, ' ')
      .trim();

  if (keptDistinctTags.isEmpty) return base;
  keptDistinctTags.sort();
  return '$base|${keptDistinctTags.join('|')}';
}

/// Computes a canonical `(primaryArtist, baseTitle)` key for duplicate
/// recording detection (collapsing Album/Single/Remastered/Deluxe/Explicit/feat
/// copies while keeping Live/Remix/Acoustic/Instrumental versions distinct).
String canonicalTrackKey(Track track) {
  final title = _normalizeCanonicalTitle(track.title);
  if (title.isEmpty) return '';
  final artist = _normalizePrimaryArtist(track);
  return '$artist\u0000$title';
}

/// De-duplicates [candidates] by track ID and canonical `(primaryArtist, baseTitle)`
/// key, excluding any track ID in [excludeIds] or matching [excludeTracks].
List<Track> dedupeMixTracks(
  Iterable<Track> candidates, {
  Set<String> excludeIds = const {},
  Iterable<Track> excludeTracks = const [],
  int limit = 40,
}) {
  final seenIds = <String>{...excludeIds};
  final seenKeys = <String>{};
  for (final t in excludeTracks) {
    if (t.id.isNotEmpty) seenIds.add(t.id);
    final key = canonicalTrackKey(t);
    if (key.isNotEmpty) seenKeys.add(key);
  }
  final out = <Track>[];
  for (final t in candidates) {
    if (t.id.isEmpty || seenIds.contains(t.id)) continue;
    final key = canonicalTrackKey(t);
    if (key.isNotEmpty && seenKeys.contains(key)) continue;
    seenIds.add(t.id);
    if (key.isNotEmpty) seenKeys.add(key);
    out.add(t);
    if (limit > 0 && out.length >= limit) break;
  }
  return out;
}

String _albumBucketKey(Track t) {
  if (t.albumId.isNotEmpty) return t.albumId;
  final name = t.album.trim().toLowerCase();
  return name.isNotEmpty ? 'name:$name' : 'track:${t.id}';
}

/// Deduplicates [tracks], enforces per-album and per-artist caps, and spreads
/// tracks so consecutive entries avoid repeating the same album or artist.
List<Track> capAndSpreadMixTracks(
  List<Track> tracks, {
  int maxPerAlbum = 3,
  int maxPerArtist = 4,
  int limit = 35,
  Random? rng,
}) {
  if (tracks.isEmpty) return const [];
  final deduped = dedupeMixTracks(tracks, limit: 0);
  if (deduped.isEmpty) return const [];

  final albumCounts = <String, int>{};
  final artistCounts = <String, int>{};
  final capped = <Track>[];
  for (final t in deduped) {
    final alKey = _albumBucketKey(t);
    final arKey = _normalizePrimaryArtist(t);
    if (maxPerAlbum > 0 && (albumCounts[alKey] ?? 0) >= maxPerAlbum) {
      continue;
    }
    if (maxPerArtist > 0 &&
        arKey.isNotEmpty &&
        (artistCounts[arKey] ?? 0) >= maxPerArtist) {
      continue;
    }
    albumCounts[alKey] = (albumCounts[alKey] ?? 0) + 1;
    if (arKey.isNotEmpty) {
      artistCounts[arKey] = (artistCounts[arKey] ?? 0) + 1;
    }
    capped.add(t);
  }

  if (rng != null && capped.length > 1) {
    capped.shuffle(rng);
  }

  final remaining = List<Track>.of(capped);
  final remainingAlbumCounts = <String, int>{};
  final remainingArtistCounts = <String, int>{};
  for (final t in remaining) {
    final alKey = _albumBucketKey(t);
    remainingAlbumCounts[alKey] = (remainingAlbumCounts[alKey] ?? 0) + 1;
    final arKey = _normalizePrimaryArtist(t);
    if (arKey.isNotEmpty) {
      remainingArtistCounts[arKey] = (remainingArtistCounts[arKey] ?? 0) + 1;
    }
  }

  final spread = <Track>[];
  while (remaining.isNotEmpty && (limit <= 0 || spread.length < limit)) {
    int pickIdx;
    if (spread.isEmpty) {
      pickIdx = 0;
    } else {
      final prev = spread.last;
      final prevAlbum = _albumBucketKey(prev);
      final prevArtist = _normalizePrimaryArtist(prev);

      int bestIdxFor(bool Function(Track cand) predicate) {
        var bestIdx = -1;
        var bestWeight = -1;
        for (var i = 0; i < remaining.length; i++) {
          final cand = remaining[i];
          if (!predicate(cand)) continue;
          final alCount = remainingAlbumCounts[_albumBucketKey(cand)] ?? 0;
          final arKey = _normalizePrimaryArtist(cand);
          final arCount = arKey.isEmpty ? 0 : (remainingArtistCounts[arKey] ?? 0);
          final weight = alCount * 2 + arCount;
          if (weight > bestWeight) {
            bestWeight = weight;
            bestIdx = i;
          }
        }
        return bestIdx;
      }

      pickIdx = bestIdxFor(
        (c) =>
            _albumBucketKey(c) != prevAlbum &&
            (prevArtist.isEmpty || _normalizePrimaryArtist(c) != prevArtist),
      );
      if (pickIdx < 0) {
        pickIdx = bestIdxFor((c) => _albumBucketKey(c) != prevAlbum);
      }
      if (pickIdx < 0 && prevArtist.isNotEmpty) {
        pickIdx = bestIdxFor((c) => _normalizePrimaryArtist(c) != prevArtist);
      }
      if (pickIdx < 0) {
        pickIdx = 0;
      }
    }

    final chosen = remaining.removeAt(pickIdx);
    final chosenAl = _albumBucketKey(chosen);
    remainingAlbumCounts[chosenAl] = (remainingAlbumCounts[chosenAl] ?? 1) - 1;
    final chosenAr = _normalizePrimaryArtist(chosen);
    if (chosenAr.isNotEmpty) {
      remainingArtistCounts[chosenAr] =
          (remainingArtistCounts[chosenAr] ?? 1) - 1;
    }
    spread.add(chosen);
  }
  return spread;
}

List<Track> buildLocalHeuristicMix(
  Track seed,
  List<Track> libraryPool, {
  Set<String> excludeIds = const {},
  int limit = 30,
  Random? random,
}) {
  final rng = random ?? Random();
  final exclude = <String>{seed.id, ...excludeIds};
  final seedKey = canonicalTrackKey(seed);
  final seedArtist = seed.artist.trim().toLowerCase();
  final seedGenre = seed.genre.trim().toLowerCase();
  final seedMoods = {for (final m in seed.moods) m.trim().toLowerCase()};

  final scored = <(Track track, int score)>[];
  final seen = <String>{...exclude};
  final seenKeys = <String>{if (seedKey.isNotEmpty) seedKey};
  for (final t in libraryPool) {
    if (t.id.isEmpty || seen.contains(t.id)) continue;
    final key = canonicalTrackKey(t);
    if (key.isNotEmpty && seenKeys.contains(key)) continue;
    seen.add(t.id);
    if (key.isNotEmpty) seenKeys.add(key);
    var score = rng.nextInt(3);
    if (seedArtist.isNotEmpty && t.artist.trim().toLowerCase() == seedArtist) {
      score += 6;
    }
    if (seedGenre.isNotEmpty && t.genre.trim().toLowerCase() == seedGenre) {
      score += 5;
    }
    for (final m in t.moods) {
      if (seedMoods.contains(m.trim().toLowerCase())) {
        score += 4;
      }
    }
    if (t.starred.isNotEmpty) score += 2;
    scored.add((t, score));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final s in scored.take(limit)) s.$1];
}

void _mildShuffleTopTiers(List<Track> tracks, Random rng, {int tierSize = 8}) {
  if (tracks.length <= 1) return;
  for (var start = 0; start < tracks.length; start += tierSize) {
    final end = min(start + tierSize, tracks.length);
    if (end - start <= 1) break;
    final slice = tracks.sublist(start, end)..shuffle(rng);
    tracks.setRange(start, end, slice);
  }
}

/// Builds client-side daily Quick Picks recipes from server songs/albums.
List<QuickPick> buildQuickPicks({
  required List<Album> recent,
  required List<Album> frequent,
  required List<Album> newest,
  required List<Track> poolTracks,
  required DateTime day,
  String serverId = '',
  String username = '',
  int? seedOverride,
}) {
  if (poolTracks.isEmpty) return const [];
  final seed =
      seedOverride ?? dailyPickSeed(day, serverId: serverId, username: username);
  final rng = Random(seed);

  final tracksByAlbum = <String, List<Track>>{};
  for (final t in poolTracks) {
    if (t.albumId.isNotEmpty) {
      tracksByAlbum.putIfAbsent(t.albumId, () => []).add(t);
    }
  }

  List<Track> tracksFromAlbums(List<Album> albums) {
    final out = <Track>[];
    for (final a in albums) {
      if (a.songs.isNotEmpty) {
        out.addAll(a.songs);
      } else if (tracksByAlbum.containsKey(a.id)) {
        out.addAll(tracksByAlbum[a.id]!);
      }
    }
    return out;
  }

  final shuffledPool = List<Track>.from(poolTracks)..shuffle(rng);

  QuickPick? makePick({
    required String id,
    required String title,
    required String subtitle,
    required List<Track> ranked,
  }) {
    final pool = capAndSpreadMixTracks(
      ranked,
      maxPerAlbum: 3,
      maxPerArtist: 4,
      limit: 35,
    );
    if (pool.isEmpty) return null;
    final seedTrack = pool.first;
    final covers = <String>[];
    final seenCovers = <String>{};
    for (final t in pool) {
      final cid = t.coverArt.isNotEmpty
          ? t.coverArt
          : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : '');
      if (cid.isNotEmpty && seenCovers.add(cid)) {
        covers.add(cid);
        if (covers.length == 4) break;
      }
    }
    return QuickPick(
      id: id,
      title: title,
      subtitle: subtitle,
      seedTrack: seedTrack,
      collageCoverIds: covers,
      heuristicPool: pool.skip(1).toList(),
    );
  }

  final forYouScored = List<Track>.from(shuffledPool)
    ..sort((a, b) {
      final sa = a.playCount + (a.starred.isNotEmpty ? 8 : 0);
      final sb = b.playCount + (b.starred.isNotEmpty ? 8 : 0);
      return sb.compareTo(sa);
    });
  _mildShuffleTopTiers(forYouScored, rng);
  final recentTracks = tracksFromAlbums(recent);
  _mildShuffleTopTiers(recentTracks, rng);
  final forYouPool = [...recentTracks, ...forYouScored];

  final newestTracks = tracksFromAlbums(newest);
  _mildShuffleTopTiers(newestTracks, rng);
  final freshPool = [...newestTracks, ...shuffledPool];

  final frequentOrdered = List<Track>.from(
    tracksFromAlbums(frequent).isNotEmpty
        ? tracksFromAlbums(frequent)
        : poolTracks,
  )..sort((a, b) => b.playCount.compareTo(a.playCount));
  _mildShuffleTopTiers(frequentOrdered, rng);

  final deepCuts = List<Track>.from(shuffledPool)
    ..sort((a, b) => a.playCount.compareTo(b.playCount));
  _mildShuffleTopTiers(deepCuts, rng);

  const chillKeywords = {
    'chill',
    'focus',
    'ambient',
    'lo-fi',
    'lofi',
    'acoustic',
    'calm',
    'jazz',
    'instrumental',
    'electronic',
  };
  final chillPool = List<Track>.from(shuffledPool)
    ..sort((a, b) {
      int moodScore(Track t) {
        var score = 0;
        for (final m in t.moods) {
          if (chillKeywords.contains(m.trim().toLowerCase())) score += 5;
        }
        if (chillKeywords.contains(t.genre.trim().toLowerCase())) score += 3;
        return score;
      }

      return moodScore(b).compareTo(moodScore(a));
    });
  _mildShuffleTopTiers(chillPool, rng);

  final picks = <QuickPick>[
    ?makePick(
      id: 'for_you',
      title: 'For you',
      subtitle: recentTracks.isNotEmpty ? 'Plays & favorites' : 'Cold-start mix',
      ranked: forYouPool,
    ),
    ?makePick(
      id: 'fresh',
      title: 'Fresh',
      subtitle: 'Newly added picks',
      ranked: freshPool,
    ),
    ?makePick(
      id: 'rewind',
      title: 'Rewind',
      subtitle: 'Most-played rotation',
      ranked: [...frequentOrdered, ...shuffledPool],
    ),
    ?makePick(
      id: 'deep_cuts',
      title: 'Deep cuts',
      subtitle: 'Less-played gems',
      ranked: deepCuts,
    ),
    ?makePick(
      id: 'chill_focus',
      title: 'Chill / Focus',
      subtitle: 'Mood & genre blend',
      ranked: chillPool,
    ),
  ];

  if (picks.length <= 1) return picks;
  return picks;
}
