import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../version.dart';
import 'discord_rpc_service.dart';

class DiscordCoverResolver {
  DiscordCoverResolver({http.Client? httpClient})
    : _client = httpClient ?? http.Client(),
      _ownsClient = httpClient == null;

  static const String _userAgent =
      'Kikite/$kAppVersion (https://github.com/rapidfuge/kikite)';

  final http.Client _client;
  final bool _ownsClient;
  final Map<String, String> _cache = {};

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
    for (final key in uri.queryParametersAll.keys) {
      if (_sensitiveQueryParams.contains(key.toLowerCase())) {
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

  /// Resolves the best cover URL for [track], caching by `(priority, album, artist)`.
  Future<String?> resolveCoverUrl({
    required Track track,
    required DiscordImagePriority priority,
    required ServerConfig? server,
    SubsonicClient? client,
  }) async {
    final key =
        '${priority.id}|${server?.id ?? ''}|${track.albumId}|${track.album}|${track.artist}';
    final cached = _cache[key];
    if (cached != null) return cached.isEmpty ? null : cached;

    String? serverUrl;
    AlbumInfo? albumInfo;
    if (server != null && client != null && track.albumId.isNotEmpty) {
      try {
        albumInfo = await client.getAlbumInfo2(track.albumId);
        serverUrl = _normalizeServerImageUrl(
          endpointUrl: albumInfo.largeImageUrl,
          server: server,
        );
      } catch (_) {}
    }
    final mbzFirst =
        priority == DiscordImagePriority.musicbrainz ||
        !(serverUrl != null && isPublicUrl(serverUrl));

    String? resolved;
    if (mbzFirst) {
      resolved = await _fetchMusicBrainzCover(
        artist: track.formattedArtist.isNotEmpty
            ? track.formattedArtist
            : track.artist,
        album: track.album,
        knownMbid: albumInfo?.musicBrainzId,
      );
      resolved ??= serverUrl;
    } else {
      resolved = serverUrl;
    }

    if (resolved != null && !isPublicUrl(resolved)) {
      resolved = null;
    }

    _cache[key] = resolved ?? '';
    return resolved;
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
        port: configured.hasPort ? configured.port : null,
      );
    }
    final str = effective.toString();
    return isPublicUrl(str) ? str : null;
  }

  Future<String?> _fetchMusicBrainzCover({
    required String artist,
    required String album,
    String? knownMbid,
  }) async {
    try {
      var mbid = (knownMbid ?? '').trim();
      if (mbid.isNotEmpty && _isValidMbid(mbid)) {
        final direct = await _fetchCaaReleaseOrGroup(mbid);
        if (direct != null) return direct;
      }

      final cleanArtist = artist.replaceAll('"', '').trim();
      final cleanAlbum = album.replaceAll('"', '').trim();
      if (cleanArtist.isEmpty || cleanAlbum.isEmpty) return null;

      final query = 'artist:"$cleanArtist" AND releasegroup:"$cleanAlbum"';
      final mbUri = Uri.https('musicbrainz.org', '/ws/2/release-group/', {
        'query': query,
        'fmt': 'json',
        'limit': '1',
      });
      final mbRes = await _client
          .get(
            mbUri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': _userAgent,
            },
          )
          .timeout(const Duration(seconds: 6));
      if (mbRes.statusCode != 200) return null;

      final data = jsonDecode(mbRes.body);
      if (data is! Map<String, dynamic>) return null;
      final groups = data['release-groups'];
      if (groups is! List || groups.isEmpty) return null;
      final first = groups.first;
      if (first is! Map<String, dynamic>) return null;
      mbid = (first['id'] ?? '').toString().trim();
      if (!_isValidMbid(mbid)) return null;

      return await _fetchCaaReleaseGroup(mbid);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _fetchCaaReleaseOrGroup(String mbid) async {
    if (!_isValidMbid(mbid)) return null;
    return (await _fetchCaaReleaseGroup(mbid)) ??
        await _fetchCaaByPath('/release/$mbid');
  }

  Future<String?> _fetchCaaReleaseGroup(String mbid) {
    if (!_isValidMbid(mbid)) return Future<String?>.value(null);
    return _fetchCaaByPath('/release-group/$mbid');
  }

  Future<String?> _fetchCaaByPath(String path) async {
    final res = await _client
        .get(
          Uri.https('coverartarchive.org', path),
          headers: const {
            'Accept': 'application/json',
            'User-Agent': _userAgent,
          },
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return null;
    final images = body['images'];
    if (images is! List || images.isEmpty) return null;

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
    if (chosen == null) return null;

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
    return rawUrl.isEmpty ? null : rawUrl;
  }

  void clearCache() => _cache.clear();

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
