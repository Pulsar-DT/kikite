/// Pure-Dart parser and validator for QR code login / server onboarding
/// payloads (`onzoku://login?...`, `kikite://add-server?...`, JSON objects,
/// pairing URLs, invite URLs, and direct `http(s)://` server URLs).
library;

import 'dart:convert';

import '../routing/deep_link.dart';

/// Parsed result of a scanned or pasted QR login payload.
sealed class QrLoginPayload {
  const QrLoginPayload();
}

/// Server connection credentials / URL to prefill the login form.
class QrServerCredentialsPayload extends QrLoginPayload {
  const QrServerCredentialsPayload({
    required this.url,
    this.name,
    this.username,
    this.apiKey,
    this.password,
    this.localUrl,
  });

  /// Validated `http://` or `https://` server base URL.
  final String url;

  /// Optional human-friendly server name.
  final String? name;

  /// Optional username.
  final String? username;

  /// Optional API key (preferred auth mode when present).
  final String? apiKey;

  /// Optional password (used when `apiKey` is not provided).
  final String? password;

  /// Optional local LAN URL.
  final String? localUrl;

  bool get hasApiKey => apiKey != null && apiKey!.isNotEmpty;
  bool get hasPassword => password != null && password!.isNotEmpty;
}

/// Device pairing QR payload (e.g. `https://music.example.com/pair/ABCD-1234`
/// or `onzoku://pair/ABCD-1234`).
class QrPairingPayload extends QrLoginPayload {
  const QrPairingPayload({
    required this.route,
    required this.code,
    this.serverUrl,
  });

  /// In-app GoRouter route (e.g. `/pair/ABCD-1234`).
  final String route;

  /// Normalized uppercase pairing code.
  final String code;

  /// Optional server origin if embedded in an HTTP(S) pairing URL.
  final String? serverUrl;
}

/// One-time user invite QR payload (e.g. `https://music.example.com/invite/...`
/// or `onzoku://invite?server=...&token=...`).
class QrInvitePayload extends QrLoginPayload {
  const QrInvitePayload({
    required this.route,
    required this.token,
    this.serverUrl,
  });

  /// In-app GoRouter route (e.g. `/invite/<token>?server=...`).
  final String route;

  /// Invite token.
  final String token;

  /// Optional server URL.
  final String? serverUrl;
}

/// Validation / parsing error when a QR payload is invalid or unsafe.
class QrLoginParseException implements Exception {
  const QrLoginParseException(this.message);
  final String message;

  @override
  String toString() => message;
}

final RegExp _controlCharsRe = RegExp(r'[\x00-\x1F\x7F]');

/// Validates that [raw] is a safe `http://` or `https://` URL without
/// embedded credentials (`userInfo`) or control characters.
String? validateSafeHttpUrl(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (_controlCharsRe.hasMatch(trimmed)) return null;
  if (trimmed.contains(RegExp(r'\s'))) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  if (uri.host.isEmpty) return null;
  if (uri.userInfo.isNotEmpty) return null;
  if (uri.hasPort && (uri.port <= 0 || uri.port > 65535)) return null;
  return trimmed;
}

String? _cleanOptionalField(Object? raw) {
  if (raw == null) return null;
  if (raw is! String) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (_controlCharsRe.hasMatch(trimmed)) return null;
  return trimmed;
}

/// Parses a QR login string into a [QrLoginPayload].
///
/// Throws [QrLoginParseException] if the payload is malformed, unsupported, or
/// contains an unsafe (non-`http`/`https`, credential-bearing, or control-char)
/// URL.
QrLoginPayload parseQrLoginPayload(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw const QrLoginParseException('QR payload is empty.');
  }

  // 1. JSON payload: {"url": "...", "username": "...", "apiKey": "..."}
  if (trimmed.startsWith('{')) {
    return _parseJsonPayload(trimmed);
  }

  // 2. URI payload: onzoku://login?..., kikite://add-server?...,
  //    https://host/pair/CODE, https://host/invite/TOKEN, or plain http(s) URL.
  if (_controlCharsRe.hasMatch(trimmed)) {
    throw const QrLoginParseException(
      'QR payload contains invalid control characters.',
    );
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) {
    throw const QrLoginParseException(
      'Unsupported QR payload. Expected an onzoku://, kikite://, https:// URL, or JSON object.',
    );
  }

  final scheme = uri.scheme.toLowerCase();

  // 2a. Custom app schemes: onzoku://, onzokudev://, kikite://, kikitedev://
  if (kSupportedDeepLinkSchemes.contains(scheme)) {
    final host = uri.host.toLowerCase();
    if (host == 'login' || host == 'add-server') {
      return _parseLoginQueryParams(uri.queryParameters);
    }

    final deepLink = parseDeepLinkUri(uri);
    if (deepLink is AcceptInviteDeepLink) {
      return QrInvitePayload(
        route: inviteRouteForDeepLink(deepLink),
        token: deepLink.token,
        serverUrl: deepLink.server,
      );
    }
    if (deepLink is NavigateRouteDeepLink &&
        deepLink.route.startsWith('/pair/')) {
      final code = Uri.decodeComponent(
        deepLink.route.substring('/pair/'.length).split('?').first,
      );
      return QrPairingPayload(route: deepLink.route, code: code);
    }
    throw const QrLoginParseException(
      'Unsupported login link. Expected login, add-server, pair, or invite.',
    );
  }

  // 2b. HTTP(S) URLs: check for pairing/invite deep links first, then treat as
  //     a direct server URL.
  if (scheme == 'http' || scheme == 'https') {
    final safeUrl = validateSafeHttpUrl(trimmed);
    if (safeUrl == null) {
      throw const QrLoginParseException(
        'Invalid or unsafe server URL. Only http:// and https:// URLs without embedded credentials are allowed.',
      );
    }

    final deepLink = parseDeepLinkUri(uri);
    if (deepLink is AcceptInviteDeepLink) {
      return QrInvitePayload(
        route: inviteRouteForDeepLink(deepLink),
        token: deepLink.token,
        serverUrl: deepLink.server,
      );
    }
    if (deepLink is NavigateRouteDeepLink &&
        deepLink.route.startsWith('/pair/')) {
      final code = Uri.decodeComponent(
        deepLink.route.substring('/pair/'.length).split('?').first,
      );
      final origin = Uri(
        scheme: scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
      ).toString();
      return QrPairingPayload(
        route: deepLink.route,
        code: code,
        serverUrl: origin,
      );
    }

    // Direct http(s):// server URL.
    return QrServerCredentialsPayload(
      url: safeUrl,
      name: uri.host,
    );
  }

  throw QrLoginParseException(
    'Unsupported URL scheme "$scheme". Only http, https, onzoku, and kikite links are allowed.',
  );
}

