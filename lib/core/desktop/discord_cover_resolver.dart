import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../version.dart';
import 'discord_rpc_service.dart';

class DiscordCoverResolver {
  DiscordCoverResolver({
    http.Client? httpClient,
    this.maxCacheEntries = defaultMaxCacheEntries,
    this.musicBrainzMinInterval = defaultMusicBrainzMinInterval,
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
  }) : _client = httpClient ?? http.Client(),
       _ownsClient = httpClient == null,
       _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed;

  static const int defaultMaxCacheEntries = 256;
  static const Duration defaultMusicBrainzMinInterval = Duration(
    milliseconds: 1100,
  );

  static const String _userAgent =
      'Kikite/$kAppVersion (https://github.com/Pulsar-DT/kikite)';

  final http.Client _client;
  final bool _ownsClient;
  final int maxCacheEntries;
  final Duration musicBrainzMinInterval;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;
  final Map<String, String> _cache = {};
  final Map<String, Future<String?>> _inFlight = {};
  Future<void> _mbzGate = Future<void>.value();
  DateTime? _lastMbzRequestAt;

  static const Set<String> _sensitiveQueryParams = {
    'p',
    't',
    's',
    'apikey',
    'password',
    'pass',
    'token',
    'auth',
    'secret',
    'key',
    'session',
    'jwt',
  };

  static final RegExp _mbidUuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static bool _isValidMbid(String value) => _mbidUuidPattern.hasMatch(value);

  static bool _isNonPublicIpv4Bytes(List<int> b) {
    if (b.length != 4) return true;
    final b0 = b[0];
    final b1 = b[1];
    if (b0 == 0) return true; // 0.0.0.0/8 unspecified
    if (b0 == 10) return true; // 10.0.0.0/8 RFC1918
    if (b0 == 100 && b1 >= 64 && b1 <= 127) return true; // 100.64.0.0/10 CGNAT
    if (b0 == 127) return true; // 127.0.0.0/8 loopback
    if (b0 == 169 && b1 == 254) return true; // 169.254.0.0/16 link-local
    if (b0 == 172 && b1 >= 16 && b1 <= 31) return true; // 172.16.0.0/12 RFC1918
    if (b0 == 192 && b1 == 168) return true; // 192.168.0.0/16 RFC1918
    if (b0 >= 224) return true; // 224.0.0.0/4 multicast & 240.0.0.0/4 reserved
    return false;
  }

  static bool _isNonPublicAddress(InternetAddress addr) {
    if (addr.isLoopback || addr.isLinkLocal || addr.isMulticast) return true;
    final bytes = addr.rawAddress;
    if (addr.type == InternetAddressType.IPv4) {
      return _isNonPublicIpv4Bytes(bytes);
    }
    if (addr.type == InternetAddressType.IPv6 && bytes.length == 16) {
      // Unspecified ::
      if (bytes.every((x) => x == 0)) return true;
      // Loopback ::1
      var isLoopback = bytes[15] == 1;
      for (var i = 0; i < 15 && isLoopback; i++) {
        if (bytes[i] != 0) isLoopback = false;
      }
      if (isLoopback) return true;
      // ULA fc00::/7
      if ((bytes[0] & 0xfe) == 0xfc) return true;
      // Link-local fe80::/10
      if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return true;
      // Multicast ff00::/8
      if (bytes[0] == 0xff) return true;
      // IPv4-mapped ::ffff:a.b.c.d
      var isIpv4Mapped = bytes[10] == 0xff && bytes[11] == 0xff;
      for (var i = 0; i < 10 && isIpv4Mapped; i++) {
        if (bytes[i] != 0) isIpv4Mapped = false;
      }
      if (isIpv4Mapped) {
        return _isNonPublicIpv4Bytes(bytes.sublist(12, 16));
      }
      return false;
    }
    return true;
  }

  /// Returns `true` when [rawUrl] targets a non-LAN HTTP(S) origin usable by
  /// Discord and carries no embedded credentials or auth query parameters.
  static bool isPublicUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    if (uri.userInfo.isNotEmpty) return false;
    final isPublicCoverEndpoint =
        uri.path.endsWith('/publicCover.view') ||
        uri.path.endsWith('/publicCover');
    for (final key in uri.queryParametersAll.keys) {
      final lowerKey = key.toLowerCase();
      if (lowerKey == 'token' && isPublicCoverEndpoint) {
        continue;
      }
      if (_sensitiveQueryParams.contains(lowerKey)) {
        return false;
      }
    }
    var host = uri.host.toLowerCase();
    if (host.startsWith('[') && host.endsWith(']')) {
      host = host.substring(1, host.length - 1);
    }
    if (host.isEmpty) return false;

    final parsedIp = InternetAddress.tryParse(host);
    if (parsedIp != null) {
      return !_isNonPublicAddress(parsedIp);
    }

