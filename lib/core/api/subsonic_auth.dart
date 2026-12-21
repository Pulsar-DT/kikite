import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'subsonic_models.dart';

const String subsonicApiVersion = '1.16.1';

/// Returns the per-platform client name sent in the Subsonic `c=` parameter.
String platformClientName() {
  if (kIsWeb) return 'Kikite Web';
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
      return 'Kikite Mobile';
    case TargetPlatform.linux:
    case TargetPlatform.windows:
    case TargetPlatform.macOS:
    case TargetPlatform.fuchsia:
      return 'Kikite Desktop';
  }
}

String normalizeServerUrl(String raw) {
  var url = raw.trim();
  if (url.isEmpty) return '';
  final lower = url.toLowerCase();
  if (lower.startsWith('local://')) {
    return url;
  }
  if (lower.startsWith('http://')) {
    url = 'http://${url.substring(7)}';
  } else if (lower.startsWith('https://')) {
    url = 'https://${url.substring(8)}';
  } else {
    url = 'https://$url';
  }
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  if (url.toLowerCase().endsWith('/rest')) {
    url = url.substring(0, url.length - 5);
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
  }
  return url;
}

Map<String, String> buildAuthParams(
  ServerConfig server, {
  Map<String, String> extra = const {},
  String? clientName,
  String? saltOverride,
}) {
  final params = <String, String>{
    'v': subsonicApiVersion,
    'c': clientName ?? platformClientName(),
    'f': 'json',
    ...extra,
  };
  switch (server.authMode) {
    case AuthMode.local:
      return <String, String>{};
    case AuthMode.apiKey:
      params['apiKey'] = server.credential;
    case AuthMode.token:
      final (String salt, String tokenDigest) = saltOverride != null
          ? (
              saltOverride,
              md5
                  .convert(utf8.encode('${server.credential}$saltOverride'))
                  .toString(),
            )
          : _stableSessionToken(server.id, server.credential);
      params['u'] = server.username;
      params['s'] = salt;
      params['t'] = tokenDigest;
    case AuthMode.legacy:
      params['u'] = server.username;
      params['p'] = server.credential;
  }
  return params;
}