QrServerCredentialsPayload _parseJsonPayload(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw const QrLoginParseException('Invalid JSON in QR payload.');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const QrLoginParseException(
      'JSON QR payload must be an object with a "url" field.',
    );
  }

  final rawUrl =
      decoded['url'] ??
      decoded['server'] ??
      decoded['baseUrl'] ??
      decoded['base_url'] ??
      decoded['host'];
  if (rawUrl is! String || rawUrl.trim().isEmpty) {
    throw const QrLoginParseException(
      'JSON QR payload is missing a valid "url" field.',
    );
  }
  final safeUrl = validateSafeHttpUrl(rawUrl);
  if (safeUrl == null) {
    throw const QrLoginParseException(
      'Invalid or unsafe server URL in JSON payload. Only http:// and https:// URLs without embedded credentials are allowed.',
    );
  }

  final rawLocalUrl = decoded['localUrl'] ?? decoded['local_url'];
  String? safeLocalUrl;
  if (rawLocalUrl != null) {
    if (rawLocalUrl is! String) {
      throw const QrLoginParseException('Invalid "localUrl" in JSON payload.');
    }
    if (rawLocalUrl.trim().isNotEmpty) {
      safeLocalUrl = validateSafeHttpUrl(rawLocalUrl);
      if (safeLocalUrl == null) {
        throw const QrLoginParseException(
          'Invalid or unsafe "localUrl" in JSON payload.',
        );
      }
    }
  }

  return QrServerCredentialsPayload(
    url: safeUrl,
    name: _cleanOptionalField(decoded['name'] ?? decoded['serverName']),
    username: _cleanOptionalField(decoded['username'] ?? decoded['user']),
    apiKey: _cleanOptionalField(
      decoded['apiKey'] ??
          decoded['apikey'] ??
          decoded['api_key'] ??
          decoded['token'] ??
          decoded['key'],
    ),
    password: _cleanOptionalField(decoded['password'] ?? decoded['pass']),
    localUrl: safeLocalUrl,
  );
}

QrServerCredentialsPayload _parseLoginQueryParams(Map<String, String> qp) {
  final rawUrl =
      qp['url'] ?? qp['server'] ?? qp['baseUrl'] ?? qp['base_url'] ?? qp['host'];
  final safeUrl = validateSafeHttpUrl(rawUrl);
  if (safeUrl == null) {
    throw const QrLoginParseException(
      'Login link is missing a valid http:// or https:// server URL.',
    );
  }

  final rawLocalUrl = qp['localUrl'] ?? qp['local_url'];
  String? safeLocalUrl;
  if (rawLocalUrl != null && rawLocalUrl.trim().isNotEmpty) {
    safeLocalUrl = validateSafeHttpUrl(rawLocalUrl);
    if (safeLocalUrl == null) {
      throw const QrLoginParseException(
        'Login link contains an invalid or unsafe localUrl.',
      );
    }
  }

  return QrServerCredentialsPayload(
    url: safeUrl,
    name: _cleanOptionalField(qp['name'] ?? qp['serverName']),
    username: _cleanOptionalField(qp['username'] ?? qp['user']),
    apiKey: _cleanOptionalField(
      qp['apiKey'] ?? qp['apikey'] ?? qp['api_key'] ?? qp['token'] ?? qp['key'],
    ),
    password: _cleanOptionalField(qp['password'] ?? qp['pass']),
    localUrl: safeLocalUrl,
  );
}

/// Non-throwing convenience wrapper around [parseQrLoginPayload].
QrLoginPayload? tryParseQrLoginPayload(String raw) {
  try {
    return parseQrLoginPayload(raw);
  } on QrLoginParseException {
    return null;
  }
}