    final normalized = host.endsWith('.')
        ? host.substring(0, host.length - 1)
        : host;
    if (normalized.isEmpty || !normalized.contains('.')) {
      return false;
    }
    if (normalized == 'localhost' ||
        normalized.endsWith('.localhost') ||
        normalized.endsWith('.local') ||
        normalized.endsWith('.internal') ||
        normalized.endsWith('.lan') ||
        normalized.endsWith('.home.arpa') ||
        normalized.endsWith('.localdomain')) {
      return false;
    }
    return true;
  }

  static bool _isFederatedTrack(Track track) =>
      track.id.startsWith('fed:') || track.coverArt.startsWith('fed:');

  /// Resolves the best cover URL for [track], caching by `(priority, album, artist)`.
  Future<String?> resolveCoverUrl({
    required Track track,
    required DiscordImagePriority priority,
    required ServerConfig? server,
    SubsonicClient? client,
  }) async {
    if (priority == DiscordImagePriority.none) {
      return null;
    }
    final isFederated = _isFederatedTrack(track);
    final albumKey = isFederated
        ? 'fed:${track.coverArt.isNotEmpty ? track.coverArt : track.id}'
        : (track.albumId.isNotEmpty ? track.albumId : track.coverArt);
    final key =
        '${priority.id}|${server?.id ?? ''}|$albumKey|${track.album}|${track.artist}';
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached.isEmpty ? null : cached;
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _resolveUncached(
      key: key,
      track: track,
      isFederated: isFederated,
      priority: priority,
      server: server,
      client: client,
    );
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[key], future)) {
        final _ = _inFlight.remove(key);
      }
    }
  }

  Future<String?> _resolveUncached({
    required String key,
    required Track track,
    required bool isFederated,
    required DiscordImagePriority priority,
    required ServerConfig? server,
    SubsonicClient? client,
  }) async {
    var hadTransientError = false;
    String? serverUrl;
    AlbumInfo? albumInfo;

    final rawCoverArt = track.coverArt.trim();
    if (rawCoverArt.isNotEmpty &&
        (rawCoverArt.startsWith('http://') ||
            rawCoverArt.startsWith('https://'))) {
      serverUrl = server != null
          ? _normalizeServerImageUrl(endpointUrl: rawCoverArt, server: server)
          : (isPublicUrl(rawCoverArt) ? rawCoverArt : null);
    }

    if (serverUrl == null && server != null && client != null) {
      if (isFederated) {
        final fedId = track.coverArt.startsWith('fed:')
            ? track.coverArt
            : track.id;
        try {
          albumInfo = await client.getAlbumInfo2(fedId);
          serverUrl = _normalizeServerImageUrl(
            endpointUrl: albumInfo.largeImageUrl,
            server: server,
          );
        } catch (_) {
          // Expected on servers without federated getAlbumInfo2 support:
          // fall through cleanly to MusicBrainz/CAA without flagging transient error.
        }
      } else if (track.albumId.isNotEmpty) {
        try {
          albumInfo = await client.getAlbumInfo2(track.albumId);
          serverUrl = _normalizeServerImageUrl(
            endpointUrl: albumInfo.largeImageUrl,
            server: server,
          );
        } catch (_) {
          hadTransientError = true;
        }
      }
    }
    final mbzFirst =
        priority == DiscordImagePriority.musicbrainz ||
        !(serverUrl != null && isPublicUrl(serverUrl));

    String? resolved;
    if (mbzFirst) {
      final mbzResult = await _fetchMusicBrainzCover(
        artist: track.formattedArtist.isNotEmpty
            ? track.formattedArtist
            : track.artist,
        album: track.album,
        knownMbid: albumInfo?.musicBrainzId,
      );
      if (mbzResult.hadError) {
        hadTransientError = true;
      }
      resolved = mbzResult.url ?? serverUrl;
    } else {
      resolved = serverUrl;
    }

    if (resolved != null && !isPublicUrl(resolved)) {
      resolved = null;
    }

    if (resolved != null || !hadTransientError) {
      _putCache(key, resolved ?? '');
    }
    return resolved;
  }

  void _putCache(String key, String value) {
    if (maxCacheEntries <= 0) return;
    _cache.remove(key);
    while (_cache.length >= maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = value;
  }

  Future<void> _paceMusicBrainzRequest() {
    final previous = _mbzGate;
    final completer = Completer<void>();
    _mbzGate = completer.future;

    return () async {
      try {
        await previous;
        final last = _lastMbzRequestAt;
        if (last != null && musicBrainzMinInterval > Duration.zero) {
          final elapsed = _now().difference(last);
          if (elapsed < musicBrainzMinInterval) {
            await _delay(musicBrainzMinInterval - elapsed);
          }
        }
        _lastMbzRequestAt = _now();
      } finally {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    }();
  }

  String? _normalizeServerImageUrl({
    required String endpointUrl,
    required ServerConfig server,
  }) {
    final raw = endpointUrl.trim();
    if (raw.isEmpty) return null;
    final parsed = Uri.tryParse(raw);
    final configured = Uri.tryParse(server.baseUrl);
    if (parsed == null) return null;
    var effective = parsed;
    if (configured != null &&
        configured.hasScheme &&
        configured.host.isNotEmpty &&
        parsed.host == configured.host) {
      effective = parsed.replace(
        scheme: configured.scheme,
        port: configured.port,
      );
    }
    final str = effective.toString();
    return isPublicUrl(str) ? str : null;
  }

  Future<({String? url, bool hadError})> _fetchMusicBrainzCover({
    required String artist,
    required String album,
    String? knownMbid,
  }) async {
    try {
      var hadTransientError = false;
      var mbid = (knownMbid ?? '').trim();
      if (mbid.isNotEmpty && _isValidMbid(mbid)) {
        final direct = await _fetchCaaReleaseOrGroup(mbid);
        if (direct.url != null) return (url: direct.url, hadError: false);
        if (direct.hadError) hadTransientError = true;
      }

      final cleanArtist = artist.replaceAll('"', '').trim();
      final cleanAlbum = album.replaceAll('"', '').trim();
      if (cleanArtist.isEmpty || cleanAlbum.isEmpty) {
        return (url: null, hadError: hadTransientError);
      }

      final query = 'artist:"$cleanArtist" AND releasegroup:"$cleanAlbum"';
      final mbUri = Uri.https('musicbrainz.org', '/ws/2/release-group/', {
        'query': query,
        'fmt': 'json',
        'limit': '1',
      });
      await _paceMusicBrainzRequest();
      final mbRes = await _client
          .get(
            mbUri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': _userAgent,
            },
          )
          .timeout(const Duration(seconds: 6));
      if (mbRes.statusCode == 429 || mbRes.statusCode >= 500) {
        return (url: null, hadError: true);
      }
      if (mbRes.statusCode != 200) {
        return (url: null, hadError: hadTransientError);
      }

      final data = jsonDecode(mbRes.body);
      if (data is! Map<String, dynamic>) {
        return (url: null, hadError: hadTransientError);
      }
      final groups = data['release-groups'];
      if (groups is! List || groups.isEmpty) {
        return (url: null, hadError: hadTransientError);
      }
      final first = groups.first;
      if (first is! Map<String, dynamic>) {
        return (url: null, hadError: hadTransientError);
      }
      mbid = (first['id'] ?? '').toString().trim();
      if (!_isValidMbid(mbid)) {
        return (url: null, hadError: hadTransientError);
      }

      final caa = await _fetchCaaReleaseGroup(mbid);
      return (
        url: caa.url,
        hadError: caa.url == null && (hadTransientError || caa.hadError),
      );
    } catch (_) {
      return (url: null, hadError: true);
    }
  }

  Future<({String? url, bool hadError})> _fetchCaaReleaseOrGroup(
    String mbid,
  ) async {
    if (!_isValidMbid(mbid)) return (url: null, hadError: false);
    final rg = await _fetchCaaReleaseGroup(mbid);
    if (rg.url != null) return rg;
    final rel = await _fetchCaaByPath('/release/$mbid');
    if (rel.url != null) return rel;
    return (url: null, hadError: rg.hadError || rel.hadError);
  }

  Future<({String? url, bool hadError})> _fetchCaaReleaseGroup(String mbid) {
    if (!_isValidMbid(mbid)) {
      return Future<({String? url, bool hadError})>.value((
        url: null,
        hadError: false,
      ));
    }
    return _fetchCaaByPath('/release-group/$mbid');
  }

  Future<({String? url, bool hadError})> _fetchCaaByPath(String path) async {
    final res = await _client
        .get(
          Uri.https('coverartarchive.org', path),
          headers: const {
            'Accept': 'application/json',
            'User-Agent': _userAgent,
          },
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode == 429 || res.statusCode >= 500) {
      return (url: null, hadError: true);
    }
    if (res.statusCode != 200) return (url: null, hadError: false);

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return (url: null, hadError: false);
    final images = body['images'];
    if (images is! List || images.isEmpty) return (url: null, hadError: false);

    Map<String, dynamic>? chosen;
    for (final item in images) {
      if (item is Map<String, dynamic> && item['front'] == true) {
        chosen = item;
        break;
      }
    }
    chosen ??= images.first is Map<String, dynamic>
        ? images.first as Map<String, dynamic>
        : null;
    if (chosen == null) return (url: null, hadError: false);

    final thumbs = chosen['thumbnails'];
    String rawUrl = '';
    if (thumbs is Map<String, dynamic>) {
      rawUrl = (thumbs['large'] ?? thumbs['small'] ?? '').toString().trim();
    }
    if (rawUrl.isEmpty) {
      rawUrl = (chosen['image'] ?? '').toString().trim();
    }
    if (rawUrl.startsWith('http://')) {
      rawUrl = 'https://${rawUrl.substring(7)}';
    }
    return (url: rawUrl.isEmpty ? null : rawUrl, hadError: false);
  }

  void clearCache() => _cache.clear();

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
