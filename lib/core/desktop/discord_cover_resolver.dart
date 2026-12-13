import 'dart:convert';

import 'package:http/http.dart' as http;

import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import 'discord_rpc_service.dart';

class DiscordCoverResolver {
  DiscordCoverResolver({http.Client? httpClient})
    : _client = httpClient ?? http.Client(),
      _ownsClient = httpClient == null;

  static const String _userAgent =
      'Kikite/1.0.0 (https://github.com/rapidfuge/kikite)';

  final http.Client _client;
  final bool _ownsClient;
  final Map<String, String> _cache = {};

  /// Returns `true` when [rawUrl] targets a non-LAN HTTP(S) origin usable by Discord.
  static bool isPublicUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    final host = uri.host.toLowerCase();
    if (host.isEmpty ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host.endsWith('.local')) {
      return false;
    }
    if (RegExp(r'^10\.').hasMatch(host) ||
        RegExp(r'^192\.168\.').hasMatch(host) ||
        RegExp(r'^172\.(1[6-9]|2[0-9]|3[01])\.').hasMatch(host)) {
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
        '${priority.id}|${server?.id ?? ""}|${track.albumId}|${track.album}|${track.artist}';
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
    if (serverUrl == null &&
        server != null &&
        track.coverArt.isNotEmpty &&
        isPublicUrl(server.baseUrl)) {
      final candidate =
          buildCoverArtUri(server, track.coverArt, size: 512).toString();
      if (isPublicUrl(candidate)) {
        serverUrl = candidate;
      }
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
      if (mbid.isNotEmpty) {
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
      if (mbid.isEmpty) return null;

      return await _fetchCaaReleaseGroup(mbid);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _fetchCaaReleaseOrGroup(String mbid) async {
    return (await _fetchCaaReleaseGroup(mbid)) ??
        await _fetchCaaByPath('/release/$mbid');
  }

  Future<String?> _fetchCaaReleaseGroup(String mbid) =>
      _fetchCaaByPath('/release-group/$mbid');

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
