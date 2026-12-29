import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import '../desktop/discord_rpc_service.dart';
import 'subsonic_models.dart';

String _asStr(Object? value) => value == null ? '' : value.toString();

List<String> _asStrList(Object? value) {
  if (value is List) {
    return value
        .map((e) => e == null ? '' : e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }
  return const [];
}

int _asInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double _asDouble(Object? value, {double fallback = 0.0}) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

bool _asBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

// =============================================================================
// Listening Stats / Recap Models
// =============================================================================

@immutable
class StatsArtist {
  const StatsArtist({
    required this.id,
    required this.name,
    this.playCount = 0,
    this.durationSec = 0,
    this.coverArt = '',
  });

  final String id;
  final String name;
  final int playCount;
  final int durationSec;
  final String coverArt;

  factory StatsArtist.fromJson(Map<String, dynamic> json) => StatsArtist(
    id: _asStr(json['id']),
    name: _asStr(json['name']),
    playCount: _asInt(json['playCount']),
    durationSec: _asInt(json['durationSec']),
    coverArt: _asStr(json['coverArt']),
  );
}

@immutable
class StatsAlbum {
  const StatsAlbum({
    required this.id,
    required this.name,
    this.artist = '',
    this.playCount = 0,
    this.durationSec = 0,
    this.coverArt = '',
  });

  final String id;
  final String name;
  final String artist;
  final int playCount;
  final int durationSec;
  final String coverArt;

  factory StatsAlbum.fromJson(Map<String, dynamic> json) => StatsAlbum(
    id: _asStr(json['id']),
    name: _asStr(json['name']),
    artist: _asStr(json['artist']),
    playCount: _asInt(json['playCount']),
    durationSec: _asInt(json['durationSec']),
    coverArt: _asStr(json['coverArt']),
  );
}

@immutable
class StatsTrack {
  const StatsTrack({
    required this.id,
    required this.title,
    this.artist = '',
    this.album = '',
    this.playCount = 0,
    this.durationSec = 0,
    this.coverArt = '',
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final int playCount;
  final int durationSec;
  final String coverArt;

  factory StatsTrack.fromJson(Map<String, dynamic> json) => StatsTrack(
    id: _asStr(json['id']),
    title: _asStr(json['title']),
    artist: _asStr(json['artist']),
    album: _asStr(json['album']),
    playCount: _asInt(json['playCount']),
    durationSec: _asInt(json['durationSec']),
    coverArt: _asStr(json['coverArt']),
  );
}

@immutable
class StatsGenre {
  const StatsGenre({required this.genre, this.playCount = 0});

  final String genre;
  final int playCount;

  factory StatsGenre.fromJson(Map<String, dynamic> json) => StatsGenre(
    genre: _asStr(json['genre']),
    playCount: _asInt(json['playCount']),
  );
}

@immutable
class ListeningStats {
  const ListeningStats({
    this.range = '30d',
    this.totalPlays = 0,
    this.totalDurationSec = 0,
    this.uniqueTracks = 0,
    this.uniqueArtists = 0,
    this.uniqueAlbums = 0,
    this.topArtists = const [],
    this.topAlbums = const [],
    this.topTracks = const [],
    this.topGenres = const [],
  });

  final String range;
  final int totalPlays;
  final int totalDurationSec;
  final int uniqueTracks;
  final int uniqueArtists;
  final int uniqueAlbums;
  final List<StatsArtist> topArtists;
  final List<StatsAlbum> topAlbums;
  final List<StatsTrack> topTracks;
  final List<StatsGenre> topGenres;

  double get totalHours => totalDurationSec / 3600.0;

  factory ListeningStats.fromJson(Map<String, dynamic> json) {
    final rawArtists = json['topArtists'] as List<dynamic>? ?? const [];
    final rawAlbums = json['topAlbums'] as List<dynamic>? ?? const [];
    final rawTracks = json['topTracks'] as List<dynamic>? ?? const [];
    final rawGenres = json['topGenres'] as List<dynamic>? ?? const [];
    return ListeningStats(
      range: _asStr(json['range']).isEmpty ? '30d' : _asStr(json['range']),
      totalPlays: _asInt(json['totalPlays']),
      totalDurationSec: _asInt(json['totalDurationSec']),
      uniqueTracks: _asInt(json['uniqueTracks']),
      uniqueArtists: _asInt(json['uniqueArtists']),
      uniqueAlbums: _asInt(json['uniqueAlbums']),
      topArtists: rawArtists
          .whereType<Map<String, dynamic>>()
          .map(StatsArtist.fromJson)
          .toList(growable: false),
      topAlbums: rawAlbums
          .whereType<Map<String, dynamic>>()
          .map(StatsAlbum.fromJson)
          .toList(growable: false),
      topTracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(StatsTrack.fromJson)
          .toList(growable: false),
      topGenres: rawGenres
          .whereType<Map<String, dynamic>>()
          .map(StatsGenre.fromJson)
          .toList(growable: false),
    );
  }
}

// =============================================================================
// Smart Playlist Models
// =============================================================================

@immutable
class SmartPlaylistCondition {
  const SmartPlaylistCondition({
    required this.field,
    required this.op,
    this.value,
  });

  final String field;
  final String op;
  final Object? value;

  SmartPlaylistCondition copyWith({
    String? field,
    String? op,
    Object? value,
  }) => SmartPlaylistCondition(
    field: field ?? this.field,
    op: op ?? this.op,
    value: value ?? this.value,
  );

  factory SmartPlaylistCondition.fromJson(Map<String, dynamic> json) =>
      SmartPlaylistCondition(
        field: _asStr(json['field']),
        op: _asStr(json['op']),
        value: json['value'],
      );

  Map<String, dynamic> toJson() => {
    'field': field,
    'op': op,
    if (value != null) 'value': value,
  };
}

/// Alias for recursive nested rule groups inside [SmartPlaylistRules].
typedef SmartPlaylistRuleGroup = SmartPlaylistRules;

@immutable
class SmartPlaylistRules {
  const SmartPlaylistRules({
    this.match = 'all',
    this.conditions = const [],
    this.groups = const [],
  });

  final String match;
  final List<SmartPlaylistCondition> conditions;
  final List<SmartPlaylistRules> groups;

  SmartPlaylistRules copyWith({
    String? match,
    List<SmartPlaylistCondition>? conditions,
    List<SmartPlaylistRules>? groups,
  }) => SmartPlaylistRules(
    match: match ?? this.match,
    conditions: conditions ?? this.conditions,
    groups: groups ?? this.groups,
  );

  factory SmartPlaylistRules.fromJson(Map<String, dynamic> json) {
    final raw = json['conditions'] as List<dynamic>? ?? const [];
    final rawGroups = json['groups'] as List<dynamic>? ?? const [];
    final m = _asStr(json['match']);
    return SmartPlaylistRules(
      match: m == 'any' ? 'any' : 'all',
      conditions: raw
          .whereType<Map<String, dynamic>>()
          .map(SmartPlaylistCondition.fromJson)
          .toList(growable: false),
      groups: rawGroups
          .whereType<Map<String, dynamic>>()
          .map(SmartPlaylistRules.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
    'match': match,
    'conditions': [for (final c in conditions) c.toJson()],
    if (groups.isNotEmpty) 'groups': [for (final g in groups) g.toJson()],
  };
}

/// Renders a concise human-readable summary of a [SmartPlaylistRules] tree.
///
/// When [l10n] is provided, joiners, empty-rule text, field labels, and
/// operator labels are localized; when omitted, English defaults are used.
String summarizeSmartPlaylistRules(
  SmartPlaylistRules rules, {
  AppLocalizations? l10n,
}) {
  final joiner = rules.match == 'any'
      ? (l10n != null ? ' ${l10n.coreBSmartRuleOr} ' : ' OR ')
      : (l10n != null ? ' ${l10n.coreBSmartRuleAnd} ' : ' AND ');
  final parts = <String>[
    for (final c in rules.conditions) _formatSmartCondition(c, l10n: l10n),
    for (final g in rules.groups)
      if (g.conditions.isNotEmpty || g.groups.isNotEmpty)
        '(${summarizeSmartPlaylistRules(g, l10n: l10n)})',
  ];
  if (parts.isEmpty) return l10n?.coreBSmartRuleAllTracks ?? 'All tracks';
  return parts.join(joiner);
}

String _formatSmartCondition(
  SmartPlaylistCondition c, {
  AppLocalizations? l10n,
}) {
  final fieldLabel = l10n != null
      ? switch (c.field) {
          'genre' => l10n.tagEditorGenre,
          'artist' => l10n.librarySortArtist,
          'album' => l10n.librarySortAlbum,
          'title' => l10n.librarySortTitle,
          'year' => l10n.librarySortYear,
          'rating' => l10n.brwSortFieldRating,
          'starred' => l10n.brwRuleFieldStarred,
          'bpm' => l10n.trackInfoBpm,
          'energy' => l10n.brwRuleFieldEnergy,
          'brightness' => l10n.brwRuleFieldBrightness,
          'duration' => l10n.trackInfoDuration,
          'mood' => l10n.brwRuleFieldMood,
          'label' => l10n.brwRuleFieldRecordLabel,
          'format' => l10n.trackInfoFormat,
          'bitrate' => l10n.trackInfoBitrate,
          'lossless' => l10n.brwRuleFieldLossless,
          'playCount' => l10n.coreBSmartFieldPlays,
          'neverPlayed' => l10n.coreBSmartFieldNeverPlayed,
          'addedWithinDays' => l10n.coreBSmartFieldAddedWithinDays,
          'playedWithinDays' => l10n.coreBSmartFieldPlayedWithinDays,
          'sampleRate' => l10n.coreBSmartFieldSampleRate,
          'bitDepth' => l10n.coreBSmartFieldBitDepth,
          'hasLyrics' => l10n.coreBSmartFieldHasLyrics,
          'explicitStatus' => l10n.coreBSmartFieldExplicit,
          'inPlaylist' => l10n.coreBSmartFieldInPlaylist,
          'notInPlaylist' => l10n.coreBSmartFieldNotInPlaylist,
          'libraryId' => l10n.coreBSmartFieldLibrary,
          _ => c.field,
        }
      : switch (c.field) {
          'playCount' => 'plays',
          'neverPlayed' => 'never played',
          'addedWithinDays' => 'added within (days)',
          'playedWithinDays' => 'played within (days)',
          'sampleRate' => 'sample rate',
          'bitDepth' => 'bit depth',
          'hasLyrics' => 'has lyrics',
          'explicitStatus' => 'explicit',
          'inPlaylist' => 'in playlist',
          'notInPlaylist' => 'not in playlist',
          'libraryId' => 'library',
          _ => c.field,
        };
  final opLabel = switch (c.op) {
    'contains' => l10n?.brwOpContains ?? 'contains',
    'notContains' => l10n?.coreBSmartOpNotContains ?? 'not contains',
    'is' || 'eq' => '=',
    'isNot' || 'neq' => '!=',
    'startsWith' => l10n?.brwOpStartsWith ?? 'starts with',
    'endsWith' => l10n?.brwOpEndsWith ?? 'ends with',
    'gte' => '>=',
    'gt' => '>',
    'lte' => '<=',
    'lt' => '<',
    _ => c.op,
  };
  final valStr = c.value == null ? '' : c.value.toString();
  if (valStr.isEmpty) return '$fieldLabel $opLabel';
  return '$fieldLabel $opLabel $valStr';
}

@immutable
class SmartPlaylist {
  const SmartPlaylist({
    this.id = '',
    required this.name,
    this.comment = '',
    this.public = false,
    this.rules = const SmartPlaylistRules(),
    this.sortBy = 'random',
    this.maxItems = 50,
    this.songCount = 0,
    this.duration = 0,
  });

  final String id;
  final String name;
  final String comment;
  final bool public;
  final SmartPlaylistRules rules;
  final String sortBy;
  final int maxItems;
  final int songCount;
  final int duration;

  factory SmartPlaylist.fromJson(Map<String, dynamic> json) {
    final rawRules = json['rules'];
    return SmartPlaylist(
      id: _asStr(json['id']),
      name: _asStr(json['name']),
      comment: _asStr(json['comment']),
      public: _asBool(json['public']),
      rules: rawRules is Map<String, dynamic>
          ? SmartPlaylistRules.fromJson(rawRules)
          : const SmartPlaylistRules(),
      sortBy: _asStr(json['sortBy']).isEmpty ? 'random' : _asStr(json['sortBy']),
      maxItems: _asInt(json['maxItems'], fallback: 50),
      songCount: _asInt(json['songCount']),
      duration: _asInt(json['duration']),
    );
  }

  Map<String, dynamic> toJson() => {
    if (id.isNotEmpty) 'id': id,
    'name': name,
    'comment': comment,
    'public': public,
    'rules': rules.toJson(),
    'sortBy': sortBy,
    'maxItems': maxItems,
  };
}

@immutable
class SmartPlaylistPreview {
  const SmartPlaylistPreview({
    this.totalCount = 0,
    this.sampleTracks = const [],
  });

  final int totalCount;
  final List<Track> sampleTracks;

  factory SmartPlaylistPreview.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['sampleTracks'] as List<dynamic>? ?? const [];
    return SmartPlaylistPreview(
      totalCount: _asInt(json['totalCount']),
      sampleTracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class M3UImportResult {
  const M3UImportResult({
    this.ok = false,
    this.created = false,
    this.playlist,
    this.totalEntries = 0,
    this.matchedCount = 0,
    this.unmatchedCount = 0,
    this.unmatched = const [],
    this.tracks = const [],
  });

  final bool ok;
  final bool created;
  final Playlist? playlist;
  final int totalEntries;
  final int matchedCount;
  final int unmatchedCount;
  final List<String> unmatched;
  final List<Track> tracks;

  factory M3UImportResult.fromJson(Map<String, dynamic> json) {
    final rawPlaylist = json['playlist'];
    final rawUnmatched = json['unmatched'] as List<dynamic>? ?? const [];
    final rawTracks = json['tracks'] as List<dynamic>? ?? const [];
    return M3UImportResult(
      ok: _asBool(json['ok']),
      created: _asBool(json['created']),
      playlist: rawPlaylist is Map<String, dynamic>
          ? Playlist.fromJson(rawPlaylist)
          : null,
      totalEntries: _asInt(json['totalEntries']),
      matchedCount: _asInt(json['matchedCount']),
      unmatchedCount: _asInt(json['unmatchedCount']),
      unmatched: [
        for (final item in rawUnmatched)
          if (item != null && item.toString().isNotEmpty) item.toString(),
      ],
      tracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class OnzokuTranscodeStats {
  const OnzokuTranscodeStats({
    this.ffmpegReady = false,
    this.ffmpegPath = '',
    this.cacheDir = '',
    this.fileCount = 0,
    this.sizeBytes = 0,
    this.maxBytes = 0,
    this.maxConcurrent = 0,
  });

  final bool ffmpegReady;
  final String ffmpegPath;
  final String cacheDir;
  final int fileCount;
  final int sizeBytes;
  final int maxBytes;
  final int maxConcurrent;

  factory OnzokuTranscodeStats.fromJson(Map<String, dynamic> json) {
    final box =
        (json['onzokuTranscodeStats'] ?? json['transcodeStats'])
            as Map<String, dynamic>? ??
        json;
    return OnzokuTranscodeStats(
      ffmpegReady: _asBool(box['ffmpegReady']),
      ffmpegPath: _asStr(box['ffmpegPath']),
      cacheDir: _asStr(box['cacheDir']),
      fileCount: _asInt(box['fileCount']),
      sizeBytes: _asInt(box['sizeBytes']),
      maxBytes: _asInt(box['maxBytes']),
      maxConcurrent: _asInt(box['maxConcurrent']),
    );
  }
}

// =============================================================================
// Beets Tagger Models
// =============================================================================

@immutable
class TaggerConfig {
  const TaggerConfig({
    this.enabled = false,
    this.autoApplyThreshold = 0.90,
    this.reviewAll = false,
    this.pathTemplate = r'$albumartist/$album ($year)/$track - $title',
    this.singletonTemplate = r'$artist/$title',
    this.fetchArt = true,
    this.useAcoustID = true,
    this.acoustIDKey = '',
    this.organizeFiles = true,
  });

  final bool enabled;
  final double autoApplyThreshold;
  final bool reviewAll;
  final String pathTemplate;
  final String singletonTemplate;
  final bool fetchArt;
  final bool useAcoustID;
  final String acoustIDKey;
  final bool organizeFiles;

  TaggerConfig copyWith({
    bool? enabled,
    double? autoApplyThreshold,
    bool? reviewAll,
    String? pathTemplate,
    String? singletonTemplate,
    bool? fetchArt,
    bool? useAcoustID,
    String? acoustIDKey,
    bool? organizeFiles,
  }) => TaggerConfig(
    enabled: enabled ?? this.enabled,
    autoApplyThreshold: autoApplyThreshold ?? this.autoApplyThreshold,
    reviewAll: reviewAll ?? this.reviewAll,
    pathTemplate: pathTemplate ?? this.pathTemplate,
    singletonTemplate: singletonTemplate ?? this.singletonTemplate,
    fetchArt: fetchArt ?? this.fetchArt,
    useAcoustID: useAcoustID ?? this.useAcoustID,
    acoustIDKey: acoustIDKey ?? this.acoustIDKey,
    organizeFiles: organizeFiles ?? this.organizeFiles,
  );

  factory TaggerConfig.fromJson(Map<String, dynamic> json) => TaggerConfig(
    enabled: _asBool(json['enabled']),
    autoApplyThreshold: _asDouble(json['autoApplyThreshold'], fallback: 0.90),
    reviewAll: _asBool(json['reviewAll']),
    pathTemplate: _asStr(json['pathTemplate']).isEmpty
        ? r'$albumartist/$album ($year)/$track - $title'
        : _asStr(json['pathTemplate']),
    singletonTemplate: _asStr(json['singletonTemplate']).isEmpty
        ? r'$artist/$title'
        : _asStr(json['singletonTemplate']),
    fetchArt: _asBool(json['fetchArt'], fallback: true),
    useAcoustID: _asBool(json['useAcoustID'], fallback: true),
    acoustIDKey: _asStr(json['acoustIDKey']),
    organizeFiles: _asBool(json['organizeFiles'], fallback: true),
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'autoApplyThreshold': autoApplyThreshold,
    'reviewAll': reviewAll,
    'pathTemplate': pathTemplate,
    'singletonTemplate': singletonTemplate,
    'fetchArt': fetchArt,
    'useAcoustID': useAcoustID,
    if (acoustIDKey.isNotEmpty) 'acoustIDKey': acoustIDKey,
    'organizeFiles': organizeFiles,
  };
}

@immutable
class TaggerTemplatePreset {
  const TaggerTemplatePreset({
    required this.name,
    required this.template,
    this.description = '',
  });

  final String name;
  final String template;
  final String description;

  factory TaggerTemplatePreset.fromJson(Map<String, dynamic> json) =>
      TaggerTemplatePreset(
        name: _asStr(json['name']),
        template: _asStr(json['template']),
        description: _asStr(json['description']),
      );
}

@immutable
class TaggerLibraryInfo {
  const TaggerLibraryInfo({
    required this.id,
    required this.name,
    this.path = '',
  });

  final int id;
  final String name;
  final String path;

  factory TaggerLibraryInfo.fromJson(Map<String, dynamic> json) =>
      TaggerLibraryInfo(
        id: _asInt(json['id']),
        name: _asStr(json['name']),
        path: _asStr(json['path']),
      );
}

@immutable
class TaggerStatus {
  const TaggerStatus({
    this.installed = false,
    this.installing = false,
    this.pythonAvailable = false,
    this.fpcalcAvailable = false,
    this.beetsVersion = '',
    this.venvPath = '',
    this.installLog = '',
    this.lastError = '',
    this.config = const TaggerConfig(),
    this.pendingCount = 0,
    this.totalQueueCount = 0,
    this.presets = const [],
    this.libraries = const [],
  });

  final bool installed;
  final bool installing;
  final bool pythonAvailable;
  final bool fpcalcAvailable;
  final String beetsVersion;
  final String venvPath;
  final String installLog;
  final String lastError;
  final TaggerConfig config;
  final int pendingCount;
  final int totalQueueCount;
  final List<TaggerTemplatePreset> presets;
  final List<TaggerLibraryInfo> libraries;

  factory TaggerStatus.fromJson(Map<String, dynamic> json) {
    final statusMap = json['status'] is Map<String, dynamic>
        ? json['status'] as Map<String, dynamic>
        : json;
    final cfgMap = statusMap['config'] as Map<String, dynamic>?;
    final rawPresets = json['presets'] as List<dynamic>? ?? const [];
    final rawLibs = json['libraries'] as List<dynamic>? ?? const [];
    return TaggerStatus(
      installed: _asBool(statusMap['installed']),
      installing: _asBool(statusMap['installing']),
      pythonAvailable: _asBool(statusMap['pythonAvailable']),
      fpcalcAvailable: _asBool(statusMap['fpcalcAvailable']),
      beetsVersion: _asStr(statusMap['beetsVersion']),
      venvPath: _asStr(statusMap['venvPath']),
      installLog: _asStr(statusMap['installLog']),
      lastError: _asStr(statusMap['lastError']),
      config: cfgMap != null
          ? TaggerConfig.fromJson(cfgMap)
          : const TaggerConfig(),
      pendingCount: _asInt(statusMap['pendingCount']),
      totalQueueCount: _asInt(statusMap['totalQueueCount']),
      presets: rawPresets
          .whereType<Map<String, dynamic>>()
          .map(TaggerTemplatePreset.fromJson)
          .toList(growable: false),
      libraries: rawLibs
          .whereType<Map<String, dynamic>>()
          .map(TaggerLibraryInfo.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class TaggerTrackTags {
  const TaggerTrackTags({
    this.path = '',
    this.filename = '',
    this.title = '',
    this.artist = '',
    this.artists = const [],
    this.album = '',
    this.albumArtist = '',
    this.albumArtists = const [],
    this.genre = '',
    this.year = 0,
    this.track = 0,
    this.trackTotal = 0,
    this.disc = 0,
    this.discTotal = 0,
    this.duration = 0,
    this.format = '',
    this.mbRecordingId = '',
    this.mbReleaseId = '',
    this.mbReleaseGroupId = '',
    this.isrc = '',
    this.barcode = '',
    this.catalogNum = '',
    this.label = '',
  });

  final String path;
  final String filename;
  final String title;
  final String artist;
  final List<String> artists;
  final String album;
  final String albumArtist;
  final List<String> albumArtists;
  final String genre;
  final int year;
  final int track;
  final int trackTotal;
  final int disc;
  final int discTotal;
  final int duration;
  final String format;
  final String mbRecordingId;
  final String mbReleaseId;
  final String mbReleaseGroupId;
  final String isrc;
  final String barcode;
  final String catalogNum;
  final String label;

  factory TaggerTrackTags.fromJson(Map<String, dynamic> json) =>
      TaggerTrackTags(
        path: _asStr(json['path']),
        filename: _asStr(json['filename']),
        title: _asStr(json['title']),
        artist: _asStr(json['artist']),
        artists: _asStrList(json['artists']),
        album: _asStr(json['album']),
        albumArtist: _asStr(json['albumArtist']),
        albumArtists: _asStrList(json['albumArtists']),
        genre: _asStr(json['genre']),
        year: _asInt(json['year']),
        track: _asInt(json['track']),
        trackTotal: _asInt(json['trackTotal']),
        disc: _asInt(json['disc']),
        discTotal: _asInt(json['discTotal']),
        duration: _asInt(json['duration']),
        format: _asStr(json['format']),
        mbRecordingId: _asStr(json['mbRecordingId']),
        mbReleaseId: _asStr(json['mbReleaseId']),
        mbReleaseGroupId: _asStr(json['mbReleaseGroupId']),
        isrc: _asStr(json['isrc']),
        barcode: _asStr(json['barcode']),
        catalogNum: _asStr(json['catalogNum']),
        label: _asStr(json['label']),
      );

  TaggerTrackTags copyWith({
    String? path,
    String? filename,
    String? title,
    String? artist,
    List<String>? artists,
    String? album,
    String? albumArtist,
    List<String>? albumArtists,
    String? genre,
    int? year,
    int? track,
    int? trackTotal,
    int? disc,
    int? discTotal,
    int? duration,
    String? format,
    String? mbRecordingId,
    String? mbReleaseId,
    String? mbReleaseGroupId,
    String? isrc,
    String? barcode,
    String? catalogNum,
    String? label,
  }) => TaggerTrackTags(
    path: path ?? this.path,
    filename: filename ?? this.filename,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    artists: artists ?? this.artists,
    album: album ?? this.album,
    albumArtist: albumArtist ?? this.albumArtist,
    albumArtists: albumArtists ?? this.albumArtists,
    genre: genre ?? this.genre,
    year: year ?? this.year,
    track: track ?? this.track,
    trackTotal: trackTotal ?? this.trackTotal,
    disc: disc ?? this.disc,
    discTotal: discTotal ?? this.discTotal,
    duration: duration ?? this.duration,
    format: format ?? this.format,
    mbRecordingId: mbRecordingId ?? this.mbRecordingId,
    mbReleaseId: mbReleaseId ?? this.mbReleaseId,
    mbReleaseGroupId: mbReleaseGroupId ?? this.mbReleaseGroupId,
    isrc: isrc ?? this.isrc,
    barcode: barcode ?? this.barcode,
    catalogNum: catalogNum ?? this.catalogNum,
    label: label ?? this.label,
  );

  Map<String, dynamic> toJson() => {
    if (path.isNotEmpty) 'path': path,
    if (filename.isNotEmpty) 'filename': filename,
    'title': title,
    'artist': artist,
    if (artists.isNotEmpty) 'artists': artists,
    'album': album,
    'albumArtist': albumArtist,
    if (albumArtists.isNotEmpty) 'albumArtists': albumArtists,
    'genre': genre,
    'year': year,
    'track': track,
    'trackTotal': trackTotal,
    'disc': disc,
    'discTotal': discTotal,
    'duration': duration,
    if (format.isNotEmpty) 'format': format,
    if (mbRecordingId.isNotEmpty) 'mbRecordingId': mbRecordingId,
    if (mbReleaseId.isNotEmpty) 'mbReleaseId': mbReleaseId,
    if (mbReleaseGroupId.isNotEmpty) 'mbReleaseGroupId': mbReleaseGroupId,
    if (isrc.isNotEmpty) 'isrc': isrc,
    if (barcode.isNotEmpty) 'barcode': barcode,
    if (catalogNum.isNotEmpty) 'catalogNum': catalogNum,
    if (label.isNotEmpty) 'label': label,
  };
}

@immutable
class TaggerTrackMatch {
  const TaggerTrackMatch({
    required this.sourcePath,
    this.before = const TaggerTrackTags(),
    this.after = const TaggerTrackTags(),
    this.destPath = '',
    this.distance = 0.0,
  });

  final String sourcePath;
  final TaggerTrackTags before;
  final TaggerTrackTags after;
  final String destPath;
  final double distance;

  factory TaggerTrackMatch.fromJson(Map<String, dynamic> json) =>
      TaggerTrackMatch(
        sourcePath: _asStr(json['sourcePath']),
        before: json['before'] is Map<String, dynamic>
            ? TaggerTrackTags.fromJson(json['before'] as Map<String, dynamic>)
            : const TaggerTrackTags(),
        after: json['after'] is Map<String, dynamic>
            ? TaggerTrackTags.fromJson(json['after'] as Map<String, dynamic>)
            : const TaggerTrackTags(),
        destPath: _asStr(json['destPath']),
        distance: _asDouble(json['distance']),
      );

  Map<String, dynamic> toJson() => {
    'sourcePath': sourcePath,
    'before': before.toJson(),
    'after': after.toJson(),
    if (destPath.isNotEmpty) 'destPath': destPath,
    'distance': distance,
  };
}

@immutable
class TaggerCandidate {
  const TaggerCandidate({
    required this.id,
    this.dataSource = '',
    this.album = '',
    this.artist = '',
    this.year = 0,
    this.country = '',
    this.media = '',
    this.label = '',
    this.trackCount = 0,
    this.confidence = 0.0,
    this.distance = 0.0,
    this.coverUrl = '',
    this.tracks = const [],
  });

  final String id;
  final String dataSource;
  final String album;
  final String artist;
  final int year;
  final String country;
  final String media;
  final String label;
  final int trackCount;
  final double confidence;
  final double distance;
  final String coverUrl;
  final List<TaggerTrackMatch> tracks;

  /// Normalized 0..100 match confidence percentage.
  ///
  /// Onzoku reports `confidence` on a `0..100` scale (e.g. `21.21` or `99.99`),
  /// whereas legacy callers or fixtures may pass a `0..1` fraction (e.g. `0.95`
  /// with `distance: 0.05` or `0.0`).
  int get confidencePercent {
    if (confidence <= 0) return 0;
    if (confidence > 1.0) return confidence.round().clamp(0, 100);
    if (distance >= 0.99) return confidence.round().clamp(0, 100);
    return (confidence * 100).round().clamp(0, 100);
  }

  factory TaggerCandidate.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'] as List<dynamic>? ?? const [];
    return TaggerCandidate(
      id: _asStr(json['id']),
      dataSource: _asStr(json['dataSource']),
      album: _asStr(json['album']),
      artist: _asStr(json['artist']),
      year: _asInt(json['year']),
      country: _asStr(json['country']),
      media: _asStr(json['media']),
      label: _asStr(json['label']),
      trackCount: _asInt(json['trackCount']),
      confidence: _asDouble(json['confidence']),
      distance: _asDouble(json['distance']),
      coverUrl: _asStr(json['coverUrl']),
      tracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(TaggerTrackMatch.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (dataSource.isNotEmpty) 'dataSource': dataSource,
    'album': album,
    'artist': artist,
    'year': year,
    if (country.isNotEmpty) 'country': country,
    if (media.isNotEmpty) 'media': media,
    if (label.isNotEmpty) 'label': label,
    'trackCount': trackCount,
    'confidence': confidence,
    'distance': distance,
    if (coverUrl.isNotEmpty) 'coverUrl': coverUrl,
    if (tracks.isNotEmpty) 'tracks': [for (final t in tracks) t.toJson()],
  };
}

final RegExp _mbUuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Parses a bare MusicBrainz UUID or a pasted MusicBrainz release/recording URL
/// (`https://musicbrainz.org/release/<uuid>` or
/// `https://musicbrainz.org/recording/<uuid>`, with optional trailing paths,
/// query parameters, or fragments) into `({String? kind, String id})`.
///
/// Returns `null` if [input] is empty or not a recognized UUID / MusicBrainz URL.
({String? kind, String id})? extractMusicBrainzId(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  if (_mbUuidPattern.hasMatch(trimmed)) {
    return (kind: null, id: trimmed.toLowerCase());
  }

  final lower = trimmed.toLowerCase();
  final hasScheme =
      lower.startsWith('http://') || lower.startsWith('https://');
  final uri = Uri.tryParse(hasScheme ? trimmed : 'https://$trimmed');
  if (uri == null || uri.host.isEmpty) return null;

  final host = uri.host.toLowerCase();
  if (host != 'musicbrainz.org' && !host.endsWith('.musicbrainz.org')) {
    return null;
  }

  final segments = [
    for (final s in uri.pathSegments)
      if (s.isNotEmpty) s,
  ];
  if (segments.length < 2) return null;

  final kind = segments[0].toLowerCase();
  if (kind != 'release' && kind != 'recording') return null;

  final id = segments[1];
  if (!_mbUuidPattern.hasMatch(id)) return null;

  return (kind: kind, id: id.toLowerCase());
}

@immutable
class TaggerQueueItem {
  const TaggerQueueItem({
    required this.id,
    this.createdAt = '',
    this.updatedAt = '',
    this.status = 'pending_review',
    this.libraryId = 0,
    this.sourceDir = '',
    this.isLibraryItem = false,
    this.label = '',
    this.files = const [],
    this.currentTags = const [],
    this.candidates = const [],
    this.selectedCandidateId = '',
    this.appliedPaths = const [],
    this.error = '',
  });

  final String id;
  final String createdAt;
  final String updatedAt;
  final String status;
  final int libraryId;
  final String sourceDir;
  final bool isLibraryItem;
  final String label;
  final List<String> files;
  final List<TaggerTrackTags> currentTags;
  final List<TaggerCandidate> candidates;
  final String selectedCandidateId;
  final List<String> appliedPaths;
  final String error;

  TaggerCandidate? get bestCandidate {
    if (candidates.isEmpty) return null;
    if (selectedCandidateId.isNotEmpty) {
      for (final c in candidates) {
        if (c.id == selectedCandidateId) return c;
      }
    }
    return candidates.first;
  }

  factory TaggerQueueItem.fromJson(Map<String, dynamic> json) {
    final rawFiles = json['files'] as List<dynamic>? ?? const [];
    final rawCurrent = json['currentTags'] as List<dynamic>? ?? const [];
    final rawCandidates = json['candidates'] as List<dynamic>? ?? const [];
    final rawApplied = json['appliedPaths'] as List<dynamic>? ?? const [];
    return TaggerQueueItem(
      id: _asStr(json['id']),
      createdAt: _asStr(json['createdAt']),
      updatedAt: _asStr(json['updatedAt']),
      status: _asStr(json['status']),
      libraryId: _asInt(json['libraryId']),
      sourceDir: _asStr(json['sourceDir']),
      isLibraryItem: _asBool(json['isLibraryItem']),
      label: _asStr(json['label']),
      files: rawFiles.map(_asStr).where((s) => s.isNotEmpty).toList(growable: false),
      currentTags: rawCurrent
          .whereType<Map<String, dynamic>>()
          .map(TaggerTrackTags.fromJson)
          .toList(growable: false),
      candidates: rawCandidates
          .whereType<Map<String, dynamic>>()
          .map(TaggerCandidate.fromJson)
          .toList(growable: false),
      selectedCandidateId: _asStr(json['selectedCandidateId']),
      appliedPaths: rawApplied
          .map(_asStr)
          .where((s) => s.isNotEmpty)
          .toList(growable: false),
      error: _asStr(json['error']),
    );
  }
}

@immutable
class TaggerPathPreview {
  const TaggerPathPreview({required this.template, this.samples = const []});

  final String template;
  final List<String> samples;

  factory TaggerPathPreview.fromJson(Map<String, dynamic> json) {
    final rawSamples = json['samples'] as List<dynamic>? ?? const [];
    return TaggerPathPreview(
      template: _asStr(json['template']),
      samples: rawSamples
          .map(_asStr)
          .where((s) => s.isNotEmpty)
          .toList(growable: false),
    );
  }
}

// =============================================================================
// Onzoku Runtime Server Settings
// =============================================================================

@immutable
class OnzokuRuntimeSettings {
  const OnzokuRuntimeSettings({
    this.publicUrl = '',
    this.federationEnabled = false,
    this.federationAllowPrivate = false,
    this.federationCacheMB = 256,
    this.watchEnabled = false,
    this.watchDebounceSeconds = 5,
    this.scanInterval = '',
    this.computeReplayGain = true,
    this.uploadFolder = '',
    this.logLevel = 'info',
  });

  final String publicUrl;
  final bool federationEnabled;
  final bool federationAllowPrivate;
  final int federationCacheMB;
  final bool watchEnabled;
  final int watchDebounceSeconds;
  final String scanInterval;
  final bool computeReplayGain;
  final String uploadFolder;
  final String logLevel;

  static const List<String> validLogLevels = <String>[
    'debug',
    'info',
    'warn',
    'error',
  ];

  OnzokuRuntimeSettings copyWith({
    String? publicUrl,
    bool? federationEnabled,
    bool? federationAllowPrivate,
    int? federationCacheMB,
    bool? watchEnabled,
    int? watchDebounceSeconds,
    String? scanInterval,
    bool? computeReplayGain,
    String? uploadFolder,
    String? logLevel,
  }) => OnzokuRuntimeSettings(
    publicUrl: publicUrl ?? this.publicUrl,
    federationEnabled: federationEnabled ?? this.federationEnabled,
    federationAllowPrivate:
        federationAllowPrivate ?? this.federationAllowPrivate,
    federationCacheMB: federationCacheMB ?? this.federationCacheMB,
    watchEnabled: watchEnabled ?? this.watchEnabled,
    watchDebounceSeconds: watchDebounceSeconds ?? this.watchDebounceSeconds,
    scanInterval: scanInterval ?? this.scanInterval,
    computeReplayGain: computeReplayGain ?? this.computeReplayGain,
    uploadFolder: uploadFolder ?? this.uploadFolder,
    logLevel: logLevel ?? this.logLevel,
  );

  factory OnzokuRuntimeSettings.fromJson(Map<String, dynamic> json) {
    final rawLevel = _asStr(json['logLevel']).trim().toLowerCase();
    final level = validLogLevels.contains(rawLevel) ? rawLevel : 'info';
    return OnzokuRuntimeSettings(
      publicUrl: json['publicUrl'] as String? ?? '',
      federationEnabled: _asBool(json['federationEnabled']),
      federationAllowPrivate: _asBool(json['federationAllowPrivate']),
      federationCacheMB: _asInt(json['federationCacheMB'], fallback: 256),
      watchEnabled: _asBool(json['watchEnabled']),
      watchDebounceSeconds: _asInt(json['watchDebounceSeconds'], fallback: 5),
      scanInterval: _asStr(json['scanInterval']),
      computeReplayGain: _asBool(json['computeReplayGain'], fallback: true),
      uploadFolder: _asStr(json['uploadFolder']),
      logLevel: level,
    );
  }

  Map<String, dynamic> toJson() => {
    'publicUrl': publicUrl,
    'federationEnabled': federationEnabled,
    'federationAllowPrivate': federationAllowPrivate,
    'federationCacheMB': federationCacheMB,
    'watchEnabled': watchEnabled,
    'watchDebounceSeconds': watchDebounceSeconds,
    'scanInterval': scanInterval,
    'computeReplayGain': computeReplayGain,
    'uploadFolder': uploadFolder,
    'logLevel': logLevel,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OnzokuRuntimeSettings &&
          publicUrl == other.publicUrl &&
          federationEnabled == other.federationEnabled &&
          federationAllowPrivate == other.federationAllowPrivate &&
          federationCacheMB == other.federationCacheMB &&
          watchEnabled == other.watchEnabled &&
          watchDebounceSeconds == other.watchDebounceSeconds &&
          scanInterval == other.scanInterval &&
          computeReplayGain == other.computeReplayGain &&
          uploadFolder == other.uploadFolder &&
          logLevel == other.logLevel;

  @override
  int get hashCode => Object.hash(
    publicUrl,
    federationEnabled,
    federationAllowPrivate,
    federationCacheMB,
    watchEnabled,
    watchDebounceSeconds,
    scanInterval,
    computeReplayGain,
    uploadFolder,
    logLevel,
  );
}

// =============================================================================
// Onzoku Sonic Analyzer Models
// =============================================================================

@immutable
class SonicMoodCount {
  const SonicMoodCount({required this.mood, required this.count});

  final String mood;
  final int count;

  factory SonicMoodCount.fromJson(Map<String, dynamic> json) => SonicMoodCount(
    mood: _asStr(json['mood']),
    count: _asInt(json['count']),
  );
}

@immutable
class SonicLibraryStats {
  const SonicLibraryStats({
    this.analyzedCount = 0,
    this.totalCount = 0,
    this.avgBpm = 0.0,
    this.minBpm = 0.0,
    this.maxBpm = 0.0,
    this.avgEnergy = 0.0,
    this.avgBrightness = 0.0,
    this.moodCounts = const [],
  });

  final int analyzedCount;
  final int totalCount;
  final double avgBpm;
  final double minBpm;
  final double maxBpm;
  final double avgEnergy;
  final double avgBrightness;
  final List<SonicMoodCount> moodCounts;

  factory SonicLibraryStats.fromJson(Map<String, dynamic> json) {
    final rawMoods = json['moodCounts'] as List<dynamic>? ?? const [];
    return SonicLibraryStats(
      analyzedCount: _asInt(json['analyzedCount']),
      totalCount: _asInt(json['totalCount']),
      avgBpm: _asDouble(json['avgBpm']),
      minBpm: _asDouble(json['minBpm']),
      maxBpm: _asDouble(json['maxBpm']),
      avgEnergy: _asDouble(json['avgEnergy']),
      avgBrightness: _asDouble(json['avgBrightness']),
      moodCounts: rawMoods
          .whereType<Map<String, dynamic>>()
          .map(SonicMoodCount.fromJson)
          .where((m) => m.mood.isNotEmpty)
          .toList(growable: false),
    );
  }
}

@immutable
class OnzokuSonicStatus {
  const OnzokuSonicStatus({
    this.installed = false,
    this.installing = false,
    this.pythonAvailable = false,
    this.ffmpegAvailable = false,
    this.enabled = false,
    this.autoAnalyze = false,
    this.running = false,
    this.analyzed = 0,
    this.total = 0,
    this.currentTrack = '',
    this.lastError = '',
    this.installLog = '',
    this.workers = 1,
    this.maxWorkers = 1,
    this.stats,
  });

  final bool installed;
  final bool installing;
  final bool pythonAvailable;
  final bool ffmpegAvailable;
  final bool enabled;
  final bool autoAnalyze;
  final bool running;
  final int analyzed;
  final int total;
  final String currentTrack;
  final String lastError;
  final String installLog;
  final int workers;
  final int maxWorkers;
  final SonicLibraryStats? stats;

  factory OnzokuSonicStatus.fromJson(Map<String, dynamic> j) {
    final rawStats = j['stats'];
    final maxW = _asInt(j['maxWorkers'], fallback: 1);
    final w = _asInt(j['workers'], fallback: 1);
    return OnzokuSonicStatus(
      installed: _asBool(j['installed']),
      installing: _asBool(j['installing']),
      pythonAvailable: _asBool(j['pythonAvailable']),
      ffmpegAvailable: _asBool(j['ffmpegAvailable']),
      enabled: _asBool(j['enabled']),
      autoAnalyze: _asBool(j['autoAnalyze']),
      running: _asBool(j['running']),
      analyzed: _asInt(j['analyzed']),
      total: _asInt(j['total']),
      currentTrack: _asStr(j['currentTrack']),
      lastError: _asStr(j['lastError']),
      installLog: _asStr(j['installLog']),
      workers: w < 1 ? 1 : w,
      maxWorkers: maxW < 1 ? 1 : maxW,
      stats: rawStats is Map<String, dynamic>
          ? SonicLibraryStats.fromJson(rawStats)
          : null,
    );
  }
}

// =============================================================================
// Self-Service Account & One-Time Invite Models
// =============================================================================

@immutable
class OnzokuAccountInfo {
  const OnzokuAccountInfo({
    required this.username,
    this.email = '',
    this.adminRole = false,
    this.settingsRole = false,
  });

  final String username;
  final String email;
  final bool adminRole;
  final bool settingsRole;

  factory OnzokuAccountInfo.fromJson(Map<String, dynamic> json) {
    final box = json['account'] is Map<String, dynamic>
        ? json['account'] as Map<String, dynamic>
        : json;
    return OnzokuAccountInfo(
      username: _asStr(box['username']),
      email: _asStr(box['email']),
      adminRole: _asBool(box['adminRole']),
      settingsRole: _asBool(box['settingsRole']),
    );
  }
}

@immutable
class OnzokuUserInviteResult {
  const OnzokuUserInviteResult({
    required this.token,
    required this.username,
    this.kind = 'invite',
    this.expiresAt = '',
    this.inviteUrl = '',
  });

  final String token;
  final String username;
  final String kind;
  final String expiresAt;
  final String inviteUrl;

  bool get isReset {
    final k = kind.toLowerCase();
    return k == 'reset' || k == 'password_reset';
  }

  factory OnzokuUserInviteResult.fromJson(
    Map<String, dynamic> json, {
    String defaultKind = 'invite',
  }) {
    final box = json['invite'] is Map<String, dynamic>
        ? json['invite'] as Map<String, dynamic>
        : json;
    final rawKind = _asStr(box['kind']).isNotEmpty
        ? _asStr(box['kind'])
        : _asStr(box['type']);
    final inviteUrl = _asStr(box['inviteUrl']).isNotEmpty
        ? _asStr(box['inviteUrl'])
        : (_asStr(box['url']).isNotEmpty
              ? _asStr(box['url'])
              : _asStr(box['path']));
    return OnzokuUserInviteResult(
      token: _asStr(box['token']),
      username: _asStr(box['username']),
      kind: rawKind.isEmpty ? defaultKind : rawKind,
      expiresAt: _asStr(box['expiresAt']).isNotEmpty
          ? _asStr(box['expiresAt'])
          : _asStr(box['expires']),
      inviteUrl: inviteUrl,
    );
  }
}

@immutable
class OnzokuInviteInfo {
  const OnzokuInviteInfo({
    required this.username,
    this.email = '',
    this.kind = 'invite',
    this.expiresAt = '',
    this.serverName = '',
  });

  final String username;
  final String email;
  final String kind;
  final String expiresAt;
  final String serverName;

  bool get isReset {
    final k = kind.toLowerCase();
    return k == 'reset' || k == 'password_reset';
  }

  factory OnzokuInviteInfo.fromJson(Map<String, dynamic> json) {
    final box = json['invite'] is Map<String, dynamic>
        ? json['invite'] as Map<String, dynamic>
        : json;
    final rawKind = _asStr(box['kind']).isNotEmpty
        ? _asStr(box['kind'])
        : _asStr(box['type']);
    return OnzokuInviteInfo(
      username: _asStr(box['username']),
      email: _asStr(box['email']),
      kind: rawKind.isEmpty ? 'invite' : rawKind,
      expiresAt: _asStr(box['expiresAt']).isNotEmpty
          ? _asStr(box['expiresAt'])
          : _asStr(box['expires']),
      serverName: _asStr(box['serverName']),
    );
  }
}

// =============================================================================
// Onzoku Server-Side Discord Presence & QR Login Models
// =============================================================================

/// Per-user server-side Discord Rich Presence configuration returned by Onzoku
/// (`/rest/onzoku/user/discord-presence`).
@immutable
class OnzokuDiscordPresenceConfig {
  const OnzokuDiscordPresenceConfig({
    this.enabled = false,
    this.hasToken = false,
    this.showSessionParty = true,
    this.showWhenPaused = true,
    this.displayType = 0,
    this.activityType = 2,
    this.showTimestamps = true,
    this.imagePriority = 'server',
    this.clientId = DiscordRpcConfig.defaultClientId,
    this.status = 'disabled',
    this.lastError = '',
    this.connectedSince = 0,
  });

  final bool enabled;
  final bool hasToken;
  final bool showSessionParty;
  final bool showWhenPaused;
  final int displayType;
  final int activityType;
  final bool showTimestamps;
  final String imagePriority;
  final String clientId;
  final String status;
  final String lastError;
  final int connectedSince;

  String get effectiveClientId =>
      clientId.trim().isEmpty ? DiscordRpcConfig.defaultClientId : clientId.trim();

  DiscordImagePriority get effectiveImagePriority =>
      DiscordImagePriority.fromId(imagePriority);

  OnzokuDiscordPresenceConfig copyWith({
    bool? enabled,
    bool? hasToken,
    bool? showSessionParty,
    bool? showWhenPaused,
    int? displayType,
    int? activityType,
    bool? showTimestamps,
    String? imagePriority,
    String? clientId,
    String? status,
    String? lastError,
    int? connectedSince,
  }) => OnzokuDiscordPresenceConfig(
    enabled: enabled ?? this.enabled,
    hasToken: hasToken ?? this.hasToken,
    showSessionParty: showSessionParty ?? this.showSessionParty,
    showWhenPaused: showWhenPaused ?? this.showWhenPaused,
    displayType: displayType ?? this.displayType,
    activityType: activityType ?? this.activityType,
    showTimestamps: showTimestamps ?? this.showTimestamps,
    imagePriority: imagePriority ?? this.imagePriority,
    clientId: clientId ?? this.clientId,
    status: status ?? this.status,
    lastError: lastError ?? this.lastError,
    connectedSince: connectedSince ?? this.connectedSince,
  );

  factory OnzokuDiscordPresenceConfig.fromJson(Map<String, dynamic> json) {
    final box =
        (json['discordPresence'] ?? json['onzokuDiscordPresence'])
            as Map<String, dynamic>? ??
        json;
    final enabled = _asBool(box['enabled']);
    final rawStatus = _asStr(box['status']).trim();
    final rawPriority = _asStr(box['imagePriority']).trim();
    final rawClientId = _asStr(box['clientId']).trim();
    return OnzokuDiscordPresenceConfig(
      enabled: enabled,
      hasToken: _asBool(box['hasToken']),
      showSessionParty: _asBool(box['showSessionParty'], fallback: true),
      showWhenPaused: _asBool(box['showWhenPaused'], fallback: true),
      displayType: _asInt(box['displayType'], fallback: 0),
      activityType: _asInt(box['activityType'], fallback: 2),
      showTimestamps: _asBool(box['showTimestamps'], fallback: true),
      imagePriority: rawPriority.isEmpty ? 'server' : rawPriority,
      clientId: rawClientId.isEmpty
          ? DiscordRpcConfig.defaultClientId
          : rawClientId,
      status: rawStatus.isNotEmpty
          ? rawStatus
          : (enabled ? 'idle' : 'disabled'),
      lastError: _asStr(box['lastError']).trim(),
      connectedSince: _asInt(box['connectedSince']),
    );
  }
}

/// Ephemeral Discord Remote Auth (QR Login) session state returned by Onzoku
/// (`/rest/onzoku/discordPresence/qr/{start,status,cancel}`).
@immutable
class OnzokuDiscordQrSession {
  const OnzokuDiscordQrSession({
    required this.sessionId,
    this.qrUrl = '',
    this.status = 'pending',
    this.username = '',
    this.error = '',
    this.expiresAt = '',
  });

  final String sessionId;
  final String qrUrl;
  final String status;
  final String username;
  final String error;
  final String expiresAt;

  bool get isTerminal {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'done':
      case 'connected':
      case 'expired':
      case 'cancelled':
      case 'canceled':
      case 'error':
      case 'failed':
        return true;
      default:
        return false;
    }
  }

  bool get isCompleted {
    final s = status.toLowerCase();
    return s == 'completed' || s == 'done' || s == 'connected';
  }

  factory OnzokuDiscordQrSession.fromJson(Map<String, dynamic> json) {
    final box = json['discordQr'] is Map<String, dynamic>
        ? json['discordQr'] as Map<String, dynamic>
        : json;
    final rawStatus = _asStr(box['status']).trim();
    return OnzokuDiscordQrSession(
      sessionId: _asStr(box['sessionId']).trim(),
      qrUrl: _asStr(box['qrUrl']).trim(),
      status: rawStatus.isEmpty ? 'pending' : rawStatus,
      username: _asStr(box['username']).trim(),
      error: _asStr(box['error']).trim(),
      expiresAt: _asStr(box['expiresAt']).trim(),
    );
  }
}

// =============================================================================
// Onzoku TV / Device Pairing Models
// =============================================================================

/// Response from `POST /rest/onzoku/devicePair/start`.
@immutable
class DevicePairStartResponse {
  const DevicePairStartResponse({
    required this.code,
    required this.pollToken,
    this.expiresAt = '',
    this.approveUrl = '',
  });

  final String code;
  final String pollToken;
  final String expiresAt;
  final String approveUrl;

  factory DevicePairStartResponse.fromJson(Map<String, dynamic> json) {
    final box = json['devicePair'] is Map<String, dynamic>
        ? json['devicePair'] as Map<String, dynamic>
        : json;
    return DevicePairStartResponse(
      code: _asStr(box['code']).trim(),
      pollToken: _asStr(box['pollToken']).trim(),
      expiresAt: _asStr(box['expiresAt']).trim(),
      approveUrl: _asStr(box['approveUrl']).trim(),
    );
  }
}

/// Response from `GET /rest/onzoku/devicePair/poll`.
@immutable
class DevicePairPollResponse {
  const DevicePairPollResponse({
    this.status = 'pending',
    this.username = '',
    this.apiKey = '',
    this.label = '',
    this.serverName = '',
  });

  final String status;
  final String username;
  final String apiKey;
  final String label;
  final String serverName;

  bool get isApproved {
    final s = status.toLowerCase();
    return s == 'approved' || s == 'completed' || s == 'paired';
  }

  bool get isExpired => status.toLowerCase() == 'expired';

  bool get isTerminal {
    final s = status.toLowerCase();
    return isApproved ||
        isExpired ||
        s == 'cancelled' ||
        s == 'canceled' ||
        s == 'denied';
  }

  factory DevicePairPollResponse.fromJson(Map<String, dynamic> json) {
    final box = json['devicePair'] is Map<String, dynamic>
        ? json['devicePair'] as Map<String, dynamic>
        : json;
    final rawStatus = _asStr(box['status']).trim();
    return DevicePairPollResponse(
      status: rawStatus.isEmpty ? 'pending' : rawStatus,
      username: _asStr(box['username']).trim(),
      apiKey: _asStr(box['apiKey']).trim(),
      label: _asStr(box['label']).trim(),
      serverName: _asStr(box['serverName']).trim(),
    );
  }
}
