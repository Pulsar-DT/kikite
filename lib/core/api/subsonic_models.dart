import 'package:flutter/foundation.dart';

/// Auth credential strategies supported across all platforms.
enum AuthMode {
  apiKey('apiKey', 'API Token'),
  token('token', 'Username & Password'),
  legacy('legacy', 'Legacy u/p'),
  local('local', 'Local Folders');

  const AuthMode(this.id, this.label);
  final String id;
  final String label;

  static AuthMode fromId(String? id) => values.firstWhere(
    (e) => e.id == id,
    orElse: () => AuthMode.apiKey,
  );
}

/// Backwards-compatible alias for [ServerConfig].
typedef ServerProfile = ServerConfig;

bool _stringMapsEqual(Map<String, String> a, Map<String, String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

/// Configured server profile persisted in Drift.
@immutable
class ServerConfig {
  static const String localServerId = 'local-library';
  static const String localBaseUrl = 'local://library';

  static ServerConfig localProfile({String name = 'Local Music'}) =>
      ServerConfig(
        id: localServerId,
        name: name,
        baseUrl: localBaseUrl,
        authMode: AuthMode.local,
        credential: '',
        isActive: true,
        serverType: 'local',
        serverVersion: '1.0',
      );

  const ServerConfig({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.authMode,
    required this.credential,
    this.username = '',
    this.isActive = false,
    this.isAdmin = false,
    this.serverType = '',
    this.serverVersion = '',
    this.onzokuVersion = '',
    this.extensions = const [],
    this.localUrl,
    this.customHeaders = const {},
    this.allowSelfSignedCert = false,
    this.resolvedBaseUrl,
  });

  final String id;
  final String name;
  final String baseUrl;
  final AuthMode authMode;
  final String username;
  final String credential;
  final bool isActive;
  final bool isAdmin;
  final String serverType;
  final String serverVersion;
  final String onzokuVersion;
  final List<OpenSubsonicExtension> extensions;

  /// Optional LAN URL (e.g. `http://192.168.1.50:4100`) preferred when
  /// reachable on the local network before failing back to [baseUrl].
  final String? localUrl;

  /// Optional custom HTTP headers sent on API, stream, download, and cover
  /// requests (e.g. Cloudflare Access or reverse-proxy auth headers).
  final Map<String, String> customHeaders;

  /// Opt-in trust for self-signed / custom-CA TLS certificates strictly for
  /// this server's configured hostnames on IO platforms.
  final bool allowSelfSignedCert;

  /// Runtime-resolved base URL (LAN or WAN) computed by `ServerUrlResolver`.
  /// Never persisted; [baseUrl] always holds the canonical WAN URL.
  final String? resolvedBaseUrl;

  /// Active URL to use for HTTP requests, falling back to [baseUrl].
  String get effectiveBaseUrl {
    final resolved = resolvedBaseUrl?.trim();
    if (resolved != null && resolved.isNotEmpty) return resolved;
    return baseUrl;
  }

  /// Trimmed [localUrl] without trailing slashes, or `null` if blank.
  String? get normalizedLocalUrl {
    var trimmed = localUrl?.trim() ?? '';
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.isEmpty) return null;
    return trimmed;
  }

  /// Whether the active runtime URL currently points to [localUrl].
  bool get isUsingLocalUrl {
    final local = normalizedLocalUrl;
    final resolved = resolvedBaseUrl?.trim();
    if (local == null || resolved == null || resolved.isEmpty) return false;
    return resolved == local;
  }

  bool get isLocal =>
      authMode == AuthMode.local || serverType.toLowerCase() == 'local';

  bool get isOnzoku =>
      onzokuVersion.isNotEmpty ||
      extensions.any((e) {
        final lower = e.name.toLowerCase();
        return lower == 'onzoku' || lower == 'onzoku/v1';
      }) ||
      serverType.toLowerCase().contains('onzoku');

  ServerCapabilities get capabilities =>
      ServerCapabilities.fromExtensions(extensions);

  bool get supportsSharedSessions => capabilities.sharedSessions;
  bool get supportsFederatedSessions => capabilities.federatedSessions;

  bool supportsExtension(String name, {int? minVersion}) {
    for (final ext in extensions) {
      if (ext.name.toLowerCase() == name.toLowerCase()) {
        if (minVersion == null) return true;
        return ext.versions.any((v) => v >= minVersion);
      }
    }
    return false;
  }

  /// Returns whether extension [name] (optionally >= [minVersion]) is enabled.
  /// When [extensions] is empty (classic server without `getOpenSubsonicExtensions`),
  /// returns [fallbackWhenEmpty].
  bool extensionEnabledFor(
    String name, {
    int? minVersion,
    bool fallbackWhenEmpty = true,
  }) {
    if (extensions.isEmpty) return fallbackWhenEmpty;
    return supportsExtension(name, minVersion: minVersion);
  }

  /// Sole gate for the native Server admin surface.
  bool get canOpenAdmin => isOnzoku && isAdmin;

  ServerConfig copyWith({
    String? id,
    String? name,
    String? baseUrl,
    AuthMode? authMode,
    String? username,
    String? credential,
    bool? isActive,
    bool? isAdmin,
    String? serverType,
    String? serverVersion,
    String? onzokuVersion,
    List<OpenSubsonicExtension>? extensions,
    String? localUrl,
    bool clearLocalUrl = false,
    Map<String, String>? customHeaders,
    bool? allowSelfSignedCert,
    String? resolvedBaseUrl,
    bool clearResolvedBaseUrl = false,
  }) => ServerConfig(
    id: id ?? this.id,
    name: name ?? this.name,
    baseUrl: baseUrl ?? this.baseUrl,
    authMode: authMode ?? this.authMode,
    username: username ?? this.username,
    credential: credential ?? this.credential,
    isActive: isActive ?? this.isActive,
    isAdmin: isAdmin ?? this.isAdmin,
    serverType: serverType ?? this.serverType,
    serverVersion: serverVersion ?? this.serverVersion,
    onzokuVersion: onzokuVersion ?? this.onzokuVersion,
    extensions: extensions ?? this.extensions,
    localUrl: clearLocalUrl ? null : (localUrl ?? this.localUrl),
    customHeaders: customHeaders ?? this.customHeaders,
    allowSelfSignedCert: allowSelfSignedCert ?? this.allowSelfSignedCert,
    resolvedBaseUrl: clearResolvedBaseUrl
        ? null
        : (resolvedBaseUrl ?? this.resolvedBaseUrl),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'baseUrl': baseUrl,
    'authMode': authMode.id,
    'username': username,
    'credential': credential,
    'isActive': isActive,
    'isAdmin': isAdmin,
    'serverType': serverType,
    'serverVersion': serverVersion,
    'onzokuVersion': onzokuVersion,
    'extensions': [for (final e in extensions) e.toJson()],
    if (normalizedLocalUrl != null) 'localUrl': normalizedLocalUrl,
    if (customHeaders.isNotEmpty) 'customHeaders': customHeaders,
    if (allowSelfSignedCert) 'allowSelfSignedCert': true,
  };

  factory ServerConfig.fromJson(Map<String, dynamic> json) {
    final rawExts = json['extensions'] as List<dynamic>? ?? const [];
    final rawHeaders = json['customHeaders'];
    final parsedHeaders = <String, String>{};
    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        final k = entry.key?.toString().trim() ?? '';
        final v = entry.value?.toString() ?? '';
        if (k.isNotEmpty) {
          parsedHeaders[k] = v;
        }
      }
    }
    final rawLocal = json['localUrl']?.toString().trim();
    return ServerConfig(
      id: _asString(json['id']),
      name: _asString(json['name']),
      baseUrl: _asString(json['baseUrl']),
      authMode: AuthMode.fromId(json['authMode']?.toString()),
      username: _asString(json['username']),
      credential: _asString(json['credential']),
      isActive: json['isActive'] == true,
      isAdmin: json['isAdmin'] == true,
      serverType: _asString(json['serverType']),
      serverVersion: _asString(json['serverVersion']),
      onzokuVersion: _asString(json['onzokuVersion']),
      extensions: rawExts
          .whereType<Map<String, dynamic>>()
          .map(OpenSubsonicExtension.fromJson)
          .toList(growable: false),
      localUrl: (rawLocal == null || rawLocal.isEmpty) ? null : rawLocal,
      customHeaders: Map<String, String>.unmodifiable(parsedHeaders),
      allowSelfSignedCert: json['allowSelfSignedCert'] == true,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ServerConfig) return false;
    return id == other.id &&
        name == other.name &&
        baseUrl == other.baseUrl &&
        authMode == other.authMode &&
        username == other.username &&
        credential == other.credential &&
        isActive == other.isActive &&
        isAdmin == other.isAdmin &&
        serverType == other.serverType &&
        serverVersion == other.serverVersion &&
        onzokuVersion == other.onzokuVersion &&
        extensionListsEqual(extensions, other.extensions) &&
        normalizedLocalUrl == other.normalizedLocalUrl &&
        _stringMapsEqual(customHeaders, other.customHeaders) &&
        allowSelfSignedCert == other.allowSelfSignedCert &&
        resolvedBaseUrl == other.resolvedBaseUrl;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    baseUrl,
    authMode,
    username,
    credential,
    isActive,
    isAdmin,
    serverType,
    serverVersion,
    onzokuVersion,
    Object.hashAll(extensions),
    normalizedLocalUrl,
    Object.hashAllUnordered(
      customHeaders.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    allowSelfSignedCert,
    resolvedBaseUrl,
  );
}

@immutable
class OpenSubsonicExtension {
  const OpenSubsonicExtension({
    required this.name,
    required this.versions,
    this.capabilities = const [],
  });

  final String name;
  final List<int> versions;
  final List<String> capabilities;

