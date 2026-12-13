import '../api/subsonic_models.dart';

/// Primary deep-link schemes (`kikite` release, `kikitedev` debug) and legacy
/// aliases (`dino`, `dinodev`).
const Set<String> kSupportedDeepLinkSchemes = {
  'kikite',
  'kikitedev',
  'dino',
  'dinodev',
};

/// Parsed action from a `kikite://`, `kikitedev://`, or Web `?deeplink=` URI.
sealed class DeepLinkAction {
  const DeepLinkAction();
}

class NavigateRouteDeepLink extends DeepLinkAction {
  const NavigateRouteDeepLink(this.route);
  final String route;
}

class AddServerDeepLink extends DeepLinkAction {
  const AddServerDeepLink({required this.url, this.name});
  final String url;
  final String? name;
}

/// Parses incoming `kikite://` / `kikitedev://` (and legacy `dino://` /
/// `dinodev://`) URIs, as well as Web `https://host/?deeplink=...` wrappers,
/// into in-app navigation targets.
DeepLinkAction? parseDeepLinkUri(Uri uri) {
  final embedded = uri.queryParameters['deeplink']?.trim();
  if (embedded != null && embedded.isNotEmpty) {
    final inner = Uri.tryParse(embedded);
    if (inner != null &&
        kSupportedDeepLinkSchemes.contains(inner.scheme.toLowerCase())) {
      return parseDeepLinkUri(inner);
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
        uri.authority.isNotEmpty) {
      final shareId = Uri.encodeComponent(segments[1]);
      final qp = <String, String>{
        ...uri.queryParameters,
        if (!uri.queryParameters.containsKey('server'))
          'server': '$scheme://${uri.authority}',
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
      if (rawRoute.startsWith('/')) {
        return NavigateRouteDeepLink(rawRoute);
      }
      if (segments.isNotEmpty) {
        return NavigateRouteDeepLink('/${segments.join('/')}');
      }
      return const NavigateRouteDeepLink('/');
    case 'add-server':
      final rawUrl = (uri.queryParameters['url'] ?? '').trim();
      if (rawUrl.isEmpty) return null;
      final parsed = Uri.tryParse(rawUrl);
      if (parsed == null || (parsed.scheme != 'http' && parsed.scheme != 'https')) {
        return null;
      }
      final name = uri.queryParameters['name']?.trim();
      return AddServerDeepLink(url: rawUrl, name: name?.isEmpty == true ? null : name);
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

/// Builds a lightweight [ServerConfig] prefill from an [AddServerDeepLink].
ServerConfig serverPrefillFromDeepLink(AddServerDeepLink link) {
  final uri = Uri.tryParse(link.url);
  final fallbackName = (uri?.host.isNotEmpty == true) ? uri!.host : 'Server';
  return ServerConfig(
    id: '',
    name: link.name ?? fallbackName,
    baseUrl: link.url,
    authMode: AuthMode.token,
    credential: '',
  );
}
