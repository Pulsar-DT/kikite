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

/// De-duplicates [candidates] by track ID and excludes any track ID in [excludeIds].
List<Track> dedupeMixTracks(
  Iterable<Track> candidates, {
  Set<String> excludeIds = const {},
  int limit = 40,
}) {
  final seen = <String>{...excludeIds};
  final out = <Track>[];
  for (final t in candidates) {
    if (t.id.isEmpty || !seen.add(t.id)) continue;
    out.add(t);
    if (limit > 0 && out.length >= limit) break;
  }
  return out;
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
  final seedArtist = seed.artist.trim().toLowerCase();
  final seedGenre = seed.genre.trim().toLowerCase();
  final seedMoods = {for (final m in seed.moods) m.trim().toLowerCase()};

  final scored = <(Track track, int score)>[];
  final seen = <String>{...exclude};
  for (final t in libraryPool) {
    if (t.id.isEmpty || !seen.add(t.id)) continue;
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

/// Builds client-side daily Quick Picks recipes from server songs/albums.
List<QuickPick> buildQuickPicks({
  required List<Album> recent,
  required List<Album> frequent,
  required List<Album> newest,
  required List<Track> poolTracks,
  required DateTime day,
  String serverId = '',
  String username = '',
}) {
  if (poolTracks.isEmpty) return const [];
  final seed = dailyPickSeed(day, serverId: serverId, username: username);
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
    required List<Album> preferredAlbums,
  }) {
    final pool = dedupeMixTracks(ranked, limit: 35);
    if (pool.isEmpty) return null;
    final seedTrack = pool.first;
    final covers = <String>[];
    final seenCovers = <String>{};
    for (final a in preferredAlbums) {
      final cid = a.coverArt.isNotEmpty ? a.coverArt : a.id;
      if (cid.isNotEmpty && seenCovers.add(cid)) {
        covers.add(cid);
        if (covers.length == 4) break;
      }
    }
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
  final recentTracks = tracksFromAlbums(recent);
  final forYouPool = [...recentTracks, ...forYouScored];

  final freshPool = [...tracksFromAlbums(newest), ...shuffledPool];

  final frequentOrdered = List<Track>.from(
    tracksFromAlbums(frequent).isNotEmpty ? tracksFromAlbums(frequent) : poolTracks,
  )..sort((a, b) => b.playCount.compareTo(a.playCount));

  final deepCuts = List<Track>.from(shuffledPool)
    ..sort((a, b) => a.playCount.compareTo(b.playCount));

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

  final picks = <QuickPick>[
    ?makePick(
      id: 'for_you',
      title: 'For you',
      subtitle: recentTracks.isNotEmpty ? 'Plays & favorites' : 'Cold-start mix',
      ranked: forYouPool,
      preferredAlbums: recent,
    ),
    ?makePick(
      id: 'fresh',
      title: 'Fresh',
      subtitle: 'Newly added picks',
      ranked: freshPool,
      preferredAlbums: newest,
    ),
    ?makePick(
      id: 'rewind',
      title: 'Rewind',
      subtitle: 'Most-played rotation',
      ranked: [...frequentOrdered, ...shuffledPool],
      preferredAlbums: frequent,
    ),
    ?makePick(
      id: 'deep_cuts',
      title: 'Deep cuts',
      subtitle: 'Less-played gems',
      ranked: deepCuts,
      preferredAlbums: const [],
    ),
    ?makePick(
      id: 'chill_focus',
      title: 'Chill / Focus',
      subtitle: 'Mood & genre blend',
      ranked: chillPool,
      preferredAlbums: const [],
    ),
  ];

  if (picks.length <= 1) return picks;
  return picks;
}