/// Builds an authenticated `/rest/getCoverArt` URI, or returns an absolute URL unchanged
/// (appending `size=` only for URLs targeting the configured server or Subsonic cover endpoints).
Uri? buildCoverArtUri(
  ServerConfig? server,
  String coverIdOrUrl, {
  int? size,
  String? saltOverride,
}) {
  if (coverIdOrUrl.isEmpty) return null;
  if (coverIdOrUrl.startsWith('http://') || coverIdOrUrl.startsWith('https://')) {
    final parsed = Uri.tryParse(coverIdOrUrl);
    if (parsed == null) return null;
    if (size != null &&
        size > 0 &&
        !parsed.queryParameters.containsKey('size') &&
        _canAppendCoverSize(server, parsed)) {
      return parsed.replace(
        queryParameters: {
          ...parsed.queryParameters,
          'size': size.toString(),
        },
      );
    }
    return parsed;
  }
  if (server == null || server.isLocal) return null;
  final base = normalizeServerUrl(server.effectiveBaseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  final extra = <String, String>{'id': coverIdOrUrl};
  if (size != null && size > 0) {
    extra['size'] = size.toString();
  }
  return baseUri.replace(
    path: '${baseUri.path}/rest/getCoverArt.view',
    queryParameters: buildAuthParams(
      server,
      extra: extra,
      saltOverride: saltOverride,
    ),
  );
}

/// Builds an authenticated `/rest/stream.view` URI for streaming a track.
Uri? buildStreamUri(
  ServerConfig? server,
  String trackId, {
  int? maxBitRate,
  String? format,
  int? timeOffset,
  bool estimateContentLength = false,
  String? saltOverride,
}) {
  if (trackId.isEmpty || server == null || server.isLocal) return null;
  final base = normalizeServerUrl(server.effectiveBaseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  final extra = <String, String>{'id': trackId};
  if (maxBitRate != null && maxBitRate > 0) {
    extra['maxBitRate'] = maxBitRate.toString();
  }
  if (format != null && format.isNotEmpty) {
    extra['format'] = format;
  }
  if (timeOffset != null && timeOffset > 0) {
    extra['timeOffset'] = timeOffset.toString();
  }
  if (estimateContentLength) {
    extra['estimateContentLength'] = 'true';
  }
  return baseUri.replace(
    path: '${baseUri.path}/rest/stream.view',
    queryParameters: buildAuthParams(
      server,
      extra: extra,
      saltOverride: saltOverride,
    ),
  );
}

/// Builds an unauthenticated `/rest/publicCover.view` URI for a shared asset.
Uri? buildPublicShareCoverUri(
  String baseUrl,
  String shareId,
  String coverIdOrUrl, {
  String? password,
  int? size,
}) {
  if (coverIdOrUrl.isEmpty || shareId.isEmpty) return null;
  if (coverIdOrUrl.startsWith('http://') || coverIdOrUrl.startsWith('https://')) {
    return buildCoverArtUri(null, coverIdOrUrl, size: size);
  }
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  final query = <String, String>{
    'share': shareId,
    'id': coverIdOrUrl,
  };
  if (password != null && password.isNotEmpty) {
    query['pass'] = password;
  }
  if (size != null && size > 0) {
    query['size'] = size.toString();
  }
  return baseUri.replace(
    path: '${baseUri.path}/rest/publicCover.view',
    queryParameters: query,
  );
}

/// Builds an unauthenticated `/rest/shareStream.view` URI for streaming a shared track.
Uri? buildPublicShareStreamUri(
  String baseUrl,
  String shareId,
  String trackId, {
  String? password,
}) {
  if (shareId.isEmpty || trackId.isEmpty) return null;
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  final query = <String, String>{
    'shareId': shareId,
    'id': trackId,
  };
  if (password != null && password.isNotEmpty) {
    query['pass'] = password;
  }
  return baseUri.replace(
    path: '${baseUri.path}/rest/shareStream.view',
    queryParameters: query,
  );
}

/// Builds a guest-authenticated `/rest/onzoku/sessions/guest/events` SSE URI.
Uri? buildGuestSessionEventsUri(
  String baseUrl, {
  required String sessionId,
  required String deviceId,
  required String code,
  required String guestToken,
}) {
  if (sessionId.isEmpty || deviceId.isEmpty || code.isEmpty || guestToken.isEmpty) {
    return null;
  }
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  return baseUri.replace(
    path: '${baseUri.path}/rest/onzoku/sessions/guest/events',
    queryParameters: {
      'sessionId': sessionId,
      'deviceId': deviceId,
      'code': code.trim().toUpperCase(),
      'guestToken': guestToken,
    },
  );
}

/// Builds a guest-authenticated `/rest/onzoku/sessions/guest/track` URI.
Uri? buildGuestSessionTrackUri(
  String baseUrl, {
  required String sessionId,
  required String code,
  required String trackId,
  required String guestToken,
}) {
  if (sessionId.isEmpty || code.isEmpty || trackId.isEmpty || guestToken.isEmpty) {
    return null;
  }
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  return baseUri.replace(
    path: '${baseUri.path}/rest/onzoku/sessions/guest/track',
    queryParameters: {
      'sessionId': sessionId,
      'code': code.trim().toUpperCase(),
      'id': trackId,
      'guestToken': guestToken,
    },
  );
}

/// Builds a guest-authenticated `/rest/onzoku/sessions/guest/stream` URI.
Uri? buildGuestSessionStreamUri(
  String baseUrl, {
  required String sessionId,
  required String code,
  required String trackId,
  required String guestToken,
  int? maxBitRate,
  String? format,
}) {
  if (sessionId.isEmpty || code.isEmpty || trackId.isEmpty || guestToken.isEmpty) {
    return null;
  }
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  final query = <String, String>{
    'sessionId': sessionId,
    'code': code.trim().toUpperCase(),
    'id': trackId,
    'guestToken': guestToken,
  };
  if (maxBitRate != null && maxBitRate > 0) {
    query['maxBitRate'] = maxBitRate.toString();
  }
  if (format != null && format.isNotEmpty) {
    query['format'] = format;
  }
  return baseUri.replace(
    path: '${baseUri.path}/rest/onzoku/sessions/guest/stream',
    queryParameters: query,
  );
}

/// Builds a guest-authenticated `/rest/onzoku/sessions/guest/coverArt` URI.
Uri? buildGuestSessionCoverArtUri(
  String baseUrl, {
  required String sessionId,
  required String code,
  required String trackId,
  required String guestToken,
  int? size,
}) {
  if (sessionId.isEmpty || code.isEmpty || trackId.isEmpty || guestToken.isEmpty) {
    return null;
  }
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  final query = <String, String>{
    'sessionId': sessionId,
    'code': code.trim().toUpperCase(),
    'id': trackId,
    'guestToken': guestToken,
  };
  if (size != null && size > 0) {
    query['size'] = size.toString();
  }
  return baseUri.replace(
    path: '${baseUri.path}/rest/onzoku/sessions/guest/coverArt',
    queryParameters: query,
  );
}

/// Builds a guest-authenticated `/rest/onzoku/sessions/guest/lyrics` URI.
Uri? buildGuestSessionLyricsUri(
  String baseUrl, {
  required String sessionId,
  required String code,
  required String trackId,
  required String guestToken,
  bool enhanced = true,
}) {
  if (sessionId.isEmpty || code.isEmpty || trackId.isEmpty || guestToken.isEmpty) {
    return null;
  }
  final base = normalizeServerUrl(baseUrl);
  if (base.isEmpty) return null;
  final baseUri = Uri.tryParse(base);
  if (baseUri == null || baseUri.host.isEmpty) return null;
  return baseUri.replace(
    path: '${baseUri.path}/rest/onzoku/sessions/guest/lyrics',
    queryParameters: {
      'sessionId': sessionId,
      'code': code.trim().toUpperCase(),
      'id': trackId,
      'guestToken': guestToken,
      if (enhanced) 'enhanced': 'true',
    },
  );
}

bool _canAppendCoverSize(ServerConfig? server, Uri parsed) {
  if (server != null && !server.isLocal) {
    for (final candidate in [server.effectiveBaseUrl, server.baseUrl, server.localUrl]) {
      final base = normalizeServerUrl(candidate ?? '');
      if (base.isEmpty) continue;
      final serverUri = Uri.tryParse(base);
      if (serverUri != null &&
          serverUri.host.isNotEmpty &&
          parsed.host.toLowerCase() == serverUri.host.toLowerCase()) {
        return true;
      }
    }
  }
  final path = parsed.path;
  return path.endsWith('/rest/publicCover.view') ||
      path.endsWith('/rest/getCoverArt.view') ||
      path.endsWith('/rest/onzoku/sessions/guest/coverArt');
}

final Map<String, String> _sessionSalts = {};
final Map<(String, String), (String, String)> _sessionTokenCache = {};

/// Clears cached Subsonic session salts and MD5 auth tokens for [serverId],
/// or for all servers when [serverId] is null.
void clearSessionTokenCache([String? serverId]) {
  if (serverId == null) {
    _sessionSalts.clear();
    _sessionTokenCache.clear();
    return;
  }
  _sessionSalts.remove(serverId);
  _sessionTokenCache.removeWhere((key, _) => key.$1 == serverId);
}

String _stableSessionSalt(String serverId) => _sessionSalts.putIfAbsent(
  serverId,
  _randomSalt,
);

(String, String) _stableSessionToken(String serverId, String credential) =>
    _sessionTokenCache.putIfAbsent((serverId, credential), () {
      final salt = _stableSessionSalt(serverId);
      final digest = md5.convert(utf8.encode('$credential$salt')).toString();
      return (salt, digest);
    });

String _randomSalt() {
  final rng = Random.secure();
  final bytes = List<int>.generate(8, (_) => rng.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
