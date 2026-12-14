import '../api/subsonic_models.dart';

/// Primary deep-link schemes (`kikite` release, `kikitedev` debug) and Onzoku
/// ecosystem aliases (`onzoku`, `onzokudev`).
const Set<String> kSupportedDeepLinkSchemes = {
  'kikite',
  'kikitedev',
  'onzoku',
  'onzokudev',
};

const Set<String> _allowedExactOpenPaths = {
  '/',
  '/home',
  '/search',
  '/library',
  '/downloads',
  '/settings',
};

const Set<String> _allowedOpenResourceTypes = {
  'album',
  'artist',
  'playlist',
  'quick-pick',
};

bool _isAllowedOpenRoute(String route) {
  if (!route.startsWith('/') || route.startsWith('//')) return false;
  final parsed = Uri.tryParse(route);
  if (parsed == null || parsed.hasScheme || parsed.hasAuthority) return false;
  final path = parsed.path;
  if (path.contains('..')) return false;
  final segments = parsed.pathSegments;
  for (final seg in segments) {
    if (seg.isEmpty ||
        seg == '.' ||
        seg == '..' ||
        seg.contains('/') ||
        seg.contains(r'\')) {
      return false;
    }
  }
  if (segments.isEmpty) {
    return path == '/';
  }
  if (segments.length == 1) {
    return _allowedExactOpenPaths.contains('/${segments.first}');
  }
  if (segments.length == 2) {
    return _allowedOpenResourceTypes.contains(segments[0]);
  }
  return false;
}

/// Parsed action from a `kikite://`, `kikitedev://`, or Web `?deeplink=` URI.
sealed class DeepLinkAction {
  const DeepLinkAction();
}

class NavigateRouteDeepLink extends DeepLinkAction {
  const NavigateRouteDeepLink(this.route);
  final String route;
}

class AddServerDeepLink extends DeepLinkAction {
  const AddServerDeepLink({
    required this.url,
    this.name,
    this.apiKey,
    this.username,
  });
  final String url;
  final String? name;
  final String? apiKey;
  final String? username;

  bool get hasApiKey => apiKey != null && apiKey!.isNotEmpty;
}

class JoinSessionDeepLink extends DeepLinkAction {
  const JoinSessionDeepLink({required this.code, this.server});
  final String code;
  final String? server;
}

class PlayTrackDeepLink extends DeepLinkAction {
  const PlayTrackDeepLink({
    required this.trackId,
    this.positionMs,
    this.autoPlay = true,
  });
  final String trackId;
  final int? positionMs;
  final bool autoPlay;
}

/// Parses incoming `kikite://` / `kikitedev://` / `onzoku://` /
/// `onzokudev://` URIs, as well as Web `https://host/?deeplink=...` wrappers,
/// into in-app navigation targets.
DeepLinkAction? parseDeepLinkUri(Uri uri, {int depth = 0}) {
  final embedded = uri.queryParameters['deeplink']?.trim();
  if (embedded != null && embedded.isNotEmpty) {
    if (depth >= 1) return null;
    final inner = Uri.tryParse(embedded);
    if (inner != null &&
        kSupportedDeepLinkSchemes.contains(inner.scheme.toLowerCase())) {
      return parseDeepLinkUri(inner, depth: depth + 1);
    }
  }

  final scheme = uri.scheme.toLowerCase();
  final segments = [
    for (final s in uri.pathSegments)
      if (s.trim().isNotEmpty) s.trim(),
  ];

  if (scheme == 'http' || scheme == 'https') {
    if (segments.length >= 2 &&
        segments.first == 'share' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty) {
      final rawShareId = segments[1];
      if (rawShareId == '.' ||
          rawShareId == '..' ||
          rawShareId.contains('/') ||
          rawShareId.contains(r'\')) {
        return null;
      }
      final serverOrigin = Uri(
        scheme: scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
      ).toString();
      final shareId = Uri.encodeComponent(rawShareId);
      final qp = <String, String>{
        ...uri.queryParameters,
        if (!uri.queryParameters.containsKey('server')) 'server': serverOrigin,
      };
      return NavigateRouteDeepLink(
        Uri(
          path: '/share/$shareId',
          queryParameters: qp.isEmpty ? null : qp,
        ).toString(),
      );
    }
    return null;
  }

  if (!kSupportedDeepLinkSchemes.contains(scheme)) {
    return null;
  }
  final host = uri.host.toLowerCase();

  switch (host) {
    case 'home':
      return const NavigateRouteDeepLink('/');
    case 'album':
      if (segments.isNotEmpty) {
        return NavigateRouteDeepLink(
          '/album/${Uri.encodeComponent(segments.first)}',
        );
      }
      return null;
    case 'artist':
      if (segments.isNotEmpty) {
        return NavigateRouteDeepLink(
          '/artist/${Uri.encodeComponent(segments.first)}',
        );
      }
      return null;
    case 'playlist':
      if (segments.isNotEmpty) {
        return NavigateRouteDeepLink(
          '/playlist/${Uri.encodeComponent(segments.first)}',
        );
      }
      return null;
    case 'search':
      final q = uri.queryParameters['q']?.trim();
      if (q != null && q.isNotEmpty) {
        return NavigateRouteDeepLink('/search?q=${Uri.encodeQueryComponent(q)}');
      }
      return const NavigateRouteDeepLink('/search');
    case 'downloads':
      return const NavigateRouteDeepLink('/downloads');
    case 'library':
      final tab = uri.queryParameters['tab']?.trim();
      if (tab != null && tab.isNotEmpty) {
        return NavigateRouteDeepLink(
          '/library?tab=${Uri.encodeQueryComponent(tab)}',
        );
      }
      return const NavigateRouteDeepLink('/library');
    case 'settings':
      return const NavigateRouteDeepLink('/settings');
    case 'open':
      final rawRoute = (uri.queryParameters['route'] ?? '').trim();
      if (rawRoute.isNotEmpty) {
        return _isAllowedOpenRoute(rawRoute)
            ? NavigateRouteDeepLink(rawRoute)
            : null;
      }
      if (segments.isNotEmpty) {
        final candidate = '/${segments.join('/')}';
        return _isAllowedOpenRoute(candidate)
            ? NavigateRouteDeepLink(candidate)
            : null;
      }
      return const NavigateRouteDeepLink('/');
    case 'add-server':
      final rawUrl = (uri.queryParameters['url'] ?? '').trim();
      if (rawUrl.isEmpty) return null;
      final parsed = Uri.tryParse(rawUrl);
      if (parsed == null ||
          (parsed.scheme != 'http' && parsed.scheme != 'https') ||
          parsed.host.isEmpty ||
          parsed.userInfo.isNotEmpty) {
        return null;
      }
      final name = uri.queryParameters['name']?.trim();
      final apiKey =
          (uri.queryParameters['apiKey'] ?? uri.queryParameters['apikey'])
              ?.trim();
      final username =
          (uri.queryParameters['user'] ?? uri.queryParameters['username'])
              ?.trim();
      return AddServerDeepLink(
        url: rawUrl,
        name: name?.isEmpty == true ? null : name,
        apiKey: apiKey?.isEmpty == true ? null : apiKey,
        username: username?.isEmpty == true ? null : username,
      );
    case 'session':
      final rawCode =
          (segments.isNotEmpty
                  ? segments.first
                  : (uri.queryParameters['code'] ?? ''))
              .trim()
              .toUpperCase();
      if (rawCode.isEmpty || !RegExp(r'^[A-Z0-9]{4,16}$').hasMatch(rawCode)) {
        return null;
      }
      final rawServer = uri.queryParameters['server']?.trim();
      String? validServer;
      if (rawServer != null && rawServer.isNotEmpty) {
        final parsedServer = Uri.tryParse(rawServer);
        if (parsedServer != null &&
            (parsedServer.scheme == 'http' || parsedServer.scheme == 'https') &&
            parsedServer.host.isNotEmpty &&
            parsedServer.userInfo.isEmpty) {
          validServer = rawServer;
        }
      }
      return JoinSessionDeepLink(code: rawCode, server: validServer);
    case 'track':
    case 'play':
      if (uri.path.contains('..') || segments.length > 1) {
        return null;
      }
      final rawTrackId =
          (segments.isNotEmpty
                  ? segments.first
                  : (uri.queryParameters['trackId'] ?? ''))
              .trim();
      if (rawTrackId.isEmpty ||
          rawTrackId == '.' ||
          rawTrackId == '..' ||
          rawTrackId.contains('..') ||
          rawTrackId.contains('/') ||
          rawTrackId.contains(r'\')) {
        return null;
      }
      int? positionMs;
      final rawPos = uri.queryParameters['positionMs']?.trim();
      if (rawPos != null && rawPos.isNotEmpty) {
        final parsedPos = int.tryParse(rawPos);
        if (parsedPos != null) {
          positionMs = parsedPos < 0 ? 0 : parsedPos;
        }
      }
      final rawAutoPlay = uri.queryParameters['autoPlay']?.trim().toLowerCase();
      final autoPlay = rawAutoPlay != '0' && rawAutoPlay != 'false';
      return PlayTrackDeepLink(
        trackId: rawTrackId,
        positionMs: positionMs,
        autoPlay: autoPlay,
      );
    case 'share':
      if (segments.isNotEmpty) {
        final shareId = Uri.encodeComponent(segments.first);
        return NavigateRouteDeepLink(
          Uri(
            path: '/share/$shareId',
            queryParameters:
                uri.queryParameters.isEmpty ? null : uri.queryParameters,
          ).toString(),
        );
      }
      return null;
    default:
      return null;
  }
}

/// Parses a raw CLI argument or URL string into a [DeepLinkAction].
DeepLinkAction? parseDeepLinkString(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final withoutQuery = trimmed.split('?').first.split('#').first;
  if (RegExp(r'(^|/)\.\.(/|$)').hasMatch(withoutQuery)) {
    return null;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  return parseDeepLinkUri(uri);
}

/// Builds a `kikite://` link for an in-app route such as `/album/al-1`.
Uri buildKikiteDeepLinkUri(
  String routePath, {
  bool dev = false,
}) {
  final scheme = dev ? 'kikitedev' : 'kikite';
  final parsed = Uri.tryParse(routePath.startsWith('/') ? routePath : '/$routePath');
  if (parsed == null || parsed.pathSegments.isEmpty) {
    return Uri(scheme: scheme, host: 'home');
  }
  final host = parsed.pathSegments.first;
  final rest = parsed.pathSegments.skip(1).toList(growable: false);
  return Uri(
    scheme: scheme,
    host: host,
    pathSegments: rest,
    queryParameters: parsed.queryParameters.isEmpty ? null : parsed.queryParameters,
  );
}

/// Builds a `kikite://session/<CODE>` deep link for sharing a listening session.
Uri buildKikiteSessionDeepLinkUri(
  String joinCode, {
  String? serverUrl,
  bool dev = false,
}) {
  final scheme = dev ? 'kikitedev' : 'kikite';
  final cleanCode = joinCode.trim().toUpperCase();
  final cleanServer = serverUrl?.trim() ?? '';
  return Uri(
    scheme: scheme,
    host: 'session',
    pathSegments: [cleanCode],
    queryParameters: cleanServer.isEmpty ? null : {'server': cleanServer},
  );
}

/// Builds a `kikite://add-server?...` deep link for opening a server in the native app.
Uri buildKikiteAddServerDeepLinkUri({
  required String url,
  String? name,
  String? apiKey,
  String? username,
  bool dev = false,
}) {
  final scheme = dev ? 'kikitedev' : 'kikite';
  final qp = <String, String>{
    'url': url.trim(),
    if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
    if (apiKey != null && apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
    if (username != null && username.trim().isNotEmpty) 'user': username.trim(),
  };
  return Uri(
    scheme: scheme,
    host: 'add-server',
    queryParameters: qp,
  );
}

/// Builds a lightweight [ServerConfig] prefill from an [AddServerDeepLink].
ServerConfig serverPrefillFromDeepLink(AddServerDeepLink link) {
  final uri = Uri.tryParse(link.url);
  final fallbackName = (uri?.host.isNotEmpty == true) ? uri!.host : 'Server';
  return ServerConfig(
    id: '',
    name: link.name ?? fallbackName,
    baseUrl: link.url,
    authMode: link.hasApiKey ? AuthMode.apiKey : AuthMode.token,
    username: link.username ?? '',
    credential: link.hasApiKey ? link.apiKey! : '',
  );
}