  factory OpenSubsonicExtension.fromJson(Map<String, dynamic> json) {
    final raw = json['versions'] as List<dynamic>? ?? const [];
    final rawCaps = json['capabilities'] as List<dynamic>? ?? const [];
    return OpenSubsonicExtension(
      name: _asString(json['name']),
      versions: raw.map(_asInt).where((v) => v > 0).toList(),
      capabilities: rawCaps
          .map(_asString)
          .where((c) => c.isNotEmpty)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'versions': versions,
    if (capabilities.isNotEmpty) 'capabilities': capabilities,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! OpenSubsonicExtension) return false;
    if (name != other.name ||
        versions.length != other.versions.length ||
        capabilities.length != other.capabilities.length) {
      return false;
    }
    for (var i = 0; i < versions.length; i++) {
      if (versions[i] != other.versions[i]) return false;
    }
    for (var i = 0; i < capabilities.length; i++) {
      if (capabilities[i] != other.capabilities[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(name, Object.hashAll(versions), Object.hashAll(capabilities));
}

/// Parsed server capability flags derived from `getOpenSubsonicExtensions`.
@immutable
class ServerCapabilities {
  const ServerCapabilities({
    this.sharedSessions = false,
    this.federatedSessions = false,
  });

  final bool sharedSessions;
  final bool federatedSessions;

  factory ServerCapabilities.fromExtensions(
    List<OpenSubsonicExtension> extensions,
  ) {
    var hasSharedSessions = false;
    var hasFederatedSessions = false;
    for (final ext in extensions) {
      final lower = ext.name.toLowerCase();
      if (lower == 'sharedsessions') {
        hasSharedSessions = true;
      } else if (lower == 'federatedsessions') {
        hasFederatedSessions = true;
      } else if (lower == 'onzoku' || lower == 'onzoku/v1') {
        for (final cap in ext.capabilities) {
          final capLower = cap.toLowerCase();
          if (capLower == 'sharedsessions') {
            hasSharedSessions = true;
          } else if (capLower == 'federatedsessions') {
            hasFederatedSessions = true;
          }
        }
      }
    }
    return ServerCapabilities(
      sharedSessions: hasSharedSessions,
      federatedSessions: hasFederatedSessions,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerCapabilities &&
          other.sharedSessions == sharedSessions &&
          other.federatedSessions == federatedSessions;

  @override
  int get hashCode => Object.hash(sharedSessions, federatedSessions);
}

bool extensionListsEqual(
  List<OpenSubsonicExtension> a,
  List<OpenSubsonicExtension> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

@immutable
class ServerProbeResult {
  const ServerProbeResult({
    required this.serverType,
    required this.serverVersion,
    required this.openSubsonic,
    required this.extensions,
    required this.isAdmin,
    required this.resolvedUsername,
    this.extensionsProbed = true,
  });

  final String serverType;
  final String serverVersion;
  final bool openSubsonic;
  final List<OpenSubsonicExtension> extensions;
  final bool isAdmin;
  final String resolvedUsername;
  final bool extensionsProbed;

  String get onzokuVersion {
    for (final ext in extensions) {
      final lower = ext.name.toLowerCase();
      if (lower == 'onzoku/v1' || lower == 'onzoku') {
        return ext.versions.isEmpty ? '1' : ext.versions.first.toString();
      }
    }
    return '';
  }
}

@immutable
class ArtistRef {
  const ArtistRef({required this.id, required this.name});

  final String id;
  final String name;

  factory ArtistRef.fromJson(Map<String, dynamic> json) => ArtistRef(
        id: _asString(json['id']),
        name: _asString(json['name']),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

List<ArtistRef> _parseArtistRefs(dynamic raw) {
  if (raw is! List) return const [];
  final out = <ArtistRef>[];
  final seen = <String>{};
  for (final item in raw) {
    if (item is Map<String, dynamic>) {
      final ref = ArtistRef.fromJson(item);
      if (ref.name.isEmpty && ref.id.isEmpty) continue;
      final key = '${ref.id}|${ref.name.toLowerCase()}';
      if (seen.add(key)) out.add(ref);
    }
  }
  return out;
}

String _formatArtistsList(List<ArtistRef> artists) {
  if (artists.isEmpty) return '';
  if (artists.length == 1) return artists.first.name;
  if (artists.length == 2) {
    return '${artists[0].name} & ${artists[1].name}';
  }
  final prefix = artists
      .sublist(0, artists.length - 1)
      .map((a) => a.name)
      .join(', ');
  return '$prefix & ${artists.last.name}';
}

String _resolveFormattedArtist({
  required String displayArtist,
  required List<ArtistRef> artists,
  required String fallbackArtist,
}) {
  if (displayArtist.trim().isNotEmpty) return displayArtist.trim();
  if (artists.isNotEmpty) return _formatArtistsList(artists);
  if (fallbackArtist.trim().isNotEmpty) return fallbackArtist.trim();
  return '';
}

@immutable
class Album {
  const Album({
    required this.id,
    required this.name,
    required this.artist,
    this.artistId = '',
    this.artists = const [],
    this.displayArtist = '',
    this.coverArt = '',
    this.songCount = 0,
    this.duration = 0,
    this.year = 0,
    this.genre = '',
    this.playCount = 0,
    this.userRating = 0,
    this.starred = '',
    this.releaseDate = '',
    this.originalReleaseDate = '',
    this.releaseTypes = const [],
    this.recordLabels = const [],
    this.version = '',
    this.explicitStatus = '',
    this.moods = const [],
    this.discTitles = const {},
    this.songs = const [],
  });

  final String id;
  final String name;
  final String artist;
  final String artistId;
  final List<ArtistRef> artists;
  final String displayArtist;
  final String coverArt;
  final int songCount;
  final int duration;
  final int year;
  final String genre;
  final int playCount;
  final int userRating;
  final String starred;
  final String releaseDate;
  final String originalReleaseDate;
  final List<String> releaseTypes;
  final List<String> recordLabels;
  final String version;
  final String explicitStatus;
  final List<String> moods;
  final Map<int, String> discTitles;
  final List<Track> songs;

  bool get isStarred => starred.isNotEmpty;
  bool get isExplicit => explicitStatus.trim().toLowerCase() == 'explicit';

  Album copyWith({
    String? id,
    String? name,
    String? artist,
    String? artistId,
    List<ArtistRef>? artists,
    String? displayArtist,
    String? coverArt,
    int? songCount,
    int? duration,
    int? year,
    String? genre,
    int? playCount,
    int? userRating,
    String? starred,
    String? releaseDate,
    String? originalReleaseDate,
    List<String>? releaseTypes,
    List<String>? recordLabels,
    String? version,
    String? explicitStatus,
    List<String>? moods,
    Map<int, String>? discTitles,
    List<Track>? songs,
  }) => Album(
    id: id ?? this.id,
    name: name ?? this.name,
    artist: artist ?? this.artist,
    artistId: artistId ?? this.artistId,
    artists: artists ?? this.artists,
    displayArtist: displayArtist ?? this.displayArtist,
    coverArt: coverArt ?? this.coverArt,
    songCount: songCount ?? this.songCount,
    duration: duration ?? this.duration,
    year: year ?? this.year,
    genre: genre ?? this.genre,
    playCount: playCount ?? this.playCount,
    userRating: userRating ?? this.userRating,
    starred: starred ?? this.starred,
    releaseDate: releaseDate ?? this.releaseDate,
    originalReleaseDate: originalReleaseDate ?? this.originalReleaseDate,
    releaseTypes: releaseTypes ?? this.releaseTypes,
    recordLabels: recordLabels ?? this.recordLabels,
    version: version ?? this.version,
    explicitStatus: explicitStatus ?? this.explicitStatus,
    moods: moods ?? this.moods,
    discTitles: discTitles ?? this.discTitles,
    songs: songs ?? this.songs,
  );

  String get formattedArtist => _resolveFormattedArtist(
        displayArtist: displayArtist,
        artists: artists,
        fallbackArtist: artist,
      );

  List<ArtistRef> get navigableArtists {
    if (artists.isNotEmpty) return artists;
    if (artistId.isNotEmpty || artist.isNotEmpty) {
      return [ArtistRef(id: artistId, name: artist)];
    }
    return const [];
  }

  /// Singles & EPs split rule: case-insensitive 'single' or 'ep'.
  bool get isSingleOrEp => releaseTypes.any((rt) {
    final lower = rt.trim().toLowerCase();
    return lower == 'single' || lower == 'ep';
  });

  String get displayReleaseDate {
    if (releaseDate.isNotEmpty) return releaseDate;
    if (originalReleaseDate.isNotEmpty) return originalReleaseDate;
    if (year > 0) return year.toString();
    return '';
  }

  /// Chronological sort key (YYYY-MM-DD lexical compatible).
  String get sortDateKey {
    if (releaseDate.isNotEmpty) return releaseDate;
    if (originalReleaseDate.isNotEmpty) return originalReleaseDate;
    if (year > 0) return year.toString().padLeft(4, '0');
    return '';
  }

  factory Album.fromJson(Map<String, dynamic> json) {
    final songList = json['song'] as List<dynamic>? ?? const [];
    final labelsRaw = json['recordLabels'] as List<dynamic>? ?? const [];
    final typesRaw = json['releaseTypes'] as List<dynamic>? ?? const [];
    final moodsRaw = json['moods'] as List<dynamic>? ?? const [];
    return Album(
      id: _asString(json['id']),
      name: _asString(json['name']).isNotEmpty
          ? _asString(json['name'])
          : _asString(json['title']),
      artist: _asString(json['artist']),
      artistId: _asString(json['artistId']),
      artists: _parseArtistRefs(json['artists']),
      displayArtist: _asString(json['displayArtist']),
      coverArt: _asString(json['coverArt']),
      songCount: _asInt(json['songCount']),
      duration: _asInt(json['duration']),
      year: _asInt(json['year']),
      genre: _asString(json['genre']),
      playCount: _asInt(json['playCount']),
      userRating: _asInt(json['userRating']),
      starred: _asString(json['starred']),
      releaseDate: _formatItemDate(json['releaseDate']),
      originalReleaseDate: _formatItemDate(json['originalReleaseDate']),
      releaseTypes: typesRaw.map(_asString).where((s) => s.isNotEmpty).toList(),
      recordLabels: labelsRaw
          .map(
            (e) => e is Map<String, dynamic>
                ? _asString(e['name'])
                : _asString(e),
          )
          .where((s) => s.isNotEmpty)
          .toList(),
      version: _asString(json['version']),
      explicitStatus: _asString(json['explicitStatus']),
      moods: moodsRaw.map(_asString).where((s) => s.isNotEmpty).toList(),
      discTitles: _parseDiscTitles(json['discTitles']),
      songs: songList.whereType<Map<String, dynamic>>().map(Track.fromJson).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (artist.isNotEmpty) 'artist': artist,
    if (artistId.isNotEmpty) 'artistId': artistId,
    if (artists.isNotEmpty) 'artists': [for (final a in artists) a.toJson()],
    if (displayArtist.isNotEmpty) 'displayArtist': displayArtist,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
    if (songCount > 0) 'songCount': songCount,
    if (duration > 0) 'duration': duration,
    if (year > 0) 'year': year,
    if (genre.isNotEmpty) 'genre': genre,
    if (playCount > 0) 'playCount': playCount,
    if (userRating > 0) 'userRating': userRating,
    if (starred.isNotEmpty) 'starred': starred,
    if (releaseDate.isNotEmpty) 'releaseDate': releaseDate,
    if (originalReleaseDate.isNotEmpty)
      'originalReleaseDate': originalReleaseDate,
    if (releaseTypes.isNotEmpty) 'releaseTypes': releaseTypes,
    if (recordLabels.isNotEmpty) 'recordLabels': recordLabels,
    if (version.isNotEmpty) 'version': version,
    if (explicitStatus.isNotEmpty) 'explicitStatus': explicitStatus,
    if (moods.isNotEmpty) 'moods': moods,
    if (discTitles.isNotEmpty)
      'discTitles': [
        for (final entry in discTitles.entries)
          {'disc': entry.key, 'title': entry.value},
      ],
    if (songs.isNotEmpty) 'song': [for (final s in songs) s.toJson()],
  };
}

@immutable
class Artist {
  const Artist({
    required this.id,
    required this.name,
    this.albumCount = 0,
    this.coverArt = '',
    this.artistImageUrl = '',
    this.starred = '',
    this.userRating,
    this.disambiguation = '',
    this.albums = const [],
  });

  final String id;
  final String name;
  final int albumCount;
  final String coverArt;
  final String artistImageUrl;
  final String starred;
  final int? userRating;
  final String disambiguation;
  final List<Album> albums;

  bool get isStarred => starred.isNotEmpty;

  String get preferredCoverId {
    if (coverArt.isNotEmpty) return coverArt;
    if (artistImageUrl.startsWith('http://') ||
        artistImageUrl.startsWith('https://')) {
      return artistImageUrl;
    }
    return id.isNotEmpty ? 'ar-$id' : '';
  }

  Artist copyWith({
    String? id,
    String? name,
    int? albumCount,
    String? coverArt,
    String? artistImageUrl,
    String? starred,
    int? userRating,
    bool clearUserRating = false,
    String? disambiguation,
    List<Album>? albums,
  }) => Artist(
    id: id ?? this.id,
    name: name ?? this.name,
    albumCount: albumCount ?? this.albumCount,
    coverArt: coverArt ?? this.coverArt,
    artistImageUrl: artistImageUrl ?? this.artistImageUrl,
    starred: starred ?? this.starred,
    userRating: clearUserRating ? null : (userRating ?? this.userRating),
    disambiguation: disambiguation ?? this.disambiguation,
    albums: albums ?? this.albums,
  );

  factory Artist.fromJson(Map<String, dynamic> json) {
    final albumRaw = json['album'] as List<dynamic>? ?? const [];
    return Artist(
      id: _asString(json['id']),
      name: _asString(json['name']),
      albumCount: _asInt(json['albumCount']),
      coverArt: _asString(json['coverArt']),
      artistImageUrl: _asString(json['artistImageUrl']),
      starred: _asString(json['starred']),
      userRating: _asPositiveIntOrNull(json['userRating']),
      disambiguation: _asString(json['disambiguation']),
      albums: albumRaw.whereType<Map<String, dynamic>>().map(Album.fromJson).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (albumCount > 0) 'albumCount': albumCount,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
    if (artistImageUrl.isNotEmpty) 'artistImageUrl': artistImageUrl,
    if (starred.isNotEmpty) 'starred': starred,
    if (userRating != null && userRating! > 0) 'userRating': userRating,
    if (disambiguation.isNotEmpty) 'disambiguation': disambiguation,
    if (albums.isNotEmpty) 'album': [for (final a in albums) a.toJson()],
  };
}

@immutable
class ArtistInfo {
  const ArtistInfo({
    this.biography = '',
    this.musicBrainzId = '',
    this.externalUrl = '',
    this.smallImageUrl = '',
    this.mediumImageUrl = '',
    this.largeImageUrl = '',
    this.similarArtists = const [],
  });

  final String biography;
  final String musicBrainzId;
  final String externalUrl;
  final String smallImageUrl;
  final String mediumImageUrl;
  final String largeImageUrl;
  final List<Artist> similarArtists;

  String get preferredImageUrl =>
      largeImageUrl.isNotEmpty
          ? largeImageUrl
          : (mediumImageUrl.isNotEmpty ? mediumImageUrl : smallImageUrl);

  factory ArtistInfo.fromJson(Map<String, dynamic> json) {
    final simRaw = json['similarArtist'] as List<dynamic>? ?? const [];
    return ArtistInfo(
      biography: _asString(json['biography']),
      musicBrainzId: _asString(json['musicBrainzId']),
      externalUrl: _asString(json['lastFmUrl']),
      smallImageUrl: _asString(json['smallImageUrl']),
      mediumImageUrl: _asString(json['mediumImageUrl']),
      largeImageUrl: _asString(json['largeImageUrl']),
      similarArtists: simRaw
          .whereType<Map<String, dynamic>>()
          .map(Artist.fromJson)
          .toList(),
    );
  }
}

@immutable
class AlbumInfo {
  const AlbumInfo({
    this.notes = '',
    this.musicBrainzId = '',
    this.externalUrl = '',
    this.smallImageUrl = '',
    this.mediumImageUrl = '',
    this.largeImageUrl = '',
  });

  final String notes;
  final String musicBrainzId;
  final String externalUrl;
  final String smallImageUrl;
  final String mediumImageUrl;
  final String largeImageUrl;

  factory AlbumInfo.fromJson(Map<String, dynamic> json) => AlbumInfo(
    notes: _asString(json['notes']),
    musicBrainzId: _asString(json['musicBrainzId']),
    externalUrl: _asString(json['lastFmUrl']),
    smallImageUrl: _asString(json['smallImageUrl']),
    mediumImageUrl: _asString(json['mediumImageUrl']),
    largeImageUrl: _asString(json['largeImageUrl']),
  );
}

@immutable
class ReplayGainInfo {
  const ReplayGainInfo({
    this.trackGain,
    this.albumGain,
    this.trackPeak,
    this.albumPeak,
  });

  final double? trackGain;
  final double? albumGain;
  final double? trackPeak;
  final double? albumPeak;

  bool get hasAny => trackGain != null || albumGain != null;

  factory ReplayGainInfo.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const ReplayGainInfo();
    return ReplayGainInfo(
      trackGain: _asDouble(json['trackGain']),
      albumGain: _asDouble(json['albumGain']),
      trackPeak: _asDouble(json['trackPeak']),
      albumPeak: _asDouble(json['albumPeak']),
    );
  }

  Map<String, dynamic> toJson() => {
    if (trackGain != null) 'trackGain': trackGain,
    if (albumGain != null) 'albumGain': albumGain,
    if (trackPeak != null) 'trackPeak': trackPeak,
    if (albumPeak != null) 'albumPeak': albumPeak,
  };
}

@immutable
class TrackContributor {
  const TrackContributor({
    required this.role,
    this.subRole = '',
    this.artistId = '',
    required this.artistName,
  });

  final String role;
  final String subRole;
  final String artistId;
  final String artistName;

  factory TrackContributor.fromJson(Map<String, dynamic> json) {
    final artistObj = json['artist'];
    String artistId = _asString(json['artistId']);
    String artistName = _asString(json['artistName']);
    if (artistObj is Map<String, dynamic>) {
      if (artistId.isEmpty) artistId = _asString(artistObj['id']);
      if (artistName.isEmpty) artistName = _asString(artistObj['name']);
    } else if (artistObj is String && artistName.isEmpty) {
      artistName = artistObj;
    }
    return TrackContributor(
      role: _asString(json['role']),
      subRole: _asString(json['subRole']),
      artistId: artistId,
      artistName: artistName,
    );
  }

  Map<String, dynamic> toJson() => {
    'role': role,
    if (subRole.isNotEmpty) 'subRole': subRole,
    'artist': {
      if (artistId.isNotEmpty) 'id': artistId,
      'name': artistName,
    },
  };
}

@immutable
class Track {
  const Track({
    required this.id,
    required this.title,
    this.artist = '',
    this.artistId = '',
    this.artists = const [],
    this.displayArtist = '',
    this.album = '',
    this.albumId = '',
    this.coverArt = '',
    this.duration = 0,
    this.track = 0,
    this.discNumber = 0,
    this.year = 0,
    this.genre = '',
    this.bitRate = 0,
    this.suffix = '',
    this.contentType = '',
    this.size = 0,
    this.playCount = 0,
    this.starred = '',
    this.moods = const [],
    this.replayGain = const ReplayGainInfo(),
    this.userRating,
    this.averageRating,
    this.bitDepth,
    this.samplingRate,
    this.channelCount,
    this.contributors = const [],
    this.displayComposer,
    this.bpm,
    this.explicitStatus,
    this.comment,
    this.isrc = const [],
    this.works = const [],
    this.movements = const [],
    this.groupings = const [],
    this.genres = const [],
    this.musicBrainzId,
    this.played,
    this.path,
  });

  final String id;
  final String title;
  final String artist;
  final String artistId;
  final List<ArtistRef> artists;
  final String displayArtist;
  final String album;
  final String albumId;
  final String coverArt;
  final int duration;
  final int track;
  final int discNumber;
  final int year;
  final String genre;
  final int bitRate;
  final String suffix;
  final String contentType;
  final int size;
  final int playCount;
  final String starred;
  final List<String> moods;
  final ReplayGainInfo replayGain;
  final int? userRating;
  final double? averageRating;
  final int? bitDepth;
  final int? samplingRate;
  final int? channelCount;
  final List<TrackContributor> contributors;
  final String? displayComposer;
  final int? bpm;
  final String? explicitStatus;
  final String? comment;
  final List<String> isrc;
  final List<String> works;
  final List<String> movements;
  final List<String> groupings;
  final List<String> genres;
  final String? musicBrainzId;
  final DateTime? played;
  final String? path;

  bool get isStarred => starred.isNotEmpty;
  bool get isExplicit => explicitStatus?.trim().toLowerCase() == 'explicit';

  String get formattedArtist => _resolveFormattedArtist(
        displayArtist: displayArtist,
        artists: artists,
        fallbackArtist: artist,
      );

  List<ArtistRef> get navigableArtists {
    if (artists.isNotEmpty) return artists;
    if (artistId.isNotEmpty || artist.isNotEmpty) {
      return [ArtistRef(id: artistId, name: artist)];
    }
    return const [];
  }

  String get formattedDuration {
    if (duration <= 0) return '--:--';
    final mins = duration ~/ 60;
    final secs = (duration % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Track copyWith({
    String? title,
    String? artist,
    String? artistId,
    List<ArtistRef>? artists,
    String? displayArtist,
    String? album,
    String? albumId,
    String? coverArt,
    int? duration,
    int? track,
    int? discNumber,
    int? year,
    String? genre,
    int? bitRate,
    String? suffix,
    String? contentType,
    int? size,
    int? playCount,
    String? starred,
    List<String>? moods,
    ReplayGainInfo? replayGain,
    int? userRating,
    bool clearUserRating = false,
    double? averageRating,
    int? bitDepth,
    int? samplingRate,
    int? channelCount,
    List<TrackContributor>? contributors,
    String? displayComposer,
    int? bpm,
    String? explicitStatus,
    String? comment,
    List<String>? isrc,
    List<String>? works,
    List<String>? movements,
    List<String>? groupings,
    List<String>? genres,
    String? musicBrainzId,
    DateTime? played,
    String? path,
  }) => Track(
    id: id,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    artistId: artistId ?? this.artistId,
    artists: artists ?? this.artists,
    displayArtist: displayArtist ?? this.displayArtist,
    album: album ?? this.album,
    albumId: albumId ?? this.albumId,
    coverArt: coverArt ?? this.coverArt,
    duration: duration ?? this.duration,
    track: track ?? this.track,
    discNumber: discNumber ?? this.discNumber,
    year: year ?? this.year,
    genre: genre ?? this.genre,
    bitRate: bitRate ?? this.bitRate,
    suffix: suffix ?? this.suffix,
    contentType: contentType ?? this.contentType,
    size: size ?? this.size,
    playCount: playCount ?? this.playCount,
    starred: starred ?? this.starred,
    moods: moods ?? this.moods,
    replayGain: replayGain ?? this.replayGain,
    userRating: clearUserRating ? null : (userRating ?? this.userRating),
    averageRating: averageRating ?? this.averageRating,
    bitDepth: bitDepth ?? this.bitDepth,
    samplingRate: samplingRate ?? this.samplingRate,
    channelCount: channelCount ?? this.channelCount,
    contributors: contributors ?? this.contributors,
    displayComposer: displayComposer ?? this.displayComposer,
    bpm: bpm ?? this.bpm,
    explicitStatus: explicitStatus ?? this.explicitStatus,
    comment: comment ?? this.comment,
    isrc: isrc ?? this.isrc,
    works: works ?? this.works,
    movements: movements ?? this.movements,
    groupings: groupings ?? this.groupings,
    genres: genres ?? this.genres,
    musicBrainzId: musicBrainzId ?? this.musicBrainzId,
    played: played ?? this.played,
    path: path ?? this.path,
  );

  factory Track.fromJson(Map<String, dynamic> json) {
    final moodsRaw = json['moods'] as List<dynamic>? ?? const [];
    final contribRaw = json['contributors'] as List<dynamic>? ?? const [];
    final avgRatingRaw = _asDouble(json['averageRating']);
    return Track(
      id: _asString(json['id']),
      title: _asString(json['title']),
      artist: _asString(json['artist']),
      artistId: _asString(json['artistId']),
      artists: _parseArtistRefs(json['artists']),
      displayArtist: _asString(json['displayArtist']),
      album: _asString(json['album']),
      albumId: _asString(json['albumId']),
      coverArt: _asString(json['coverArt']),
      duration: _asInt(json['duration']),
      track: _asInt(json['track']),
      discNumber: _asInt(json['discNumber']),
      year: _asInt(json['year']),
      genre: _asString(json['genre']),
      bitRate: _asInt(json['bitRate']),
      suffix: _asString(json['suffix']),
      contentType: _asString(json['contentType']),
      size: _asInt(json['size']),
      playCount: _asInt(json['playCount']),
      starred: _asString(json['starred']),
      moods: moodsRaw.map(_asString).where((s) => s.isNotEmpty).toList(),
      replayGain: ReplayGainInfo.fromJson(
        json['replayGain'] as Map<String, dynamic>?,
      ),
      userRating: _asPositiveIntOrNull(json['userRating']),
      averageRating:
          (avgRatingRaw != null && avgRatingRaw > 0) ? avgRatingRaw : null,
      bitDepth: _asPositiveIntOrNull(json['bitDepth']),
      samplingRate: _asPositiveIntOrNull(json['samplingRate']),
      channelCount: _asPositiveIntOrNull(json['channelCount']),
      contributors: contribRaw
          .whereType<Map<String, dynamic>>()
          .map(TrackContributor.fromJson)
          .where((c) => c.artistName.isNotEmpty || c.role.isNotEmpty)
          .toList(growable: false),
      displayComposer: _asNonEmptyStringOrNull(json['displayComposer']),
      bpm: _asPositiveIntOrNull(json['bpm']),
      explicitStatus: _asNonEmptyStringOrNull(json['explicitStatus']),
      comment: _asNonEmptyStringOrNull(json['comment']),
      isrc: _parseStringOrList(json['isrc']),
      works: _parseWorksList(json['works']),
      movements: _parseMovementsList(json['movements']),
      groupings: _parseStringOrList(json['groupings']),
      genres: _parseGenresList(json['genres']),
      musicBrainzId: _asNonEmptyStringOrNull(json['musicBrainzId']),
      played: _parseDateTime(json['played']),
      path: _asNonEmptyStringOrNull(json['path']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    if (artist.isNotEmpty) 'artist': artist,
    if (artistId.isNotEmpty) 'artistId': artistId,
    if (artists.isNotEmpty) 'artists': [for (final a in artists) a.toJson()],
    if (displayArtist.isNotEmpty) 'displayArtist': displayArtist,
    if (album.isNotEmpty) 'album': album,
    if (albumId.isNotEmpty) 'albumId': albumId,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
    if (duration > 0) 'duration': duration,
    if (track > 0) 'track': track,
    if (discNumber > 0) 'discNumber': discNumber,
    if (year > 0) 'year': year,
    if (genre.isNotEmpty) 'genre': genre,
    if (bitRate > 0) 'bitRate': bitRate,
    if (suffix.isNotEmpty) 'suffix': suffix,
    if (contentType.isNotEmpty) 'contentType': contentType,
    if (size > 0) 'size': size,
    if (playCount > 0) 'playCount': playCount,
    if (starred.isNotEmpty) 'starred': starred,
    if (moods.isNotEmpty) 'moods': moods,
    if (replayGain.hasAny) 'replayGain': replayGain.toJson(),
    if (userRating != null && userRating! > 0) 'userRating': userRating,
    if (averageRating != null && averageRating! > 0)
      'averageRating': averageRating,
    if (bitDepth != null && bitDepth! > 0) 'bitDepth': bitDepth,
    if (samplingRate != null && samplingRate! > 0) 'samplingRate': samplingRate,
    if (channelCount != null && channelCount! > 0) 'channelCount': channelCount,
    if (contributors.isNotEmpty)
      'contributors': [for (final c in contributors) c.toJson()],
    if (displayComposer != null && displayComposer!.isNotEmpty)
      'displayComposer': displayComposer,
    if (bpm != null && bpm! > 0) 'bpm': bpm,
    if (explicitStatus != null && explicitStatus!.isNotEmpty)
      'explicitStatus': explicitStatus,
    if (comment != null && comment!.isNotEmpty) 'comment': comment,
    if (isrc.isNotEmpty) 'isrc': isrc,
    if (works.isNotEmpty) 'works': works,
    if (movements.isNotEmpty) 'movements': movements,
    if (groupings.isNotEmpty) 'groupings': groupings,
    if (genres.isNotEmpty) 'genres': [for (final g in genres) {'name': g}],
    if (musicBrainzId != null && musicBrainzId!.isNotEmpty)
      'musicBrainzId': musicBrainzId,
    if (played != null) 'played': played!.toUtc().toIso8601String(),
    if (path != null && path!.isNotEmpty) 'path': path,
  };
}

@immutable
class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    this.comment = '',
    this.owner = '',
    this.public = false,
    this.songCount = 0,
    this.duration = 0,
    this.coverArt = '',
    this.entries = const [],
  });

  final String id;
  final String name;
  final String comment;
  final String owner;
  final bool public;
  final int songCount;
  final int duration;
  final String coverArt;
  final List<Track> entries;

  String get displayCoverArt {
    if (coverArt.isNotEmpty) return coverArt;
    for (final t in entries) {
      if (t.coverArt.isNotEmpty) return t.coverArt;
    }
    return '';
  }

  factory Playlist.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entry'] as List<dynamic>? ?? const [];
    return Playlist(
      id: _asString(json['id']),
      name: _asString(json['name']),
      comment: _asString(json['comment']),
      owner: _asString(json['owner']),
      public: json['public'] == true,
      songCount: _asInt(json['songCount']),
      duration: _asInt(json['duration']),
      coverArt: _asString(json['coverArt']),
      entries: rawEntries
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (comment.isNotEmpty) 'comment': comment,
    if (owner.isNotEmpty) 'owner': owner,
    if (public) 'public': public,
    if (songCount > 0) 'songCount': songCount,
    if (duration > 0) 'duration': duration,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
    if (entries.isNotEmpty) 'entry': [for (final e in entries) e.toJson()],
  };
}

@immutable
class SearchResult {
  const SearchResult({
    this.artists = const [],
    this.albums = const [],
    this.songs = const [],
  });

  final List<Artist> artists;
  final List<Album> albums;
  final List<Track> songs;

  bool get isEmpty => artists.isEmpty && albums.isEmpty && songs.isEmpty;

  factory SearchResult.fromJson(Map<String, dynamic> json) {
    final artistRaw = json['artist'] as List<dynamic>? ?? const [];
    final albumRaw = json['album'] as List<dynamic>? ?? const [];
    final songRaw = json['song'] as List<dynamic>? ?? const [];
    return SearchResult(
      artists: artistRaw
          .whereType<Map<String, dynamic>>()
          .map(Artist.fromJson)
          .toList(),
      albums: albumRaw
          .whereType<Map<String, dynamic>>()
          .map(Album.fromJson)
          .toList(),
      songs: songRaw
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    if (artists.isNotEmpty) 'artist': [for (final a in artists) a.toJson()],
    if (albums.isNotEmpty) 'album': [for (final a in albums) a.toJson()],
    if (songs.isNotEmpty) 'song': [for (final s in songs) s.toJson()],
  };
}

@immutable
class ScanStatus {
  const ScanStatus({
    required this.scanning,
    this.count = 0,
    this.folderCount = 0,
    this.lastScan = '',
  });

  final bool scanning;
  final int count;
  final int folderCount;
  final String lastScan;

  factory ScanStatus.fromJson(Map<String, dynamic> json) => ScanStatus(
    scanning: json['scanning'] == true,
    count: _asInt(json['count']),
    folderCount: _asInt(json['folderCount']),
    lastScan: _asString(json['lastScan']),
  );
}

@immutable
class LyricAgent {
  const LyricAgent({required this.id, this.name = '', this.role = ''});

  final String id;
  final String name;
  final String role;

  factory LyricAgent.fromJson(Map<String, dynamic> json) => LyricAgent(
    id: _asString(json['id']),
    name: _asString(json['name']),
    role: _asString(json['role']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    if (name.isNotEmpty) 'name': name,
    if (role.isNotEmpty) 'role': role,
  };
}

@immutable
class LyricCue {
  const LyricCue({
    required this.start,
    this.end,
    this.byteStart = -1,
    this.byteEnd = -1,
    required this.value,
  });

  final int start;
  final int? end;
  final int byteStart;
  final int byteEnd;
  final String value;

  factory LyricCue.fromJson(Map<String, dynamic> json) => LyricCue(
    start: _asInt(json['start']),
    end: json.containsKey('end') && json['end'] != null
        ? _asInt(json['end'])
        : null,
    byteStart: json.containsKey('byteStart') && json['byteStart'] != null
        ? _asInt(json['byteStart'])
        : -1,
    byteEnd: json.containsKey('byteEnd') && json['byteEnd'] != null
        ? _asInt(json['byteEnd'])
        : -1,
    value: _asString(json['value']),
  );

  Map<String, dynamic> toJson() => {
    'start': start,
    if (end != null) 'end': end,
    if (byteStart >= 0) 'byteStart': byteStart,
    if (byteEnd >= 0) 'byteEnd': byteEnd,
    'value': value,
  };
}

@immutable
class LyricCueLine {
  const LyricCueLine({
    required this.index,
    this.agentId,
    this.role = '',
    this.start,
    this.end,
    required this.value,
    this.cues = const [],
  });

  final int index;
  final String? agentId;
  final String role;
  final int? start;
  final int? end;
  final String value;
  final List<LyricCue> cues;

  factory LyricCueLine.fromJson(Map<String, dynamic> json) {
    final rawCues = json['cue'] as List<dynamic>? ?? const [];
    final aid = _asString(json['agentId']);
    return LyricCueLine(
      index: _asInt(json['index']),
      agentId: aid.isEmpty ? null : aid,
      role: _asString(json['role']),
      start: json.containsKey('start') && json['start'] != null
          ? _asInt(json['start'])
          : null,
      end: json.containsKey('end') && json['end'] != null
          ? _asInt(json['end'])
          : null,
      value: _asString(json['value']),
      cues: rawCues
          .whereType<Map<String, dynamic>>()
          .map(LyricCue.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'index': index,
    if (agentId != null && agentId!.isNotEmpty) 'agentId': agentId,
    if (role.isNotEmpty) 'role': role,
    if (start != null) 'start': start,
    if (end != null) 'end': end,
    'value': value,
    if (cues.isNotEmpty) 'cue': [for (final c in cues) c.toJson()],
  };
}

@immutable
class LyricLine {
  const LyricLine({
    this.start,
    this.end,
    this.type = '',
    required this.value,
  });

  final int? start;
  final int? end;
  final String type;
  final String value;

  factory LyricLine.fromJson(Map<String, dynamic> json) => LyricLine(
    start: json.containsKey('start') && json['start'] != null
        ? _asInt(json['start'])
        : null,
    end: json.containsKey('end') && json['end'] != null
        ? _asInt(json['end'])
        : null,
    type: _asString(json['type']),
    value: _asString(json['value']),
  );

  Map<String, dynamic> toJson() => {
    if (start != null) 'start': start,
    if (end != null) 'end': end,
    if (type.isNotEmpty) 'type': type,
    'value': value,
  };
}

@immutable
class StructuredLyrics {
  const StructuredLyrics({
    this.displayArtist = '',
    this.displayTitle = '',
    this.lang = 'und',
    this.offset = 0,
    this.synced = false,
    this.kind = '',
    this.agents = const [],
    this.lines = const [],
    this.cueLines = const [],
    this.source = '',
    this.timing = '',
    this.instrumental = false,
  });

  final String displayArtist;
  final String displayTitle;
  final String lang;
  final int offset;
  final bool synced;
  final String kind;
  final List<LyricAgent> agents;
  final List<LyricLine> lines;
  final List<LyricCueLine> cueLines;
  final String source;
  final String timing;
  final bool instrumental;

  bool get hasCues => cueLines.isNotEmpty;

  String get selectorLabel {
    final parts = <String>[
      if (lang.isNotEmpty) lang.toUpperCase(),
      if (kind.isNotEmpty) kind,
      if (cueLines.isNotEmpty)
        'word-sync'
      else if (synced)
        'synced'
      else
        'plain',
      if (source.isNotEmpty) source,
    ];
    return parts.join(' · ');
  }

  factory StructuredLyrics.fromJson(Map<String, dynamic> json) {
    final rawAgents = json['agents'] as List<dynamic>? ?? const [];
    final rawLines = json['line'] as List<dynamic>? ?? const [];
    final rawCueLines = json['cueLine'] as List<dynamic>? ?? const [];
    return StructuredLyrics(
      displayArtist: _asString(json['displayArtist']),
      displayTitle: _asString(json['displayTitle']),
      lang: _asString(json['lang']).isEmpty ? 'und' : _asString(json['lang']),
      offset: _asInt(json['offset']),
      synced: json['synced'] == true,
      kind: _asString(json['kind']),
      agents: rawAgents
          .whereType<Map<String, dynamic>>()
          .map(LyricAgent.fromJson)
          .toList(),
      lines: rawLines
          .whereType<Map<String, dynamic>>()
          .map(LyricLine.fromJson)
          .toList(),
      cueLines: rawCueLines
          .whereType<Map<String, dynamic>>()
          .map(LyricCueLine.fromJson)
          .toList(),
      source: _asString(json['source']),
      timing: _asString(json['timing']),
      instrumental: json['instrumental'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    if (displayArtist.isNotEmpty) 'displayArtist': displayArtist,
    if (displayTitle.isNotEmpty) 'displayTitle': displayTitle,
    'lang': lang,
    'offset': offset,
    'synced': synced,
    if (kind.isNotEmpty) 'kind': kind,
    if (agents.isNotEmpty) 'agents': [for (final a in agents) a.toJson()],
    if (lines.isNotEmpty) 'line': [for (final l in lines) l.toJson()],
    if (cueLines.isNotEmpty)
      'cueLine': [for (final cl in cueLines) cl.toJson()],
    if (source.isNotEmpty) 'source': source,
    if (timing.isNotEmpty) 'timing': timing,
    'instrumental': instrumental,
  };
}

@immutable
class ServerPlayQueue {
  const ServerPlayQueue({
    this.currentId = '',
    this.currentIndex = -1,
    this.positionMs = 0,
    this.username = '',
    this.changed = '',
    this.changedBy = '',
    this.entries = const [],
  });

  final String currentId;
  final int currentIndex;
  final int positionMs;
  final String username;
  final String changed;
  final String changedBy;
  final List<Track> entries;

  factory ServerPlayQueue.fromJson(Map<String, dynamic> json) {
    final raw = json['entry'] as List<dynamic>? ?? const [];
    final rawIdx = json['currentIndex'];
    return ServerPlayQueue(
      currentId: _asString(json['current']),
      currentIndex: rawIdx == null ? -1 : _asInt(rawIdx),
      positionMs: _asInt(json['position']),
      username: _asString(json['username']),
      changed: _asString(json['changed']),
      changedBy: _asString(json['changedBy']),
      entries: raw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList(),
    );
  }
}

@immutable
class ShareInfo {
  const ShareInfo({
    required this.id,
    this.url = '',
    this.description = '',
    this.username = '',
    this.created = '',
    this.expires = '',
    this.lastVisited = '',
    this.hasPassword = false,
    this.visitCount = 0,
    this.entries = const [],
  });

  final String id;
  final String url;
  final String description;
  final String username;
  final String created;
  final String expires;
  final String lastVisited;
  final bool hasPassword;
  final int visitCount;
  final List<Track> entries;

  factory ShareInfo.fromJson(Map<String, dynamic> json) {
    final raw = json['entry'] as List<dynamic>? ?? const [];
    return ShareInfo(
      id: _asString(json['id']),
      url: _asString(json['url']),
      description: _asString(json['description']),
      username: _asString(json['username']),
      created: _asString(json['created']),
      expires: _asString(json['expires']),
      lastVisited: _asString(json['lastVisited']),
      hasPassword: json['hasPassword'] == true,
      visitCount: _asInt(json['visitCount']),
      entries: raw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList(),
    );
  }
}

/// Logical presentation mode for a shared collection or single item.
enum ShareKind {
  track('track'),
  album('album'),
  playlist('playlist');

  const ShareKind(this.wireValue);
  final String wireValue;
}

/// Parses a `kind` query parameter (`track`, `album`, `playlist`), or null.
ShareKind? parseShareKind(String? raw) {
  final norm = raw?.trim().toLowerCase();
  if (norm == null || norm.isEmpty) return null;
  for (final k in ShareKind.values) {
    if (k.wireValue == norm) return k;
  }
  return null;
}

/// Infers whether a [ShareInfo] represents a track, album, or playlist share.
ShareKind inferShareKind(ShareInfo share, {String? kindHint}) {
  final explicit = parseShareKind(kindHint);
  if (explicit != null) return explicit;
  final entries = share.entries;
  if (entries.isEmpty) return ShareKind.playlist;

  final desc = share.description.trim().toLowerCase();
  if (entries.length == 1) {
    final t = entries.first;
    final album = t.album.trim().toLowerCase();
    final title = t.title.trim().toLowerCase();
    if (desc.isNotEmpty && album.isNotEmpty && desc == album && desc != title) {
      return ShareKind.album;
    }
    return ShareKind.track;
  }

  final firstAlbumId = entries.first.albumId.trim();
  final firstAlbum = entries.first.album.trim();
  final sameAlbumId = firstAlbumId.isNotEmpty &&
      entries.every((e) => e.albumId.trim() == firstAlbumId);
  final sameAlbumName = firstAlbum.isNotEmpty &&
      entries.every((e) => e.album.trim().toLowerCase() == firstAlbum.toLowerCase());
  if ((sameAlbumId || sameAlbumName) &&
      (desc.isEmpty || (firstAlbum.isNotEmpty && desc == firstAlbum.toLowerCase()))) {
    return ShareKind.album;
  }
  return ShareKind.playlist;
}

@immutable
class MusicFolder {
  const MusicFolder({required this.id, required this.name});

  final String id;
  final String name;

  factory MusicFolder.fromJson(Map<String, dynamic> json) => MusicFolder(
    id: _asString(json['id']),
    name: _asString(json['name']),
  );
}

@immutable
class SubsonicGenre {
  const SubsonicGenre({
    required this.value,
    this.songCount = 0,
    this.albumCount = 0,
  });

  final String value;
  final int songCount;
  final int albumCount;

  factory SubsonicGenre.fromJson(Map<String, dynamic> json) => SubsonicGenre(
    value: _asString(json['value']),
    songCount: _asInt(json['songCount']),
    albumCount: _asInt(json['albumCount']),
  );
}

@immutable
class MusicDirectory {
  const MusicDirectory({
    required this.id,
    this.parent = '',
    this.name = '',
    this.folders = const [],
    this.tracks = const [],
  });

  final String id;
  final String parent;
  final String name;
  final List<MusicDirectoryFolder> folders;
  final List<Track> tracks;

  factory MusicDirectory.fromJson(Map<String, dynamic> json) {
    final rawChildren = json['child'] as List<dynamic>? ?? const [];
    final folders = <MusicDirectoryFolder>[];
    final tracks = <Track>[];
    for (final item in rawChildren) {
      if (item is! Map<String, dynamic>) continue;
      if (item['isDir'] == true) {
        folders.add(MusicDirectoryFolder.fromJson(item));
      } else {
        tracks.add(Track.fromJson(item));
      }
    }
    return MusicDirectory(
      id: _asString(json['id']),
      parent: _asString(json['parent']),
      name: _asString(json['name']),
      folders: folders,
      tracks: tracks,
    );
  }
}

@immutable
class MusicDirectoryFolder {
  const MusicDirectoryFolder({
    required this.id,
    required this.title,
    this.parent = '',
    this.coverArt = '',
    this.artist = '',
    this.album = '',
    this.songCount = 0,
  });

  final String id;
  final String title;
  final String parent;
  final String coverArt;
  final String artist;
  final String album;
  final int songCount;

  factory MusicDirectoryFolder.fromJson(Map<String, dynamic> json) =>
      MusicDirectoryFolder(
        id: _asString(json['id']),
        title: _asString(json['title']).isNotEmpty
            ? _asString(json['title'])
            : _asString(json['name']),
        parent: _asString(json['parent']),
        coverArt: _asString(json['coverArt']),
        artist: _asString(json['artist']),
        album: _asString(json['album']),
        songCount: _asInt(json['songCount']),
      );
}

@immutable
class UploadItem {
  const UploadItem({
    required this.id,
    this.title = '',
    this.artist = '',
    this.album = '',
    this.suffix = '',
    this.size = 0,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String suffix;
  final int size;

  factory UploadItem.fromJson(Map<String, dynamic> json) => UploadItem(
    id: _asString(json['id']),
    title: _asString(json['title']),
    artist: _asString(json['artist']),
    album: _asString(json['album']),
    suffix: _asString(json['suffix']),
    size: _asInt(json['size']),
  );
}

@immutable
class UploadSkippedItem {
  const UploadSkippedItem({required this.name, this.reason = ''});

  final String name;
  final String reason;

  factory UploadSkippedItem.fromJson(Map<String, dynamic> json) =>
      UploadSkippedItem(
        name: _asString(json['name']),
        reason: _asString(json['reason']),
      );
}

@immutable
class UploadResult {
  const UploadResult({
    this.uploads = const [],
    this.skipped = const [],
    this.taggerStatus,
    this.taggerQueueId,
  });

  final List<UploadItem> uploads;
  final List<UploadSkippedItem> skipped;
  final String? taggerStatus;
  final String? taggerQueueId;

  factory UploadResult.fromJson(Map<String, dynamic> json) {
    final up = json['upload'] as List<dynamic>? ?? const [];
    final sk = json['skipped'] as List<dynamic>? ?? const [];
    final rawTaggerStatus = _asString(json['taggerStatus']);
    final rawTaggerQueueId = _asString(json['taggerQueueId']);
    return UploadResult(
      uploads: up
          .whereType<Map<String, dynamic>>()
          .map(UploadItem.fromJson)
          .toList(),
      skipped: sk
          .whereType<Map<String, dynamic>>()
          .map(UploadSkippedItem.fromJson)
          .toList(),
      taggerStatus: rawTaggerStatus.isEmpty ? null : rawTaggerStatus,
      taggerQueueId: rawTaggerQueueId.isEmpty ? null : rawTaggerQueueId,
    );
  }
}

/// Onzoku user-owned upload library metadata (`onzoku/uploadLibrary`).
@immutable
class OnzokuUploadLibrary {
  const OnzokuUploadLibrary({
    required this.id,
    required this.name,
    required this.path,
    required this.owner,
    this.shared = false,
    this.songs = 0,
    this.accessCount = 0,
    this.userCount = 0,
  });

  final int id;
  final String name;
  final String path;
  final String owner;
  final bool shared;
  final int songs;
  final int accessCount;
  final int userCount;

  factory OnzokuUploadLibrary.fromJson(Map<String, dynamic> json) =>
      OnzokuUploadLibrary(
        id: _asInt(json['id']),
        name: _asString(json['name']),
        path: _asString(json['path']),
        owner: _asString(json['owner']),
        shared: json['shared'] == true,
        songs: _asInt(json['songs']),
        accessCount: _asInt(json['accessCount']),
        userCount: _asInt(json['userCount']),
      );
}

/// Onzoku admin library summary (`onzoku/library?action=list`).
@immutable
class OnzokuLibraryItem {
  const OnzokuLibraryItem({
    required this.id,
    required this.name,
    required this.path,
    this.owner = '',
    this.songs = 0,
    this.albums = 0,
    this.artists = 0,
    this.size = 0,
    this.duration = 0,
    this.lastScan = '',
    this.scanning = false,
  });

  final int id;
  final String name;
  final String path;
  final String owner;
  final int songs;
  final int albums;
  final int artists;
  final int size;
  final double duration;
  final String lastScan;
  final bool scanning;

  bool get isUserOwned => owner.isNotEmpty;

  factory OnzokuLibraryItem.fromJson(Map<String, dynamic> json) =>
      OnzokuLibraryItem(
        id: _asInt(json['id']),
        name: _asString(json['name']),
        path: _asString(json['path']),
        owner: _asString(json['owner']),
        songs: _asInt(json['songs']),
        albums: _asInt(json['albums']),
        artists: _asInt(json['artists']),
        size: _asInt(json['size']),
        duration: _asDouble(json['duration']) ?? 0,
        lastScan: _asString(json['lastScan']),
        scanning: json['scanning'] == true,
      );
}

@immutable
class OnzokuServerInfo {
  const OnzokuServerInfo({
    this.version = '',
    this.gitCommit = '',
    this.buildDate = '',
    this.startedAt = '',
    this.uptimeSec = 0,
    this.dbEngine = '',
    this.dbSizeBytes = 0,
    this.ftsRows = 0,
    this.mediaFiles = 0,
    this.ftsHealthy = true,
    this.ffmpegPath = '',
    this.ffmpegPresent = false,
    this.ffmpegVersion = '',
    this.libraryCount = 0,
    this.songs = 0,
    this.albums = 0,
    this.artists = 0,
    this.librarySizeBytes = 0,
    this.durationSec = 0,
  });

  final String version;
  final String gitCommit;
  final String buildDate;
  final String startedAt;
  final int uptimeSec;
  final String dbEngine;
  final int dbSizeBytes;
  final int ftsRows;
  final int mediaFiles;
  final bool ftsHealthy;
  final String ffmpegPath;
  final bool ffmpegPresent;
  final String ffmpegVersion;
  final int libraryCount;
  final int songs;
  final int albums;
  final int artists;
  final int librarySizeBytes;
  final double durationSec;

  factory OnzokuServerInfo.fromJson(Map<String, dynamic> json) {
    final db = json['db'] as Map<String, dynamic>? ?? const {};
    final ff = json['ffmpeg'] as Map<String, dynamic>? ?? const {};
    final libs = json['libraries'] as Map<String, dynamic>? ?? const {};
    return OnzokuServerInfo(
      version: _asString(json['version']),
      gitCommit: _asString(json['gitCommit']),
      buildDate: _asString(json['buildDate']),
      startedAt: _asString(json['startedAt']),
      uptimeSec: _asInt(json['uptimeSec']),
      dbEngine: _asString(db['engine']),
      dbSizeBytes: _asInt(db['sizeBytes']),
      ftsRows: _asInt(db['ftsRows']),
      mediaFiles: _asInt(db['mediaFiles']),
      ftsHealthy: db['ftsHealthy'] == true,
      ffmpegPath: _asString(ff['path']),
      ffmpegPresent: ff['present'] == true,
      ffmpegVersion: _asString(ff['version']),
      libraryCount: _asInt(libs['count']),
      songs: _asInt(libs['songs']),
      albums: _asInt(libs['albums']),
      artists: _asInt(libs['artists']),
      librarySizeBytes: _asInt(libs['sizeBytes']),
      durationSec: _asDouble(libs['durationSec']) ?? 0,
    );
  }
}

@immutable
class OnzokuLibraryScanItem {
  const OnzokuLibraryScanItem({
    required this.libraryId,
    required this.name,
    required this.path,
    required this.state,
    this.phase = '',
    this.processed = 0,
    this.total = 0,
    this.lastScan = '',
    this.errors = const [],
  });

  final int libraryId;
  final String name;
  final String path;
  final String state;
  final String phase;
  final int processed;
  final int total;
  final String lastScan;
  final List<String> errors;

  factory OnzokuLibraryScanItem.fromJson(Map<String, dynamic> json) {
    final errBox = json['errors'];
    final rawErrs = errBox is List
        ? errBox
        : (errBox is Map<String, dynamic>
              ? (errBox['error'] as List<dynamic>? ?? const [])
              : const []);
    return OnzokuLibraryScanItem(
      libraryId: _asInt(json['libraryId']),
      name: _asString(json['name']),
      path: _asString(json['path']),
      state: _asString(json['state']),
      phase: _asString(json['phase']),
      processed: _asInt(json['processed']),
      total: _asInt(json['total']),
      lastScan: _asString(json['lastScan']),
      errors: rawErrs.map((e) => e.toString()).toList(growable: false),
    );
  }
}

@immutable
class OnzokuScanStatus {
  const OnzokuScanStatus({
    this.scanning = false,
    this.paused = false,
    this.processed = 0,
    this.total = 0,
    this.lastScan = '',
    this.libraries = const [],
  });

  final bool scanning;
  final bool paused;
  final int processed;
  final int total;
  final String lastScan;
  final List<OnzokuLibraryScanItem> libraries;

  factory OnzokuScanStatus.fromJson(Map<String, dynamic> json) {
    final raw = json['onzokuLibraryScan'] as List<dynamic>? ?? const [];
    return OnzokuScanStatus(
      scanning: json['scanning'] == true,
      paused: json['paused'] == true,
      processed: _asInt(json['processed']),
      total: _asInt(json['total']),
      lastScan: _asString(json['lastScan']),
      libraries: raw
          .whereType<Map<String, dynamic>>()
          .map(OnzokuLibraryScanItem.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class SubsonicUser {
  const SubsonicUser({
    this.id = '',
    required this.username,
    this.email = '',
    this.maxBitRate = 0,
    this.scrobblingEnabled = true,
    this.adminRole = false,
    this.settingsRole = true,
    this.streamRole = true,
    this.downloadRole = false,
    this.uploadRole = false,
    this.playlistRole = false,
    this.coverArtRole = false,
    this.commentRole = false,
    this.podcastRole = false,
    this.shareRole = false,
    this.jukeboxRole = false,
    this.videoConversionRole = false,
    this.lastLoggedIn = '',
    this.createdAt = '',
    this.folders = const [],
  });

  final String id;
  final String username;
  final String email;
  final int maxBitRate;
  final bool scrobblingEnabled;
  final bool adminRole;
  final bool settingsRole;
  final bool streamRole;
  final bool downloadRole;
  final bool uploadRole;
  final bool playlistRole;
  final bool coverArtRole;
  final bool commentRole;
  final bool podcastRole;
  final bool shareRole;
  final bool jukeboxRole;
  final bool videoConversionRole;
  final String lastLoggedIn;
  final String createdAt;
  final List<int> folders;

  Map<String, bool> get roleMap => {
    'adminRole': adminRole,
    'settingsRole': settingsRole,
    'streamRole': streamRole,
    'downloadRole': downloadRole,
    'uploadRole': uploadRole,
    'playlistRole': playlistRole,
    'coverArtRole': coverArtRole,
    'commentRole': commentRole,
    'podcastRole': podcastRole,
    'shareRole': shareRole,
    'jukeboxRole': jukeboxRole,
    'videoConversionRole': videoConversionRole,
  };

  factory SubsonicUser.fromJson(Map<String, dynamic> json) {
    final rawFolders = json['folder'] as List<dynamic>? ?? const [];
    return SubsonicUser(
      id: _asString(json['id']),
      username: _asString(json['username']),
      email: _asString(json['email']),
      maxBitRate: _asInt(json['maxBitRate']),
      scrobblingEnabled: json['scrobblingEnabled'] != false,
      adminRole: json['adminRole'] == true,
      settingsRole: json['settingsRole'] == true,
      streamRole: json['streamRole'] == true,
      downloadRole: json['downloadRole'] == true,
      uploadRole: json['uploadRole'] == true,
      playlistRole: json['playlistRole'] == true,
      coverArtRole: json['coverArtRole'] == true,
      commentRole: json['commentRole'] == true,
      podcastRole: json['podcastRole'] == true,
      shareRole: json['shareRole'] == true,
      jukeboxRole: json['jukeboxRole'] == true,
      videoConversionRole: json['videoConversionRole'] == true,
      lastLoggedIn: _asString(json['lastLoggedIn']),
      createdAt: _asString(json['createdAt']),
      folders: rawFolders.map(_asInt).where((i) => i > 0).toList(growable: false),
    );
  }
}

@immutable
class OnzokuApiKeyItem {
  const OnzokuApiKeyItem({
    required this.id,
    required this.userId,
    required this.user,
    required this.name,
    this.key = '',
    this.createdAt = '',
    this.expiresAt = '',
  });

  final String id;
  final String userId;
  final String user;
  final String name;
  final String key;
  final String createdAt;
  final String expiresAt;

  factory OnzokuApiKeyItem.fromJson(Map<String, dynamic> json) =>
      OnzokuApiKeyItem(
        id: _asString(json['id']),
        userId: _asString(json['userId']),
        user: _asString(json['user']),
        name: _asString(json['name']),
        key: _asString(json['key']),
        createdAt: _asString(json['createdAt']),
        expiresAt: _asString(json['expiresAt']),
      );
}

@immutable
class OnzokuLogLine {
  const OnzokuLogLine({
    required this.seq,
    required this.time,
    required this.level,
    required this.line,
  });

  final int seq;
  final String time;
  final String level;
  final String line;

  factory OnzokuLogLine.fromJson(Map<String, dynamic> json) => OnzokuLogLine(
    seq: _asInt(json['seq']),
    time: _asString(json['time']),
    level: _asString(json['level']),
    line: _asString(json['line']),
  );
}

@immutable
class OnzokuLogPage {
  const OnzokuLogPage({
    this.next = 0,
    this.count = 0,
    this.capacity = 0,
    this.entries = const [],
  });

  final int next;
  final int count;
  final int capacity;
  final List<OnzokuLogLine> entries;

  factory OnzokuLogPage.fromJson(Map<String, dynamic> json) {
    final raw = json['onzokuLogEntry'] as List<dynamic>? ?? const [];
    return OnzokuLogPage(
      next: _asInt(json['next']),
      count: _asInt(json['count']),
      capacity: _asInt(json['capacity']),
      entries: raw
          .whereType<Map<String, dynamic>>()
          .map(OnzokuLogLine.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class OnzokuTranscodeProfileItem {
  const OnzokuTranscodeProfileItem({
    required this.id,
    required this.format,
    required this.bitRate,
    this.builtin = false,
    this.enabled = true,
  });

  final String id;
  final String format;
  final int bitRate;
  final bool builtin;
  final bool enabled;

  factory OnzokuTranscodeProfileItem.fromJson(Map<String, dynamic> json) =>
      OnzokuTranscodeProfileItem(
        id: _asString(json['id']),
        format: _asString(json['format']),
        bitRate: _asInt(json['bitRate']),
        builtin: json['builtin'] == true,
        enabled: json['enabled'] == true,
      );
}

@immutable
class OnzokuTranscodePrefItem {
  const OnzokuTranscodePrefItem({
    required this.userId,
    required this.user,
    required this.client,
    required this.format,
    required this.bitRate,
  });

  final String userId;
  final String user;
  final String client;
  final String format;
  final int bitRate;

  factory OnzokuTranscodePrefItem.fromJson(Map<String, dynamic> json) =>
      OnzokuTranscodePrefItem(
        userId: _asString(json['userId']),
        user: _asString(json['user']),
        client: _asString(json['client']),
        format: _asString(json['format']),
        bitRate: _asInt(json['bitRate']),
      );
}

@immutable
class OnzokuTranscodeList {
  const OnzokuTranscodeList({
    this.profiles = const [],
    this.prefs = const [],
  });

  final List<OnzokuTranscodeProfileItem> profiles;
  final List<OnzokuTranscodePrefItem> prefs;

  factory OnzokuTranscodeList.fromJson(Map<String, dynamic> json) {
    final rawProfs = json['onzokuTranscodeProfile'] as List<dynamic>? ?? const [];
    final prefBox = json['prefs'] as Map<String, dynamic>? ?? const {};
    final rawPrefs = prefBox['onzokuTranscodePref'] as List<dynamic>? ?? const [];
    return OnzokuTranscodeList(
      profiles: rawProfs
          .whereType<Map<String, dynamic>>()
          .map(OnzokuTranscodeProfileItem.fromJson)
          .toList(growable: false),
      prefs: rawPrefs
          .whereType<Map<String, dynamic>>()
          .map(OnzokuTranscodePrefItem.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class OnzokuEnrichmentStatus {
  const OnzokuEnrichmentStatus({
    this.enabled = false,
    this.running = false,
    this.total = 0,
    this.enriched = 0,
    this.missing = 0,
  });

  final bool enabled;
  final bool running;
  final int total;
  final int enriched;
  final int missing;

  factory OnzokuEnrichmentStatus.fromJson(Map<String, dynamic> json) =>
      OnzokuEnrichmentStatus(
        enabled: json['enabled'] == true,
        running: json['running'] == true,
        total: _asInt(json['total']),
        enriched: _asInt(json['enriched']),
        missing: _asInt(json['missing']),
      );
}

@immutable
class OnzokuIntegrationsStatus {
  const OnzokuIntegrationsStatus({
    this.artistInfo = const OnzokuEnrichmentStatus(),
    this.albumInfo = const OnzokuEnrichmentStatus(),
    this.listenBrainzLinked = false,
    this.listenBrainzUser = '',
    this.listenBrainzSyncing = false,
    this.listenBrainzTotal = 0,
    this.listenBrainzLastSynced = '',
  });

  final OnzokuEnrichmentStatus artistInfo;
  final OnzokuEnrichmentStatus albumInfo;
  final bool listenBrainzLinked;
  final String listenBrainzUser;
  final bool listenBrainzSyncing;
  final int listenBrainzTotal;
  final String listenBrainzLastSynced;

  factory OnzokuIntegrationsStatus.fromJson(Map<String, dynamic> json) {
    final lb = json['listenBrainz'] as Map<String, dynamic>? ?? const {};
    final lbSync = json['listenBrainzSync'] as Map<String, dynamic>? ?? const {};
    return OnzokuIntegrationsStatus(
      artistInfo: OnzokuEnrichmentStatus.fromJson(
        json['artistInfo'] as Map<String, dynamic>? ?? const {},
      ),
      albumInfo: OnzokuEnrichmentStatus.fromJson(
        json['albumInfo'] as Map<String, dynamic>? ?? const {},
      ),
      listenBrainzLinked: lb['linked'] == true,
      listenBrainzUser: _asString(lb['username']),
      listenBrainzSyncing: lbSync['syncing'] == true,
      listenBrainzTotal: _asInt(lbSync['total']),
      listenBrainzLastSynced: _asString(lbSync['lastSynced']),
    );
  }
}

@immutable
class OnzokuLyricProviderItem {
  const OnzokuLyricProviderItem({
    required this.provider,
    required this.enabled,
    required this.order,
    this.quality = '',
  });

  final String provider;
  final bool enabled;
  final int order;
  final String quality;

  factory OnzokuLyricProviderItem.fromJson(Map<String, dynamic> json) =>
      OnzokuLyricProviderItem(
        provider: _asString(json['provider']),
        enabled: json['enabled'] == true,
        order: _asInt(json['order']),
        quality: _asString(json['quality']),
      );
}

@immutable
class OnzokuLyricProviders {
  const OnzokuLyricProviders({
    this.providers = const [],
    this.allowByModel = false,
  });

  final List<OnzokuLyricProviderItem> providers;
  final bool allowByModel;

  factory OnzokuLyricProviders.fromJson(Map<String, dynamic> json) {
    final raw = json['provider'] as List<dynamic>? ?? const [];
    return OnzokuLyricProviders(
      providers: raw
          .whereType<Map<String, dynamic>>()
          .map(OnzokuLyricProviderItem.fromJson)
          .toList(growable: false),
      allowByModel: json['allowByModel'] == true,
    );
  }
}

@immutable
class OnzokuLyricsStep {
  const OnzokuLyricsStep({
    required this.provider,
    required this.consulted,
    this.outcome = '',
    this.rank = '',
    this.detail = '',
  });

  final String provider;
  final bool consulted;
  final String outcome;
  final String rank;
  final String detail;

  factory OnzokuLyricsStep.fromJson(Map<String, dynamic> json) =>
      OnzokuLyricsStep(
        provider: _asString(json['provider']),
        consulted: json['consulted'] == true,
        outcome: _asString(json['outcome']),
        rank: _asString(json['rank']),
        detail: _asString(json['detail']),
      );
}

@immutable
class OnzokuLyricsTrace {
  const OnzokuLyricsTrace({
    required this.id,
    required this.title,
    required this.artist,
    required this.winner,
    this.timing = '',
    this.cached = false,
    this.ref = '',
    this.steps = const [],
  });

  final String id;
  final String title;
  final String artist;
  final String winner;
  final String timing;
  final bool cached;
  final String ref;
  final List<OnzokuLyricsStep> steps;

  factory OnzokuLyricsTrace.fromJson(Map<String, dynamic> json) {
    final raw = json['step'] as List<dynamic>? ?? const [];
    return OnzokuLyricsTrace(
      id: _asString(json['id']),
      title: _asString(json['title']),
      artist: _asString(json['artist']),
      winner: _asString(json['winner']),
      timing: _asString(json['timing']),
      cached: json['cached'] == true,
      ref: _asString(json['ref']),
      steps: raw
          .whereType<Map<String, dynamic>>()
          .map(OnzokuLyricsStep.fromJson)
          .toList(growable: false),
    );
  }
}

@immutable
class OnzokuRawLyrics {
  const OnzokuRawLyrics({
    required this.trackId,
    this.title = '',
    this.artist = '',
    this.source = '',
    this.path = '',
    this.lrc = '',
    this.lyricsfile = '',
    this.hasWordSync = false,
    this.writable = false,
  });

  final String trackId;
  final String title;
  final String artist;
  final String source;
  final String path;
  final String lrc;
  final String lyricsfile;
  final bool hasWordSync;
  final bool writable;

  OnzokuRawLyrics copyWith({
    String? trackId,
    String? title,
    String? artist,
    String? source,
    String? path,
    String? lrc,
    String? lyricsfile,
    bool? hasWordSync,
    bool? writable,
  }) => OnzokuRawLyrics(
    trackId: trackId ?? this.trackId,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    source: source ?? this.source,
    path: path ?? this.path,
    lrc: lrc ?? this.lrc,
    lyricsfile: lyricsfile ?? this.lyricsfile,
    hasWordSync: hasWordSync ?? this.hasWordSync,
    writable: writable ?? this.writable,
  );

  factory OnzokuRawLyrics.fromJson(Map<String, dynamic> json) {
    return OnzokuRawLyrics(
      trackId: _asString(json['trackId'] ?? json['id']),
      title: _asString(json['title']),
      artist: _asString(json['artist']),
      source: _asString(json['source']),
      path: _asString(json['path']),
      lrc: _asString(json['lrc']),
      lyricsfile: _asString(json['lyricsfile']),
      hasWordSync: json['hasWordSync'] == true,
      writable: json['writable'] == true,
    );
  }
}

/// Full editable tag snapshot for a single library song (`GET /rest/onzoku/tags/song`).
@immutable
class EditableSongTags {
  const EditableSongTags({
    required this.id,
    this.path = '',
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
    this.comment = '',
    this.label = '',
    this.explicitStatus = '',
    this.mbRecordingId = '',
    this.mbReleaseId = '',
  });

  final String id;
  final String path;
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
  final String comment;
  final String label;
  final String explicitStatus;
  final String mbRecordingId;
  final String mbReleaseId;

  factory EditableSongTags.fromJson(Map<String, dynamic> json) {
    final map = json['song'] is Map<String, dynamic>
        ? json['song'] as Map<String, dynamic>
        : json;
    return EditableSongTags(
      id: _asString(map['id']),
      path: _asString(map['path']),
      title: _asString(map['title']),
      artist: _asString(map['artist']),
      artists: _asStringList(map['artists']),
      album: _asString(map['album']),
      albumArtist: _asString(map['albumArtist']),
      albumArtists: _asStringList(map['albumArtists']),
      genre: _asString(map['genre']),
      year: _asInt(map['year']),
      track: _asInt(map['track']),
      trackTotal: _asInt(map['trackTotal']),
      disc: _asInt(map['disc']),
      discTotal: _asInt(map['discTotal']),
      comment: _asString(map['comment']),
      label: _asString(map['label']),
      explicitStatus: _asString(map['explicitStatus']),
      mbRecordingId: _asString(map['mbRecordingId']),
      mbReleaseId: _asString(map['mbReleaseId']),
    );
  }
}

/// Lightweight track summary returned inside [EditableAlbumTags].
@immutable
class EditableAlbumTrackSummary {
  const EditableAlbumTrackSummary({
    required this.id,
    this.title = '',
    this.artist = '',
    this.track = 0,
    this.disc = 0,
    this.explicitStatus = '',
  });

  final String id;
  final String title;
  final String artist;
  final int track;
  final int disc;
  final String explicitStatus;

  factory EditableAlbumTrackSummary.fromJson(Map<String, dynamic> json) {
    return EditableAlbumTrackSummary(
      id: _asString(json['id']),
      title: _asString(json['title']),
      artist: _asString(json['artist']),
      track: _asInt(json['track']),
      disc: _asInt(json['disc']),
      explicitStatus: _asString(json['explicitStatus']),
    );
  }
}

/// Editable album-level tag snapshot (`GET /rest/onzoku/tags/album`).
@immutable
class EditableAlbumTags {
  const EditableAlbumTags({
    required this.id,
    this.name = '',
    this.albumArtist = '',
    this.albumArtists = const [],
    this.genre = '',
    this.year = 0,
    this.discTotal = 0,
    this.label = '',
    this.explicitStatus = '',
    this.trackCount = 0,
    this.tracks = const [],
  });

  final String id;
  final String name;
  final String albumArtist;
  final List<String> albumArtists;
  final String genre;
  final int year;
  final int discTotal;
  final String label;
  final String explicitStatus;
  final int trackCount;
  final List<EditableAlbumTrackSummary> tracks;

  factory EditableAlbumTags.fromJson(Map<String, dynamic> json) {
    final map = json['album'] is Map<String, dynamic>
        ? json['album'] as Map<String, dynamic>
        : json;
    final rawTracks = map['tracks'] as List<dynamic>? ?? const [];
    final tracks = rawTracks
        .whereType<Map<String, dynamic>>()
        .map(EditableAlbumTrackSummary.fromJson)
        .toList(growable: false);
    return EditableAlbumTags(
      id: _asString(map['id']),
      name: _asString(map['name']),
      albumArtist: _asString(map['albumArtist']),
      albumArtists: _asStringList(map['albumArtists']),
      genre: _asString(map['genre']),
      year: _asInt(map['year']),
      discTotal: _asInt(map['discTotal']),
      label: _asString(map['label']),
      explicitStatus: _asString(map['explicitStatus']),
      trackCount: _asInt(map['trackCount']) > 0
          ? _asInt(map['trackCount'])
          : tracks.length,
      tracks: tracks,
    );
  }
}

/// Status snapshot for Onzoku's automatic explicit song tagger
/// (`GET /rest/onzoku/explicit/status` and `POST /rest/onzoku/explicit/tagger`).
@immutable
class OnzokuExplicitTaggerStatus {
  const OnzokuExplicitTaggerStatus({
    this.running = false,
    this.cancelled = false,
    this.startedAt = '',
    this.finishedAt = '',
    this.libraryId = 0,
    this.force = false,
    this.writeTags = true,
    this.delayMs = 250,
    this.total = 0,
    this.processed = 0,
    this.taggedExplicit = 0,
    this.taggedClean = 0,
    this.skipped = 0,
    this.notFound = 0,
    this.failed = 0,
    this.writeErrors = 0,
    this.lastError = '',
    this.totalTracks = 0,
    this.explicitTracks = 0,
    this.cleanTracks = 0,
    this.untaggedTracks = 0,
  });

  final bool running;
  final bool cancelled;
  final String startedAt;
  final String finishedAt;
  final int libraryId;
  final bool force;
  final bool writeTags;
  final int delayMs;
  final int total;
  final int processed;
  final int taggedExplicit;
  final int taggedClean;
  final int skipped;
  final int notFound;
  final int failed;
  final int writeErrors;
  final String lastError;
  final int totalTracks;
  final int explicitTracks;
  final int cleanTracks;
  final int untaggedTracks;

  factory OnzokuExplicitTaggerStatus.fromJson(Map<String, dynamic> json) {
    final map = json['status'] is Map<String, dynamic>
        ? json['status'] as Map<String, dynamic>
        : json;
    return OnzokuExplicitTaggerStatus(
      running: map['running'] == true,
      cancelled: map['cancelled'] == true,
      startedAt: _asString(map['startedAt']),
      finishedAt: _asString(map['finishedAt']),
      libraryId: _asInt(map['libraryId']),
      force: map['force'] == true,
      writeTags: map['writeTags'] != false,
      delayMs: _asInt(map['delayMs']),
      total: _asInt(map['total']),
      processed: _asInt(map['processed']),
      taggedExplicit: _asInt(map['taggedExplicit']),
      taggedClean: _asInt(map['taggedClean']),
      skipped: _asInt(map['skipped']),
      notFound: _asInt(map['notFound']),
      failed: _asInt(map['failed']),
      writeErrors: _asInt(map['writeErrors']),
      lastError: _asString(map['lastError']),
      totalTracks: _asInt(map['totalTracks']),
      explicitTracks: _asInt(map['explicitTracks']),
      cleanTracks: _asInt(map['cleanTracks']),
      untaggedTracks: _asInt(map['untaggedTracks']),
    );
  }
}

/// Single track entry returned by `GET /rest/onzoku/explicit/tracks`.
@immutable
class OnzokuExplicitTrackItem {
  const OnzokuExplicitTrackItem({
    required this.id,
    this.libraryId = 0,
    this.albumId = '',
    this.title = '',
    this.artist = '',
    this.album = '',
    this.path = '',
    this.duration = 0,
    this.explicitStatus = '',
  });

  final String id;
  final int libraryId;
  final String albumId;
  final String title;
  final String artist;
  final String album;
  final String path;
  final int duration;
  final String explicitStatus;

  factory OnzokuExplicitTrackItem.fromJson(Map<String, dynamic> json) =>
      OnzokuExplicitTrackItem(
        id: _asString(json['id']),
        libraryId: _asInt(json['libraryId']),
        albumId: _asString(json['albumId']),
        title: _asString(json['title']),
        artist: _asString(json['artist']),
        album: _asString(json['album']),
        path: _asString(json['path']),
        duration: _asInt(json['duration']),
        explicitStatus: _asString(json['explicitStatus']),
      );
}

/// Paginated response from `GET /rest/onzoku/explicit/tracks`.
@immutable
class OnzokuExplicitTrackPage {
  const OnzokuExplicitTrackPage({
    this.filter = 'untagged',
    this.total = 0,
    this.limit = 100,
    this.offset = 0,
    this.tracks = const [],
  });

  final String filter;
  final int total;
  final int limit;
  final int offset;
  final List<OnzokuExplicitTrackItem> tracks;

  factory OnzokuExplicitTrackPage.fromJson(Map<String, dynamic> json) {
    final raw = json['tracks'] as List<dynamic>? ?? const [];
    final filter = _asString(json['filter']);
    final limit = _asInt(json['limit']);
    return OnzokuExplicitTrackPage(
      filter: filter.isNotEmpty ? filter : 'untagged',
      total: _asInt(json['total']),
      limit: limit > 0 ? limit : 100,
      offset: _asInt(json['offset']),
      tracks: raw
          .whereType<Map<String, dynamic>>()
          .map(OnzokuExplicitTrackItem.fromJson)
          .toList(growable: false),
    );
  }
}

/// Lightweight album summary returned inside [EditableArtistTags].
@immutable
class EditableArtistAlbumSummary {
  const EditableArtistAlbumSummary({
    required this.id,
    this.name = '',
    this.year = 0,
    this.songCount = 0,
  });

  final String id;
  final String name;
  final int year;
  final int songCount;

  factory EditableArtistAlbumSummary.fromJson(Map<String, dynamic> json) {
    return EditableArtistAlbumSummary(
      id: _asString(json['id']),
      name: _asString(json['name']),
      year: _asInt(json['year']),
      songCount: _asInt(json['songCount']),
    );
  }
}

/// Editable artist-level tag snapshot (`GET /rest/onzoku/tags/artist`).
@immutable
class EditableArtistTags {
  const EditableArtistTags({
    required this.id,
    this.name = '',
    this.albumCount = 0,
    this.songCount = 0,
    this.albums = const [],
  });

  final String id;
  final String name;
  final int albumCount;
  final int songCount;
  final List<EditableArtistAlbumSummary> albums;

  factory EditableArtistTags.fromJson(Map<String, dynamic> json) {
    final map = json['artist'] is Map<String, dynamic>
        ? json['artist'] as Map<String, dynamic>
        : json;
    final rawAlbums = map['albums'] as List<dynamic>? ?? const [];
    final albums = rawAlbums
        .whereType<Map<String, dynamic>>()
        .map(EditableArtistAlbumSummary.fromJson)
        .toList(growable: false);
    return EditableArtistTags(
      id: _asString(map['id']),
      name: _asString(map['name']),
      albumCount: _asInt(map['albumCount']) > 0
          ? _asInt(map['albumCount'])
          : albums.length,
      songCount: _asInt(map['songCount']),
      albums: albums,
    );
  }
}

/// Result returned by song, album, or artist tag update endpoints.
@immutable
class TagUpdateResult {
  const TagUpdateResult({
    this.updated = 0,
    this.failed = 0,
    this.errors = const [],
    this.song,
  });

  final int updated;
  final int failed;
  final List<String> errors;
  final EditableSongTags? song;

  factory TagUpdateResult.fromJson(Map<String, dynamic> json) {
    final rawSong = json['song'];
    return TagUpdateResult(
      updated: _asInt(json['updated']),
      failed: _asInt(json['failed']),
      errors: _asStringList(json['errors']),
      song: rawSong is Map<String, dynamic>
          ? EditableSongTags.fromJson(rawSong)
          : null,
    );
  }
}

/// Result returned by `POST /rest/onzoku/tagger/enqueue-library`.
@immutable
class TaggerEnqueueResult {
  const TaggerEnqueueResult({
    this.queued = const [],
    this.count = 0,
  });

  final List<String> queued;
  final int count;

  factory TaggerEnqueueResult.fromJson(Map<String, dynamic> json) {
    final rawQueued = json['queued'];
    final queued = <String>[];
    if (rawQueued is List) {
      for (final item in rawQueued) {
        if (item is String) {
          if (item.isNotEmpty) queued.add(item);
        } else if (item is Map) {
          final id = _asString(item['id']);
          if (id.isNotEmpty) queued.add(id);
        }
      }
    }
    final count = _asInt(json['count']);
    return TaggerEnqueueResult(
      queued: queued,
      count: count > 0 ? count : queued.length,
    );
  }
}

/// Media bookmark returned by `getBookmarks.view`.
@immutable
class Bookmark {
  const Bookmark({
    required this.position,
    this.username = '',
    this.comment = '',
    this.created,
    this.changed,
    required this.entry,
  });

  final int position;
  final String username;
  final String comment;
  final DateTime? created;
  final DateTime? changed;
  final Track entry;

  factory Bookmark.fromJson(Map<String, dynamic> json) {
    final rawEntry = json['entry'] as Map<String, dynamic>? ?? const {};
    return Bookmark(
      position: _asInt(json['position']),
      username: _asString(json['username']),
      comment: _asString(json['comment']),
      created: _parseDateTime(json['created']),
      changed: _parseDateTime(json['changed']),
      entry: Track.fromJson(rawEntry),
    );
  }

  Map<String, dynamic> toJson() => {
    'position': position,
    if (username.isNotEmpty) 'username': username,
    if (comment.isNotEmpty) 'comment': comment,
    if (created != null) 'created': created!.toUtc().toIso8601String(),
    if (changed != null) 'changed': changed!.toUtc().toIso8601String(),
    'entry': entry.toJson(),
  };
}

/// Internet radio station returned by `getInternetRadioStations.view`.
@immutable
class InternetRadioStation {
  const InternetRadioStation({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.homePageUrl = '',
    this.coverArt = '',
  });

  final String id;
  final String name;
  final String streamUrl;
  final String homePageUrl;
  final String coverArt;

  factory InternetRadioStation.fromJson(Map<String, dynamic> json) {
    final home = _asString(json['homePageUrl']).isNotEmpty
        ? _asString(json['homePageUrl'])
        : _asString(json['homepageUrl']);
    return InternetRadioStation(
      id: _asString(json['id']),
      name: _asString(json['name']),
      streamUrl: _asString(json['streamUrl']),
      homePageUrl: home,
      coverArt: _asString(json['coverArt']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'streamUrl': streamUrl,
    if (homePageUrl.isNotEmpty) 'homePageUrl': homePageUrl,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
  };
}

/// Podcast episode returned by `getPodcasts.view` / `getNewestPodcasts.view`.
@immutable
class PodcastEpisode {
  const PodcastEpisode({
    required this.id,
    this.streamId = '',
    this.channelId = '',
    required this.title,
    this.description = '',
    this.publishDate,
    this.status = '',
    this.parent = '',
    this.isDir = false,
    this.year = 0,
    this.genre = '',
    this.coverArt = '',
    this.size = 0,
    this.contentType = '',
    this.suffix = '',
    this.duration = 0,
    this.bitRate = 0,
    this.path = '',
    this.artist = '',
    this.album = '',
  });

  final String id;
  final String streamId;
  final String channelId;
  final String title;
  final String description;
  final DateTime? publishDate;
  final String status;
  final String parent;
  final bool isDir;
  final int year;
  final String genre;
  final String coverArt;
  final int size;
  final String contentType;
  final String suffix;
  final int duration;
  final int bitRate;
  final String path;
  final String artist;
  final String album;

  /// Converts this episode into a playable [Track] using [streamId] when available.
  Track get track => Track(
    id: streamId.isNotEmpty ? streamId : id,
    title: title,
    artist: artist.isNotEmpty ? artist : 'Podcast',
    album: album,
    coverArt: coverArt,
    duration: duration,
    year: year,
    genre: genre,
    bitRate: bitRate,
    suffix: suffix,
    contentType: contentType,
    size: size,
    path: path.isNotEmpty ? path : null,
  );

  factory PodcastEpisode.fromJson(Map<String, dynamic> json) => PodcastEpisode(
    id: _asString(json['id']),
    streamId: _asString(json['streamId']),
    channelId: _asString(json['channelId']),
    title: _asString(json['title']),
    description: _asString(json['description']),
    publishDate: _parseDateTime(json['publishDate']),
    status: _asString(json['status']),
    parent: _asString(json['parent']),
    isDir: json['isDir'] == true,
    year: _asInt(json['year']),
    genre: _asString(json['genre']),
    coverArt: _asString(json['coverArt']),
    size: _asInt(json['size']),
    contentType: _asString(json['contentType']),
    suffix: _asString(json['suffix']),
    duration: _asInt(json['duration']),
    bitRate: _asInt(json['bitRate']),
    path: _asString(json['path']),
    artist: _asString(json['artist']),
    album: _asString(json['album']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    if (streamId.isNotEmpty) 'streamId': streamId,
    if (channelId.isNotEmpty) 'channelId': channelId,
    'title': title,
    if (description.isNotEmpty) 'description': description,
    if (publishDate != null)
      'publishDate': publishDate!.toUtc().toIso8601String(),
    if (status.isNotEmpty) 'status': status,
    if (parent.isNotEmpty) 'parent': parent,
    if (isDir) 'isDir': isDir,
    if (year > 0) 'year': year,
    if (genre.isNotEmpty) 'genre': genre,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
    if (size > 0) 'size': size,
    if (contentType.isNotEmpty) 'contentType': contentType,
    if (suffix.isNotEmpty) 'suffix': suffix,
    if (duration > 0) 'duration': duration,
    if (bitRate > 0) 'bitRate': bitRate,
    if (path.isNotEmpty) 'path': path,
    if (artist.isNotEmpty) 'artist': artist,
    if (album.isNotEmpty) 'album': album,
  };
}

/// Podcast channel returned by `getPodcasts.view`.
@immutable
class PodcastChannel {
  const PodcastChannel({
    required this.id,
    required this.url,
    this.title = '',
    this.description = '',
    this.coverArt = '',
    this.originalImageUrl = '',
    this.status = '',
    this.errorMessage = '',
    this.episodes = const [],
  });

  final String id;
  final String url;
  final String title;
  final String description;
  final String coverArt;
  final String originalImageUrl;
  final String status;
  final String errorMessage;
  final List<PodcastEpisode> episodes;

  factory PodcastChannel.fromJson(Map<String, dynamic> json) {
    final rawEpisodes = json['episode'] as List<dynamic>? ?? const [];
    return PodcastChannel(
      id: _asString(json['id']),
      url: _asString(json['url']),
      title: _asString(json['title']),
      description: _asString(json['description']),
      coverArt: _asString(json['coverArt']),
      originalImageUrl: _asString(json['originalImageUrl']),
      status: _asString(json['status']),
      errorMessage: _asString(json['errorMessage']),
      episodes: rawEpisodes
          .whereType<Map<String, dynamic>>()
          .map(PodcastEpisode.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    if (title.isNotEmpty) 'title': title,
    if (description.isNotEmpty) 'description': description,
    if (coverArt.isNotEmpty) 'coverArt': coverArt,
    if (originalImageUrl.isNotEmpty) 'originalImageUrl': originalImageUrl,
    if (status.isNotEmpty) 'status': status,
    if (errorMessage.isNotEmpty) 'errorMessage': errorMessage,
    if (episodes.isNotEmpty)
      'episode': [for (final e in episodes) e.toJson()],
  };
}

/// Played-track scrobble entry returned by `getScrobbles.view`.
@immutable
class ScrobbleEntry {
  const ScrobbleEntry({
    required this.mediaFileId,
    this.playedAt,
    this.rawTime = '',
    this.username = '',
    this.client = '',
    this.entry,
  });

  final String mediaFileId;
  final DateTime? playedAt;
  final String rawTime;
  final String username;
  final String client;
  final Track? entry;

  factory ScrobbleEntry.fromJson(Map<String, dynamic> json) {
    final rawEntry = json['entry'] ?? json['track'];
    final parsedEntry = rawEntry is Map<String, dynamic>
        ? Track.fromJson(rawEntry)
        : null;
    final rawTimeVal = json['time'] ?? json['playedAt'] ?? json['timestamp'];
    final mediaId = _asString(json['mediaFileId']).isNotEmpty
        ? _asString(json['mediaFileId'])
        : (parsedEntry?.id ?? _asString(json['id']));
    return ScrobbleEntry(
      mediaFileId: mediaId,
      playedAt: _parseDateTime(rawTimeVal),
      rawTime: _asString(rawTimeVal),
      username: _asString(json['username']),
      client: _asString(json['client']),
      entry: parsedEntry,
    );
  }

  Map<String, dynamic> toJson() => {
    'mediaFileId': mediaFileId,
    if (playedAt != null)
      'time': playedAt!.toUtc().toIso8601String()
    else if (rawTime.isNotEmpty)
      'time': rawTime,
    if (username.isNotEmpty) 'username': username,
    if (client.isNotEmpty) 'client': client,
    if (entry != null) 'entry': entry!.toJson(),
  };
}

/// Active playback entry returned by `getNowPlaying.view`.
@immutable
class NowPlayingEntry {
  const NowPlayingEntry({
    required this.track,
    this.username = '',
    this.minutesAgo = 0,
    this.playerId = 0,
    this.playerName = '',
    this.state = '',
    this.positionMs,
    this.playbackRate,
  });

  final Track track;
  final String username;
  final int minutesAgo;
  final int playerId;
  final String playerName;
  final String state;
  final int? positionMs;
  final double? playbackRate;

  factory NowPlayingEntry.fromJson(Map<String, dynamic> json) =>
      NowPlayingEntry(
        track: Track.fromJson(json),
        username: _asString(json['username']),
        minutesAgo: _asInt(json['minutesAgo']),
        playerId: _asInt(json['playerId']),
        playerName: _asString(json['playerName']),
        state: _asString(json['state']),
        positionMs: json['positionMs'] != null
            ? _asInt(json['positionMs'])
            : null,
        playbackRate: _asDouble(json['playbackRate']),
      );

  Map<String, dynamic> toJson() => {
    ...track.toJson(),
    if (username.isNotEmpty) 'username': username,
    'minutesAgo': minutesAgo,
    'playerId': playerId,
    if (playerName.isNotEmpty) 'playerName': playerName,
    if (state.isNotEmpty) 'state': state,
    if (positionMs != null) 'positionMs': positionMs,
    if (playbackRate != null) 'playbackRate': playbackRate,
  };
}

String _asString(Object? value) => value == null ? '' : value.toString();

String? _asNonEmptyStringOrNull(Object? value) {
  final s = _asString(value).trim();
  return s.isEmpty ? null : s;
}

int? _asPositiveIntOrNull(Object? value) {
  if (value == null) return null;
  final n = _asInt(value);
  return n > 0 ? n : null;
}

DateTime? _parseDateTime(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is int) {
    // Support unix epoch seconds or milliseconds
    if (value <= 0) return null;
    return value > 100000000000
        ? DateTime.fromMillisecondsSinceEpoch(value, isUtc: true)
        : DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true);
  }
  final s = value.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

Map<int, String> _parseDiscTitles(Object? raw) {
  final out = <int, String>{};
  if (raw is List) {
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        final disc = _asInt(item['disc']);
        final title = _asString(item['title']).trim();
        if (disc > 0 && title.isNotEmpty) {
          out[disc] = title;
        }
      }
    }
  } else if (raw is Map) {
    for (final entry in raw.entries) {
      final disc = _asInt(entry.key);
      final title = _asString(entry.value).trim();
      if (disc > 0 && title.isNotEmpty) {
        out[disc] = title;
      }
    }
  }
  return out;
}

List<String> _parseStringOrList(Object? raw) {
  if (raw == null) return const [];
  if (raw is String) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? const [] : [trimmed];
  }
  if (raw is List) {
    return raw
        .map((e) => _asString(e).trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }
  return const [];
}

List<String> _parseGenresList(Object? raw) {
  if (raw is! List) return const [];
  final out = <String>[];
  for (final item in raw) {
    final name = item is Map<String, dynamic>
        ? _asString(item['name']).trim()
        : _asString(item).trim();
    if (name.isNotEmpty && !out.contains(name)) {
      out.add(name);
    }
  }
  return out;
}

List<String> _parseWorksList(Object? raw) {
  if (raw is! List) return const [];
  final out = <String>[];
  for (final item in raw) {
    final name = item is Map<String, dynamic>
        ? _asString(item['name']).trim()
        : _asString(item).trim();
    if (name.isNotEmpty) out.add(name);
  }
  return out;
}

List<String> _parseMovementsList(Object? raw) {
  if (raw is! List) return const [];
  final out = <String>[];
  for (final item in raw) {
    if (item is Map<String, dynamic>) {
      final name = _asString(item['name']).trim();
      final number = _asInt(item['number']);
      final count = _asInt(item['count']);
      if (name.isNotEmpty) {
        if (number > 0 && count > 0) {
          out.add('$number/$count. $name');
        } else if (number > 0) {
          out.add('$number. $name');
        } else {
          out.add(name);
        }
      } else if (number > 0) {
        out.add(count > 0 ? 'Movement $number/$count' : 'Movement $number');
      }
    } else {
      final s = _asString(item).trim();
      if (s.isNotEmpty) out.add(s);
    }
  }
  return out;
}

List<String> _asStringList(Object? value) {
  if (value is! List) return const [];
  return value
      .map(_asString)
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

double? _asDouble(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String _formatItemDate(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  if (value is Map<String, dynamic>) {
    final y = _asInt(value['year']);
    if (y <= 0) return '';
    final m = _asInt(value['month']);
    final d = _asInt(value['day']);
    if (m > 0 && d > 0) {
      return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
    }
    if (m > 0) {
      return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}';
    }
    return y.toString().padLeft(4, '0');
  }
  return '';
}
