import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart' show Uint8List, compute, kIsWeb;
import 'package:http/http.dart' as http;

import '../../l10n/l10n.dart';
import '../logging/app_logger.dart';
import '../mix/mix_engine.dart';
import '../sessions/session_sse_client.dart';
import '../sessions/shared_session_models.dart';
import 'onzoku_models.dart';
import 'server_http_client.dart';
import 'subsonic_auth.dart';
import 'subsonic_models.dart';

export 'onzoku_models.dart';

Object? _decodeJsonPayloadBytes(Uint8List bytes) =>
    jsonDecode(utf8.decode(bytes));

class SubsonicException implements Exception {
  const SubsonicException({
    required this.code,
    required this.message,
    this.isNetworkError = false,
  });

  final int code;
  final String message;
  final bool isNetworkError;

  bool get isAuthError => code == 40 || code == 41 || code == 43 || code == 44;
  bool get isPermissionError => code == 50 || code == 60;

  @override
  String toString() =>
      isNetworkError ? message : 'Subsonic error $code: $message';
}

/// Typed OpenSubsonic HTTP client owned by Kikite.
class SubsonicClient {
  SubsonicClient(
    this.server, {
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
    this.preferFormPost = false,
    this.logger,
    this.onApiSuccess,
    String? localeCode,
    AppLocalizations? l10n,
  }) : _http = httpClient != null
           ? wrapInjectedHttpClient(httpClient, server)
           : createServerHttpClient(server),
       _ownsHttpClient = httpClient == null,
       _l10n = _resolveClientL10n(localeCode, l10n);

  final ServerConfig server;
  final http.Client _http;
  final bool _ownsHttpClient;
  final Duration timeout;
  final bool preferFormPost;
  final AppLogger? logger;
  final void Function()? onApiSuccess;
  final AppLocalizations _l10n;

  AppLocalizations get l10n => _l10n;

  static AppLocalizations _resolveClientL10n(
    String? localeCode, [
    AppLocalizations? l10n,
  ]) {
    if (l10n != null) return l10n;
    final locale = parseAppLocaleCode(localeCode) ?? const Locale('en');
    return lookupAppLocalizations(locale);
  }

  static const int _slowRequestThresholdMs = 1500;

  /// Closes the underlying HTTP client when owned by this [SubsonicClient].
  void close() {
    if (_ownsHttpClient) {
      _http.close();
    }
  }

  static Uri _parseBaseUri(String rawUrl, {AppLocalizations? l10n}) {
    final resolvedL10n = l10n ?? _resolveClientL10n(null);
    final base = normalizeServerUrl(rawUrl);
    if (base.isEmpty) {
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrServerUrlEmpty,
        isNetworkError: true,
      );
    }
    final uri = Uri.tryParse(base);
    if (uri == null || uri.host.isEmpty) {
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrInvalidServerUrl(rawUrl),
        isNetworkError: true,
      );
    }
    return uri;
  }

  static Future<http.Response> _readStreamedResponse(
    http.StreamedResponse streamed,
    Duration timeout,
  ) {
    final builder = BytesBuilder(copy: false);
    final completer = Completer<http.Response>();
    late final StreamSubscription<List<int>> sub;
    final timer = Timer(timeout, () {
      if (completer.isCompleted) return;
      unawaited(sub.cancel());
      completer.completeError(
        TimeoutException('Response stream timed out', timeout),
      );
    });
    sub = streamed.stream.listen(
      builder.add,
      onError: (Object error, StackTrace stackTrace) {
        timer.cancel();
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
      onDone: () {
        timer.cancel();
        if (!completer.isCompleted) {
          completer.complete(
            http.Response.bytes(
              builder.takeBytes(),
              streamed.statusCode,
              request: streamed.request,
              headers: streamed.headers,
              isRedirect: streamed.isRedirect,
              persistentConnection: streamed.persistentConnection,
              reasonPhrase: streamed.reasonPhrase,
            ),
          );
        }
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  bool get _useBearerApiKeyAuth =>
      server.authMode == AuthMode.apiKey && server.credential.trim().isNotEmpty;

  Map<String, String> _restAuthHeaders([Map<String, String>? extra]) {
    if (!_useBearerApiKeyAuth) {
      return extra ?? const {};
    }
    return <String, String>{
      'Authorization': 'Bearer ${server.credential.trim()}',
      ...?extra,
    };
  }

  Map<String, String> _restAuthParams({Map<String, String> extra = const {}}) {
    final params = buildAuthParams(server, extra: extra);
    if (_useBearerApiKeyAuth) {
      params.remove('apiKey');
    }
    return params;
  }

  Future<Map<String, dynamic>> call(
    String endpoint, {
    Map<String, String> params = const {},
    Map<String, List<String>> multiParams = const {},
    bool logApiErrors = true,
  }) async {
    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    final cleanEndpoint = endpoint.endsWith('.view')
        ? endpoint
        : '$endpoint.view';
    final rawName = cleanEndpoint.substring(0, cleanEndpoint.length - 5);
    final authParams = _restAuthParams(extra: params);
    final authHeaders = _restAuthHeaders();

    final usePost = preferFormPost &&
        server.supportsExtension('formPost') &&
        rawName != 'ping' &&
        rawName != 'getOpenSubsonicExtensions';
    if (usePost) {
      final postUri = baseUri.replace(path: '${baseUri.path}/rest/$cleanEndpoint');
      final formBody = _encodeQuery(authParams, multiParams);
      final env = await _performPost(
        _http,
        postUri,
        formBody,
        timeout,
        headers: authHeaders.isEmpty ? null : authHeaders,
        logger: logger,
        logApiErrors: logApiErrors,
        l10n: _l10n,
      );
      if (rawName != 'scrobble') {
        onApiSuccess?.call();
      }
      return env;
    }

    final uri = multiParams.isEmpty
        ? baseUri.replace(
            path: '${baseUri.path}/rest/$cleanEndpoint',
            queryParameters: authParams,
          )
        : baseUri.replace(
            path: '${baseUri.path}/rest/$cleanEndpoint',
            query: _encodeQuery(authParams, multiParams),
          );

    final env = await _performGet(
      _http,
      uri,
      timeout,
      headers: authHeaders.isEmpty ? null : authHeaders,
      logger: logger,
      logApiErrors: logApiErrors,
      l10n: _l10n,
    );
    if (rawName != 'scrobble') {
      onApiSuccess?.call();
    }
    return env;
  }

  /// Calls an unauthenticated public Subsonic/Onzoku endpoint (e.g. `getShare.view`).
  static Future<Map<String, dynamic>> callPublic(
    String baseUrl,
    String endpoint, {
    Map<String, String> params = const {},
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 30),
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final resolvedL10n = _resolveClientL10n(localeCode, l10n);
    final baseUri = _parseBaseUri(baseUrl, l10n: resolvedL10n);
    final cleanEndpoint = endpoint.endsWith('.view')
        ? endpoint
        : '$endpoint.view';
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/$cleanEndpoint',
      queryParameters: {
        ...params,
        'f': 'json',
      },
    );
    final ownedClient = httpClient == null;
    final client = httpClient ?? http.Client();
    try {
      return await _performGet(client, uri, timeout, l10n: resolvedL10n);
    } finally {
      if (ownedClient) client.close();
    }
  }

  /// Fetches a public share manifest via `/rest/getShare.view` and rewrites
  /// track `coverArt` IDs to unauthenticated `/rest/publicCover.view` URLs.
  static Future<ShareInfo> fetchPublicShare(
    String baseUrl,
    String shareId, {
    String? password,
    http.Client? httpClient,
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final resolvedL10n = _resolveClientL10n(localeCode, l10n);
    final env = await callPublic(
      baseUrl,
      'getShare',
      params: {
        'shareId': shareId,
        if (password != null && password.isNotEmpty) 'pass': password,
      },
      httpClient: httpClient,
      l10n: resolvedL10n,
    );
    final box = env['share'] as Map<String, dynamic>?;
    if (box == null) {
      throw SubsonicException(
        code: 70,
        message: resolvedL10n.coreCErrShareNotFound,
      );
    }
    final raw = ShareInfo.fromJson(box);
    final rewrittenEntries = [
      for (final track in raw.entries)
        track.copyWith(
          coverArt: track.coverArt.isEmpty
              ? ''
              : (buildPublicShareCoverUri(
                      baseUrl,
                      shareId,
                      track.coverArt,
                      password: password,
                    )?.toString() ??
                    track.coverArt),
        ),
    ];
    return ShareInfo(
      id: raw.id,
      url: raw.url,
      description: raw.description,
      username: raw.username,
      created: raw.created,
      expires: raw.expires,
      lastVisited: raw.lastVisited,
      hasPassword: raw.hasPassword,
      visitCount: raw.visitCount,
      entries: rewrittenEntries,
    );
  }

  /// Fetches structured lyrics for a track inside a public share (`/rest/shareLyrics.view`).
  static Future<List<StructuredLyrics>> fetchPublicShareLyrics(
    String baseUrl,
    String shareId,
    String trackId, {
    String? password,
    bool enhanced = true,
    http.Client? httpClient,
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final env = await callPublic(
      baseUrl,
      'shareLyrics',
      params: {
        'shareId': shareId,
        'id': trackId,
        if (password != null && password.isNotEmpty) 'pass': password,
        if (enhanced) 'enhanced': 'true',
      },
      httpClient: httpClient,
      localeCode: localeCode,
      l10n: l10n,
    );
    return _parseLyricsList(env);
  }

  /// Calls an unauthenticated Onzoku JSON endpoint (`/rest/<endpoint>`).
  static Future<Map<String, dynamic>> _callPublicOnzokuJson(
    String serverUrl,
    String method,
    String endpoint, {
    Map<String, String> params = const {},
    Object? jsonBody,
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 30),
    AppLocalizations? l10n,
  }) async {
    final resolvedL10n = l10n ?? _resolveClientL10n(null);
    final baseUri = _parseBaseUri(serverUrl, l10n: resolvedL10n);
    final cleanEndpoint = endpoint.startsWith('/')
        ? endpoint.substring(1)
        : endpoint;
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/$cleanEndpoint',
      queryParameters: {
        ...params,
        'f': 'json',
      },
    );
    final ownedClient = httpClient == null;
    final client = httpClient ?? http.Client();
    http.Response resp;
    try {
      final upper = method.toUpperCase();
      if (upper == 'POST') {
        resp = await client
            .post(
              uri,
              headers: jsonBody != null
                  ? const {'Content-Type': 'application/json; charset=utf-8'}
                  : null,
              body: jsonBody != null ? jsonEncode(jsonBody) : null,
            )
            .timeout(timeout);
      } else {
        resp = await client.get(uri).timeout(timeout);
      }
    } on TimeoutException {
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrRequestTimedOut,
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrServerUnreachable(e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    } finally {
      if (ownedClient) client.close();
    }

    Map<String, dynamic> decoded = const {};
    if (resp.bodyBytes.isNotEmpty) {
      try {
        final rawText = utf8.decode(resp.bodyBytes).trim();
        if (rawText.isNotEmpty) {
          final parsed = jsonDecode(rawText);
          if (parsed is Map<String, dynamic>) {
            decoded = parsed;
          }
        }
      } on FormatException catch (e) {
        if (resp.statusCode >= 400) {
          throw SubsonicException(
            code: resp.statusCode,
            message: resolvedL10n.coreCErrHttpFromServer(resp.statusCode),
            isNetworkError: resp.statusCode >= 500,
          );
        }
        throw SubsonicException(
          code: 0,
          message: resolvedL10n.coreCErrInvalidServerResponse(e.message),
        );
      }
    }

    final envelope = decoded['subsonic-response'];
    if (envelope is Map<String, dynamic>) {
      if (envelope['status'] != 'ok') {
        final errObj = envelope['error'] as Map<String, dynamic>?;
        final code = (errObj?['code'] as num?)?.toInt() ?? resp.statusCode;
        final msg =
            errObj?['message']?.toString() ??
            resolvedL10n.coreCErrUnknownOpenSubsonic;
        throw SubsonicException(code: code, message: msg);
      }
      return envelope;
    }

    if (resp.statusCode >= 400 ||
        decoded['ok'] == false ||
        decoded['status'] == 'failed') {
      final errMsg =
          decoded['error']?.toString() ??
          decoded['message']?.toString() ??
          resolvedL10n.coreCErrHttpFromServer(resp.statusCode);
      throw SubsonicException(
        code: resp.statusCode,
        message: errMsg,
        isNetworkError: resp.statusCode >= 500,
      );
    }

    return decoded;
  }

  /// Fetches metadata for a one-time invite or password-reset link
  /// (`GET /rest/onzoku/invite/info?token=...`).
  static Future<OnzokuInviteInfo> fetchOnzokuInviteInfo(
    String serverUrl,
    String token, {
    http.Client? httpClient,
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final data = await _callPublicOnzokuJson(
      serverUrl,
      'GET',
      'onzoku/invite/info',
      params: {'token': token.trim()},
      httpClient: httpClient,
      l10n: _resolveClientL10n(localeCode, l10n),
    );
    return OnzokuInviteInfo.fromJson(data);
  }

  /// Redeems a one-time invite or password-reset token
  /// (`POST /rest/onzoku/invite/accept`).
  static Future<OnzokuAccountInfo> acceptOnzokuInvite(
    String serverUrl, {
    required String token,
    required String password,
    String? newUsername,
    String? email,
    http.Client? httpClient,
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final trimmedUsername = newUsername?.trim();
    final body = <String, dynamic>{
      'token': token.trim(),
      'password': password,
      if (trimmedUsername != null && trimmedUsername.isNotEmpty)
        'newUsername': trimmedUsername,
      if (email != null) 'email': email.trim(),
    };
    final data = await _callPublicOnzokuJson(
      serverUrl,
      'POST',
      'onzoku/invite/accept',
      jsonBody: body,
      httpClient: httpClient,
      l10n: _resolveClientL10n(localeCode, l10n),
    );
    return OnzokuAccountInfo.fromJson(data);
  }

  /// Starts an unauthenticated TV / device pairing session
  /// (`POST /rest/onzoku/devicePair/start`).
  static Future<DevicePairStartResponse> startDevicePair(
    String baseUrl, {
    String deviceName = 'Kikite TV',
    http.Client? httpClient,
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final trimmedName = deviceName.trim();
    final data = await _callPublicOnzokuJson(
      baseUrl,
      'POST',
      'onzoku/devicePair/start',
      jsonBody: <String, dynamic>{
        'deviceName': trimmedName.isEmpty ? 'Kikite TV' : trimmedName,
      },
      httpClient: httpClient,
      l10n: _resolveClientL10n(localeCode, l10n),
    );
    return DevicePairStartResponse.fromJson(data);
  }

  /// Polls the status of a pending TV / device pairing session
  /// (`GET /rest/onzoku/devicePair/poll`).
  static Future<DevicePairPollResponse> pollDevicePair(
    String baseUrl,
    String pollToken, {
    http.Client? httpClient,
    String? localeCode,
    AppLocalizations? l10n,
  }) async {
    final data = await _callPublicOnzokuJson(
      baseUrl,
      'GET',
      'onzoku/devicePair/poll',
      params: {'pollToken': pollToken.trim()},
      httpClient: httpClient,
      l10n: _resolveClientL10n(localeCode, l10n),
    );
    return DevicePairPollResponse.fromJson(data);
  }

  static List<StructuredLyrics> _parseLyricsList(Map<String, dynamic> env) {
    final listBox = env['lyricsList'] as Map<String, dynamic>? ?? const {};
    final list = listBox['structuredLyrics'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(StructuredLyrics.fromJson)
        .toList();
  }

  static Future<Map<String, dynamic>> _performGet(
    http.Client client,
    Uri uri,
    Duration timeout, {
    Map<String, String>? headers,
    AppLogger? logger,
    bool logApiErrors = true,
    AppLocalizations? l10n,
  }) => _sendRequest(
    () => client.get(uri, headers: headers).timeout(timeout),
    uri: uri,
    method: 'GET',
    logger: logger,
    logApiErrors: logApiErrors,
    l10n: l10n,
  );

  static Future<Map<String, dynamic>> _performPost(
    http.Client client,
    Uri uri,
    String formBody,
    Duration timeout, {
    Map<String, String>? headers,
    AppLogger? logger,
    bool logApiErrors = true,
    AppLocalizations? l10n,
  }) => _sendRequest(
    () => client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            ...?headers,
          },
          body: formBody,
        )
        .timeout(timeout),
    uri: uri,
    method: 'POST',
    logger: logger,
    logApiErrors: logApiErrors,
    l10n: l10n,
  );

  static Future<Map<String, dynamic>> _sendRequest(
    Future<http.Response> Function() send, {
    required Uri uri,
    required String method,
    AppLogger? logger,
    bool logApiErrors = true,
    AppLocalizations? l10n,
  }) async {
    final resolvedL10n = l10n ?? _resolveClientL10n(null);
    final sw = Stopwatch()..start();
    http.Response resp;
    try {
      resp = await send();
    } on TimeoutException {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} timed out after ${sw.elapsedMilliseconds}ms',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrRequestTimedOutAfter30s,
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} network error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrServerUnreachable(e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} TLS error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} client error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    }
    sw.stop();
    final elapsedMs = sw.elapsedMilliseconds;
    if (elapsedMs > _slowRequestThresholdMs) {
      logger?.warn(
        '[api] Slow $method ${AppLogger.redactUri(uri)} (${elapsedMs}ms, HTTP ${resp.statusCode})',
      );
    }

    if (resp.statusCode >= 500) {
      logger?.error(
        '[api] $method ${AppLogger.redactUri(uri)} failed: HTTP ${resp.statusCode}',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrHttpFromServer(resp.statusCode),
        isNetworkError: true,
      );
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      logger?.error(
        '[api] Auth failure HTTP ${resp.statusCode} on $method ${AppLogger.redactUri(uri)}',
      );
      throw SubsonicException(
        code: resp.statusCode == 401 ? 40 : 50,
        message: resolvedL10n.coreCErrHttpAuthFailed(resp.statusCode),
      );
    }

    Map<String, dynamic> decoded;
    try {
      final Object? body = (!kIsWeb && resp.bodyBytes.length > 64 * 1024)
          ? await compute(_decodeJsonPayloadBytes, resp.bodyBytes)
          : jsonDecode(utf8.decode(resp.bodyBytes));
      if (body is! Map<String, dynamic>) {
        throw const FormatException('Root JSON is not an object');
      }
      decoded = body;
    } on FormatException catch (e) {
      logger?.error(
        '[api] Invalid JSON from $method ${AppLogger.redactUri(uri)} (HTTP ${resp.statusCode}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrInvalidServerResponse(e.message),
      );
    }

    final envelope = decoded['subsonic-response'];
    if (envelope is! Map<String, dynamic>) {
      logger?.error(
        '[api] Missing subsonic-response envelope from $method ${AppLogger.redactUri(uri)}',
      );
      throw SubsonicException(
        code: 0,
        message: resolvedL10n.coreCErrMissingSubsonicEnvelope,
      );
    }
    if (envelope['status'] != 'ok') {
      final errObj = envelope['error'] as Map<String, dynamic>?;
      final code = (errObj?['code'] as num?)?.toInt() ?? 0;
      final msg =
          errObj?['message']?.toString() ??
          resolvedL10n.coreCErrUnknownOpenSubsonic;
      final err = SubsonicException(code: code, message: msg);
      if (logApiErrors) {
        if (err.isAuthError || err.isPermissionError) {
          logger?.error(
            '[api] Auth/permission error ($code) on $method ${AppLogger.redactUri(uri)}: $msg',
          );
        } else {
          logger?.warn(
            '[api] API error ($code) on $method ${AppLogger.redactUri(uri)}: $msg',
          );
        }
      }
      throw err;
    }
    return envelope;
  }

  Future<ServerProbeResult> probeServer() async {
    final pingEnv = await call('ping');
    final serverType = pingEnv['type']?.toString() ?? '';
    final serverVersion = pingEnv['serverVersion']?.toString() ?? '';
    final openSubsonic = pingEnv['openSubsonic'] == true;

    final extensions = <OpenSubsonicExtension>[];
    var extensionsProbed = false;
    try {
      final extEnv = await call('getOpenSubsonicExtensions');
      final rawList = extEnv['openSubsonicExtensions'] as List<dynamic>? ?? const [];
      for (final item in rawList) {
        if (item is Map<String, dynamic>) {
          extensions.add(OpenSubsonicExtension.fromJson(item));
        }
      }
      extensionsProbed = true;
    } on SubsonicException catch (e) {
      if (e.isNetworkError) rethrow;
      // Extensions endpoint is optional on classic Subsonic servers.
    }

    var username = server.username;
    var isAdmin = false;
    if (server.authMode == AuthMode.apiKey) {
      try {
        final ti = await call('tokenInfo');
        final info = ti['tokenInfo'] as Map<String, dynamic>?;
        if (info != null && info['username'] != null) {
          username = info['username'].toString();
        }
      } on SubsonicException catch (e) {
        if (e.isNetworkError) rethrow;
        // Fallback cleanly when tokenInfo is unsupported.
      }
    }
    if (username.isNotEmpty) {
      try {
        final ue = await call('getUser', params: {'username': username});
        final userObj = ue['user'] as Map<String, dynamic>?;
        isAdmin = userObj?['adminRole'] == true;
      } on SubsonicException catch (e) {
        if (e.isNetworkError) rethrow;
        // Non-admin accounts cannot query getUser.
      }
    }

    return ServerProbeResult(
      serverType: serverType,
      serverVersion: serverVersion,
      openSubsonic: openSubsonic,
      extensions: extensions,
      isAdmin: isAdmin,
      resolvedUsername: username,
      extensionsProbed: extensionsProbed,
    );
  }

  Future<bool> ping() async {
    await call('ping');
    return true;
  }

  Future<List<Album>> getAlbumList2({
    required String type,
    int size = 20,
    int offset = 0,
    int? fromYear,
    int? toYear,
    String? genre,
    String? musicFolderId,
  }) async {
    final p = <String, String>{
      'type': type,
      'size': size.toString(),
      'offset': offset.toString(),
    };
    if (fromYear != null) p['fromYear'] = fromYear.toString();
    if (toYear != null) p['toYear'] = toYear.toString();
    if (genre != null && genre.isNotEmpty) p['genre'] = genre;
    if (musicFolderId != null && musicFolderId.isNotEmpty) {
      p['musicFolderId'] = musicFolderId;
    }
    final env = await call('getAlbumList2', params: p);
    final box = env['albumList2'] as Map<String, dynamic>? ?? const {};
    final list = box['album'] as List<dynamic>? ?? const [];
    return list.whereType<Map<String, dynamic>>().map(Album.fromJson).toList();
  }

  Future<Album> getAlbum(String id) async {
    final env = await call('getAlbum', params: {'id': id});
    final obj = env['album'] as Map<String, dynamic>?;
    if (obj == null) {
      throw SubsonicException(code: 70, message: _l10n.coreCErrAlbumNotFound);
    }
    return Album.fromJson(obj);
  }

  Future<AlbumInfo> getAlbumInfo2(String id) async {
    final env = await call('getAlbumInfo2', params: {'id': id});
    final obj = env['albumInfo'] as Map<String, dynamic>? ?? const {};
    return AlbumInfo.fromJson(obj);
  }

  Future<List<Artist>> getArtists({String? musicFolderId}) async {
    final env = await call(
      'getArtists',
      params: {
        if (musicFolderId != null && musicFolderId.isNotEmpty)
          'musicFolderId': musicFolderId,
      },
    );
    final artistsBox = env['artists'] as Map<String, dynamic>? ?? const {};
    final indexes = artistsBox['index'] as List<dynamic>? ?? const [];
    final out = <Artist>[];
    for (final bucket in indexes) {
      if (bucket is Map<String, dynamic>) {
        final list = bucket['artist'] as List<dynamic>? ?? const [];
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            out.add(Artist.fromJson(item));
          }
        }
      }
    }
    return out;
  }

  Future<Artist> getArtist(String id) async {
    final env = await call('getArtist', params: {'id': id});
    final obj = env['artist'] as Map<String, dynamic>?;
    if (obj == null) {
      throw SubsonicException(code: 70, message: _l10n.coreCErrArtistNotFound);
    }
    return Artist.fromJson(obj);
  }

  Future<ArtistInfo> getArtistInfo2(String id) async {
    final env = await call('getArtistInfo2', params: {'id': id});
    final obj = env['artistInfo2'] as Map<String, dynamic>? ?? const {};
    return ArtistInfo.fromJson(obj);
  }

  Future<List<Track>> getTopSongs(String artistName, {int count = 10}) async {
    final env = await call(
      'getTopSongs',
      params: {'artist': artistName, 'count': count.toString()},
    );
    final box = env['topSongs'] as Map<String, dynamic>? ?? const {};
    final list = box['song'] as List<dynamic>? ?? const [];
    return list.whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
  }

  Future<List<Playlist>> getPlaylists() async {
    final env = await call('getPlaylists');
    final box = env['playlists'] as Map<String, dynamic>? ?? const {};
    final list = box['playlist'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(Playlist.fromJson)
        .toList();
  }

  Future<Playlist> getPlaylist(String id) async {
    final env = await call('getPlaylist', params: {'id': id});
    final obj = env['playlist'] as Map<String, dynamic>?;
    if (obj == null) {
      throw SubsonicException(
        code: 70,
        message: _l10n.coreCErrPlaylistNotFound,
      );
    }
    return Playlist.fromJson(obj);
  }

  /// Creates a playlist on the server populated with [songIds] (`createPlaylist`).
  Future<Playlist?> createPlaylist({
    required String name,
    List<String> songIds = const [],
  }) async {
    final env = await call(
      'createPlaylist',
      params: {'name': name.trim()},
      multiParams: songIds.isEmpty ? const {} : {'songId': songIds},
    );
    final obj = env['playlist'] as Map<String, dynamic>?;
    return obj == null ? null : Playlist.fromJson(obj);
  }

  /// Updates playlist metadata, tracks, or collaborator access (`updatePlaylist`).
  Future<void> updatePlaylist({
    required String playlistId,
    String? name,
    String? comment,
    bool? isPublic,
    List<String> songIdsToAdd = const [],
    List<int> songIndexesToRemove = const [],
    List<String> allowedUsersToAdd = const [],
    List<String> allowedUsersToRemove = const [],
    String? role,
  }) async {
    final trimmedRole = role?.trim();
    await call(
      'updatePlaylist',
      params: {
        'playlistId': playlistId,
        if (name != null) 'name': name.trim(),
        if (comment != null) 'comment': comment.trim(),
        if (isPublic != null) 'public': isPublic ? 'true' : 'false',
        if (trimmedRole != null && trimmedRole.isNotEmpty) 'role': trimmedRole,
      },
      multiParams: {
        if (songIdsToAdd.isNotEmpty) 'songIdToAdd': songIdsToAdd,
        if (songIndexesToRemove.isNotEmpty)
          'songIndexToRemove': [for (final i in songIndexesToRemove) '$i'],
        if (allowedUsersToAdd.isNotEmpty) 'allowedUserToAdd': allowedUsersToAdd,
        if (allowedUsersToRemove.isNotEmpty)
          'allowedUserToRemove': allowedUsersToRemove,
      },
    );
  }

  /// Fetches collaborator access details (usernames and `'viewer'`/`'editor'`
  /// roles) for [playlistId] (`GET /rest/onzokuPlaylistAccess`).
  Future<PlaylistAccessInfo> getPlaylistAccess(String playlistId) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzokuPlaylistAccess',
      params: {'playlistId': playlistId.trim()},
    );
    return PlaylistAccessInfo.fromJson(data);
  }

  /// Updates per-user shared access and collaborator roles (`'viewer'` /
  /// `'editor'`) for [playlistId] (`POST /rest/onzokuPlaylistAccess`).
  Future<PlaylistAccessInfo> updatePlaylistAccess({
    required String playlistId,
    List<String>? allowedUsersToAdd,
    List<String>? allowedUsersToRemove,
    List<String>? allowedUsers,
    String? role,
    List<PlaylistCollaborator>? collaborators,
  }) async {
    final trimmedRole = role?.trim();
    final body = <String, dynamic>{
      'playlistId': playlistId.trim(),
      if (trimmedRole != null && trimmedRole.isNotEmpty) 'role': trimmedRole,
      if (allowedUsersToAdd != null && allowedUsersToAdd.isNotEmpty)
        'allowedUserToAdd': allowedUsersToAdd,
      if (allowedUsersToRemove != null && allowedUsersToRemove.isNotEmpty)
        'allowedUserToRemove': allowedUsersToRemove,
      'allowedUsers': ?allowedUsers,
      if (collaborators != null)
        'collaborators': [
          for (final c in collaborators) c.toJson(),
        ],
    };
    final data = await _callOnzokuJson(
      'POST',
      'onzokuPlaylistAccess',
      jsonBody: body,
    );
    return PlaylistAccessInfo.fromJson(data);
  }

  /// Applies atomic ID-based mutations to [playlistId] with optional optimistic
  /// concurrency checking (`POST /rest/onzoku/playlists/patch`).
  ///
  /// Returns a [PlaylistPatchResult] with [PlaylistPatchResult.isConflict] set
  /// to `true` (along with [PlaylistPatchResult.currentRevision] and
  /// [PlaylistPatchResult.currentTrackIds]) on HTTP `409 Conflict`.
  Future<PlaylistPatchResult> patchPlaylist({
    required String playlistId,
    String? expectedRevision,
    required List<Map<String, dynamic>> ops,
  }) async {
    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/onzoku/playlists/patch',
      queryParameters: _restAuthParams(),
    );
    final trimmedRev = expectedRevision?.trim();
    final body = <String, dynamic>{
      'playlistId': playlistId.trim(),
      if (trimmedRev != null && trimmedRev.isNotEmpty)
        'expectedRevision': trimmedRev,
      'ops': ops,
    };
    final headers = _restAuthHeaders(
      const {'Content-Type': 'application/json; charset=utf-8'},
    );

    final sw = Stopwatch()..start();
    http.Response resp;
    try {
      resp = await _http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
    } on TimeoutException {
      sw.stop();
      logger?.warn(
        '[api] POST ${AppLogger.redactUri(uri)} timed out after ${sw.elapsedMilliseconds}ms',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrRequestTimedOut,
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] POST ${AppLogger.redactUri(uri)} network error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrServerUnreachable(e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] POST ${AppLogger.redactUri(uri)} TLS error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] POST ${AppLogger.redactUri(uri)} client error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    }
    sw.stop();

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw SubsonicException(
        code: resp.statusCode == 401 ? 40 : 50,
        message: _l10n.coreCErrHttpAuthFailed(resp.statusCode),
      );
    }

    Map<String, dynamic> decoded = const {};
    if (resp.bodyBytes.isNotEmpty) {
      try {
        final rawText = utf8.decode(resp.bodyBytes).trim();
        if (rawText.isNotEmpty) {
          final parsed = jsonDecode(rawText);
          if (parsed is Map<String, dynamic>) {
            decoded = parsed;
          }
        }
      } on FormatException catch (e) {
        if (resp.statusCode >= 400) {
          throw SubsonicException(
            code: resp.statusCode,
            message: _l10n.coreCErrHttpFromServer(resp.statusCode),
            isNetworkError: resp.statusCode >= 500,
          );
        }
        throw SubsonicException(
          code: 0,
          message: _l10n.coreCErrInvalidServerResponse(e.message),
        );
      }
    }

    if (resp.statusCode == 409) {
      final currentRev = decoded['currentRevision']?.toString() ?? '';
      final currentIds =
          (decoded['currentTrackIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(growable: false);
      return PlaylistPatchResult(
        isConflict: true,
        revision: currentRev,
        trackCount: currentIds.length,
        trackIds: currentIds,
        currentRevision: currentRev,
        currentTrackIds: currentIds,
      );
    }

    if (resp.statusCode >= 400 || decoded['ok'] == false) {
      final errMsg =
          decoded['error']?.toString() ??
          decoded['message']?.toString() ??
          _l10n.coreCErrHttpFromServer(resp.statusCode);
      throw SubsonicException(
        code: resp.statusCode,
        message: errMsg,
        isNetworkError: resp.statusCode >= 500,
      );
    }

    onApiSuccess?.call();
    final rev = decoded['revision']?.toString() ?? '';
    final ids = (decoded['trackIds'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);
    final rawCount = decoded['trackCount'];
    final count = rawCount is num ? rawCount.toInt() : ids.length;
    return PlaylistPatchResult(
      isConflict: false,
      revision: rev,
      trackCount: count,
      trackIds: ids,
      currentRevision: rev,
      currentTrackIds: ids,
    );
  }

  /// Deletes a playlist on the server (`deletePlaylist`).
  Future<void> deletePlaylist(String id) async {
    await call('deletePlaylist', params: {'id': id});
  }

  Future<SearchResult> getStarred2() async {
    final env = await call('getStarred2');
    final box = env['starred2'] as Map<String, dynamic>? ?? const {};
    return SearchResult.fromJson(box);
  }

  /// Stars a track, album, or artist (`star`).
  Future<void> star({String? id, String? albumId, String? artistId}) async {
    await call(
      'star',
      params: {
        if (id != null && id.isNotEmpty) 'id': id,
        if (albumId != null && albumId.isNotEmpty) 'albumId': albumId,
        if (artistId != null && artistId.isNotEmpty) 'artistId': artistId,
      },
    );
  }

  /// Removes a star from a track, album, or artist (`unstar`).
  Future<void> unstar({String? id, String? albumId, String? artistId}) async {
    await call(
      'unstar',
      params: {
        if (id != null && id.isNotEmpty) 'id': id,
        if (albumId != null && albumId.isNotEmpty) 'albumId': albumId,
        if (artistId != null && artistId.isNotEmpty) 'artistId': artistId,
      },
    );
  }

  /// Sets the user rating (0..5, where 0 removes the rating) for a track, album, or artist (`setRating`).
  Future<void> setRating(String id, int rating) async {
    final clamped = rating.clamp(0, 5);
    await call(
      'setRating',
      params: {
        'id': id,
        'rating': clamped.toString(),
      },
    );
  }

  /// Fetches recent scrobbles (`getScrobbles.view`).
  Future<List<ScrobbleEntry>> getScrobbles({
    int? count,
    int? offset,
    DateTime? from,
    DateTime? to,
    String? id,
  }) async {
    final params = <String, String>{};
    if (count != null && count > 0) params['limit'] = count.toString();
    if (offset != null && offset > 0) params['offset'] = offset.toString();
    if (from != null) params['from'] = from.toUtc().toIso8601String();
    if (to != null) params['to'] = to.toUtc().toIso8601String();
    if (id != null && id.isNotEmpty) params['id'] = id;
    final env = await call('getScrobbles', params: params);
    final box = env['scrobbles'] as Map<String, dynamic>? ?? const {};
    final raw = box['scrobble'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ScrobbleEntry.fromJson)
        .toList(growable: false);
  }

  /// Fetches currently playing entries across the server (`getNowPlaying.view`).
  Future<List<NowPlayingEntry>> getNowPlaying() async {
    final env = await call('getNowPlaying');
    final box = env['nowPlaying'] as Map<String, dynamic>? ?? const {};
    final raw = box['entry'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(NowPlayingEntry.fromJson)
        .toList(growable: false);
  }

  /// Lists all bookmarks for the current user (`getBookmarks.view`).
  Future<List<Bookmark>> getBookmarks() async {
    final env = await call('getBookmarks');
    final box = env['bookmarks'] as Map<String, dynamic>? ?? const {};
    final raw = box['bookmark'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(Bookmark.fromJson)
        .toList(growable: false);
  }

  /// Creates or updates a bookmark at [positionMs] for track [id] (`createBookmark.view`).
  Future<void> createBookmark(
    String id,
    int positionMs, {
    String? comment,
  }) async {
    await call(
      'createBookmark',
      params: {
        'id': id,
        'position': (positionMs < 0 ? 0 : positionMs).toString(),
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
    );
  }

  /// Deletes the bookmark for track [id] (`deleteBookmark.view`).
  Future<void> deleteBookmark(String id) async {
    await call('deleteBookmark', params: {'id': id});
  }

  /// Lists all internet radio stations (`getInternetRadioStations.view`).
  Future<List<InternetRadioStation>> getInternetRadioStations() async {
    final env = await call('getInternetRadioStations');
    final box =
        env['internetRadioStations'] as Map<String, dynamic>? ?? const {};
    final raw = box['internetRadioStation'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(InternetRadioStation.fromJson)
        .toList(growable: false);
  }

  /// Creates an internet radio station (`createInternetRadioStation.view`).
  Future<void> createInternetRadioStation({
    required String streamUrl,
    required String name,
    String? homepageUrl,
  }) async {
    await call(
      'createInternetRadioStation',
      params: {
        'streamUrl': streamUrl.trim(),
        'name': name.trim(),
        if (homepageUrl != null && homepageUrl.trim().isNotEmpty)
          'homepageUrl': homepageUrl.trim(),
      },
    );
  }

  /// Updates an existing internet radio station (`updateInternetRadioStation.view`).
  Future<void> updateInternetRadioStation({
    required String id,
    required String streamUrl,
    required String name,
    String? homepageUrl,
  }) async {
    await call(
      'updateInternetRadioStation',
      params: {
        'id': id,
        'streamUrl': streamUrl.trim(),
        'name': name.trim(),
        if (homepageUrl != null) 'homepageUrl': homepageUrl.trim(),
      },
    );
  }

  /// Deletes an internet radio station (`deleteInternetRadioStation.view`).
  Future<void> deleteInternetRadioStation(String id) async {
    await call('deleteInternetRadioStation', params: {'id': id});
  }

  /// Lists podcast channels (optionally with episodes or filtered by [id]) (`getPodcasts.view`).
  Future<List<PodcastChannel>> getPodcasts({
    bool includeEpisodes = true,
    String? id,
  }) async {
    final env = await call(
      'getPodcasts',
      params: {
        'includeEpisodes': includeEpisodes ? 'true' : 'false',
        if (id != null && id.isNotEmpty) 'id': id,
      },
    );
    final box = env['podcasts'] as Map<String, dynamic>? ?? const {};
    final raw = box['channel'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PodcastChannel.fromJson)
        .toList(growable: false);
  }

  /// Fetches the newest podcast episodes (`getNewestPodcasts.view`).
  Future<List<PodcastEpisode>> getNewestPodcasts({int count = 20}) async {
    final env = await call(
      'getNewestPodcasts',
      params: {'count': count.toString()},
    );
    final box = env['newestPodcasts'] as Map<String, dynamic>? ?? const {};
    final raw = box['episode'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PodcastEpisode.fromJson)
        .toList(growable: false);
  }

  /// Triggers a server-side refresh of all podcast channels (`refreshPodcasts.view`).
  Future<void> refreshPodcasts() async {
    await call('refreshPodcasts');
  }

  /// Subscribes to a new podcast RSS feed [url] (`createPodcastChannel.view`).
  Future<void> createPodcastChannel(String url) async {
    await call('createPodcastChannel', params: {'url': url.trim()});
  }

  /// Deletes a podcast channel and its episodes (`deletePodcastChannel.view`).
  Future<void> deletePodcastChannel(String id) async {
    await call('deletePodcastChannel', params: {'id': id});
  }

  /// Requests the server to download podcast episode [id] (`downloadPodcastEpisode.view`).
  Future<void> downloadPodcastEpisode(String id) async {
    await call('downloadPodcastEpisode', params: {'id': id});
  }

  /// Deletes a downloaded podcast episode (`deletePodcastEpisode.view`).
  Future<void> deletePodcastEpisode(String id) async {
    await call('deletePodcastEpisode', params: {'id': id});
  }

  Future<SearchResult> search3(
    String query, {
    int artistCount = 20,
    int albumCount = 20,
    int songCount = 30,
    String? musicFolderId,
  }) async {
    final env = await call(
      'search3',
      params: {
        'query': query,
        'artistCount': artistCount.toString(),
        'albumCount': albumCount.toString(),
        'songCount': songCount.toString(),
        if (musicFolderId != null && musicFolderId.isNotEmpty)
          'musicFolderId': musicFolderId,
      },
    );
    final box = env['searchResult3'] as Map<String, dynamic>? ?? const {};
    return SearchResult.fromJson(box);
  }

  /// Paginated `search3` wrapper supporting artist/album/song offsets.
  Future<SearchResult> search3Paged(
    String query, {
    int artistCount = 20,
    int artistOffset = 0,
    int albumCount = 20,
    int albumOffset = 0,
    int songCount = 30,
    int songOffset = 0,
    String? musicFolderId,
  }) async {
    if (artistOffset == 0 && albumOffset == 0 && songOffset == 0) {
      return search3(
        query,
        artistCount: artistCount,
        albumCount: albumCount,
        songCount: songCount,
        musicFolderId: musicFolderId,
      );
    }
    final env = await call(
      'search3',
      params: {
        'query': query,
        'artistCount': artistCount.toString(),
        'artistOffset': artistOffset.toString(),
        'albumCount': albumCount.toString(),
        'albumOffset': albumOffset.toString(),
        'songCount': songCount.toString(),
        'songOffset': songOffset.toString(),
        if (musicFolderId != null && musicFolderId.isNotEmpty)
          'musicFolderId': musicFolderId,
      },
    );
    final box = env['searchResult3'] as Map<String, dynamic>? ?? const {};
    return SearchResult.fromJson(box);
  }

  /// Lists all genres with track and album counts (`getGenres`).
  Future<List<SubsonicGenre>> getGenres() async {
    final env = await call('getGenres');
    final box = env['genres'] as Map<String, dynamic>? ?? const {};
    final raw = box['genre'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(SubsonicGenre.fromJson)
        .where((g) => g.value.trim().isNotEmpty)
        .toList(growable: false);
  }

  /// Lists top-level folder entries via `getIndexes`, optionally scoped to [musicFolderId].
  Future<MusicDirectory> getIndexes({String? musicFolderId}) async {
    final env = await call(
      'getIndexes',
      params: {
        if (musicFolderId != null && musicFolderId.isNotEmpty)
          'musicFolderId': musicFolderId,
      },
    );
    final box = env['indexes'] as Map<String, dynamic>? ?? const {};
    final folders = <MusicDirectoryFolder>[];
    final rawIndices = box['index'] as List<dynamic>? ?? const [];
    for (final idx in rawIndices) {
      if (idx is! Map<String, dynamic>) continue;
      final rawArtists = idx['artist'] as List<dynamic>? ?? const [];
      for (final item in rawArtists) {
        if (item is! Map<String, dynamic>) continue;
        folders.add(
          MusicDirectoryFolder(
            id: item['id']?.toString() ?? '',
            title: item['name']?.toString() ?? '',
            coverArt: item['coverArt']?.toString() ?? '',
          ),
        );
      }
    }
    final rawChildren = box['child'] as List<dynamic>? ?? const [];
    final tracks = rawChildren
        .whereType<Map<String, dynamic>>()
        .map(Track.fromJson)
        .toList(growable: false);
    return MusicDirectory(
      id: musicFolderId ?? '',
      folders: folders,
      tracks: tracks,
    );
  }

  /// Lists subfolders and tracks inside a music directory (`getMusicDirectory`).
  Future<MusicDirectory> getMusicDirectory(String id) async {
    final env = await call(
      'getMusicDirectory',
      params: {if (id.isNotEmpty) 'id': id},
    );
    final box = env['directory'] as Map<String, dynamic>? ?? const {};
    return MusicDirectory.fromJson(box);
  }

  Future<ScanStatus> getScanStatus() async {
    final env = await call('getScanStatus');
    final box = env['scanStatus'] as Map<String, dynamic>? ?? const {};
    return ScanStatus.fromJson(box);
  }

  /// Sends a play-now (`submission: false`) or completed (`submission: true`) scrobble event for [id].
  Future<void> scrobble({
    required String id,
    bool submission = true,
    int? timeMs,
  }) async {
    final params = <String, String>{
      'id': id,
      'submission': submission ? 'true' : 'false',
    };
    if (timeMs != null && timeMs > 0) {
      params['time'] = timeMs.toString();
    }
    await call('scrobble', params: params);
  }

  /// Fetches structured lyrics (OpenSubsonic `getLyricsBySongId`).
  Future<List<StructuredLyrics>> getLyricsBySongId(
    String id, {
    bool enhanced = true,
  }) async {
    final env = await call(
      'getLyricsBySongId',
      params: {
        'id': id,
        if (enhanced) 'enhanced': 'true',
      },
    );
    return _parseLyricsList(env);
  }

  /// Legacy Subsonic `getLyrics` by artist & song title.
  Future<List<StructuredLyrics>> getLyrics({
    required String artist,
    String title = '',
  }) async {
    if (artist.trim().isEmpty) return const [];
    final env = await call(
      'getLyrics',
      params: {
        'artist': artist,
        if (title.trim().isNotEmpty) 'title': title,
      },
    );
    final box = env['lyrics'] as Map<String, dynamic>?;
    final value = box?['value']?.toString() ?? '';
    if (value.trim().isEmpty) return const [];
    return [
      StructuredLyrics(
        displayArtist: box?['artist']?.toString() ?? artist,
        displayTitle: box?['title']?.toString() ?? title,
        synced: false,
        lines: [
          for (final raw in value.split('\n'))
            LyricLine(value: raw.replaceAll('\r', '')),
        ],
      ),
    ];
  }

  /// Reports playback state via OpenSubsonic `reportPlayback` extension.
  Future<void> reportPlayback({
    required String mediaId,
    String mediaType = 'song',
    required String state,
    required int positionMs,
    double? playbackRate,
    bool ignoreScrobble = false,
  }) async {
    await call(
      'reportPlayback',
      params: {
        'mediaId': mediaId,
        'mediaType': mediaType,
        'state': state,
        'positionMs': (positionMs < 0 ? 0 : positionMs).toString(),
        if (playbackRate != null && playbackRate > 0)
          'playbackRate': playbackRate.toString(),
        if (ignoreScrobble) 'ignoreScrobble': 'true',
      },
    );
  }

  /// Loads the server-persisted play queue (`getPlayQueue`), or null if none.
  Future<ServerPlayQueue?> getPlayQueue() async {
    final env = await call('getPlayQueue');
    final box = env['playQueue'] as Map<String, dynamic>?;
    if (box == null || box.isEmpty) return null;
    final pq = ServerPlayQueue.fromJson(box);
    return pq.entries.isEmpty && pq.currentId.isEmpty ? null : pq;
  }

  /// Loads the index-based server play queue (`getPlayQueueByIndex`).
  Future<ServerPlayQueue?> getPlayQueueByIndex() async {
    final env = await call('getPlayQueueByIndex');
    final box = env['playQueueByIndex'] as Map<String, dynamic>?;
    if (box == null || box.isEmpty) return null;
    final pq = ServerPlayQueue.fromJson(box);
    return pq.entries.isEmpty && pq.currentIndex < 0 ? null : pq;
  }

  /// Persists the current play queue on the server (`savePlayQueue`).
  Future<void> savePlayQueue({
    required List<String> trackIds,
    String? currentTrackId,
    int? positionMs,
  }) async {
    final params = <String, String>{};
    if (currentTrackId != null && currentTrackId.isNotEmpty) {
      params['current'] = currentTrackId;
    }
    if (positionMs != null && positionMs >= 0) {
      params['position'] = positionMs.toString();
    }
    await call(
      'savePlayQueue',
      params: params,
      multiParams: trackIds.isEmpty ? const {} : {'id': trackIds},
    );
  }

  /// Persists the index-based play queue on the server (`savePlayQueueByIndex`).
  Future<void> savePlayQueueByIndex({
    required List<String> trackIds,
    required int currentIndex,
    int? positionMs,
  }) async {
    final params = <String, String>{};
    if (trackIds.isNotEmpty) {
      final safeIdx = currentIndex.clamp(0, trackIds.length - 1);
      params['currentIndex'] = safeIdx.toString();
    }
    if (positionMs != null && positionMs >= 0) {
      params['position'] = positionMs.toString();
    }
    await call(
      'savePlayQueueByIndex',
      params: params,
      multiParams: trackIds.isEmpty ? const {} : {'id': trackIds},
    );
  }

  /// Fetches similar tracks using Onzoku Sonic Analyzer similarity.
  Future<List<Track>> getSonicSimilarTracks(
    String id, {
    int count = 30,
  }) async {
    final env = await call(
      'getSonicSimilarTracks',
      params: {'id': id, 'count': count.toString()},
    );
    return _parseSonicMatches(env);
  }

  /// Builds an acoustic bridge between [startSongId] and [endSongId]
  /// (`GET /rest/findSonicPath.view`).
  Future<List<Track>> findSonicPath(
    String startSongId,
    String endSongId, {
    int? maxSteps,
  }) async {
    final env = await call(
      'findSonicPath',
      params: {
        'startSongId': startSongId,
        'endSongId': endSongId,
        if (maxSteps != null && maxSteps > 0) 'count': maxSteps.toString(),
      },
    );
    return _parseSonicMatches(env);
  }

  List<Track> _parseSonicMatches(Map<String, dynamic> env) {
    final raw = env['sonicMatch'] as List<dynamic>? ?? const [];
    final tracks = <Track>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        final entry = item['entry'];
        if (entry is Map<String, dynamic>) {
          tracks.add(Track.fromJson(entry));
        }
      }
    }
    return tracks;
  }

  /// Generates a multi-seed centroid sonic mix with optional implicit feedback
  /// modifiers (`POST /rest/onzoku/sonic/mix`).
  Future<List<Track>> getSonicMix({
    List<String>? seedTrackIds,
    String? playlistId,
    List<String>? excludeTrackIds,
    int count = 25,
    bool respectFeedback = true,
  }) async {
    final trimmedPlaylistId = playlistId?.trim();
    final body = <String, dynamic>{
      if (seedTrackIds != null && seedTrackIds.isNotEmpty)
        'seedTrackIds': seedTrackIds,
      if (trimmedPlaylistId != null && trimmedPlaylistId.isNotEmpty)
        'playlistId': trimmedPlaylistId,
      if (excludeTrackIds != null && excludeTrackIds.isNotEmpty)
        'excludeTrackIds': excludeTrackIds,
      'count': count,
      'respectFeedback': respectFeedback,
    };
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sonic/mix',
      jsonBody: body,
    );
    final songsBox = data['songs'];
    final raw = songsBox is Map<String, dynamic>
        ? (songsBox['song'] as List<dynamic>? ?? const [])
        : (data['song'] as List<dynamic>? ?? const []);
    return raw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
  }

  /// Generates an acoustic radio station filtered by vibe [preset] and/or
  /// explicit BPM / energy descriptor ranges (`GET /rest/onzoku/sonic/radio`).
  Future<List<Track>> getAcousticRadio({
    String? preset,
    double? bpmMin,
    double? bpmMax,
    double? energyMin,
    double? energyMax,
    int count = 25,
  }) async {
    final trimmedPreset = preset?.trim();
    final params = <String, String>{
      if (trimmedPreset != null && trimmedPreset.isNotEmpty)
        'preset': trimmedPreset,
      if (bpmMin != null) 'bpmMin': bpmMin.toString(),
      if (bpmMax != null) 'bpmMax': bpmMax.toString(),
      if (energyMin != null) 'energyMin': energyMin.toString(),
      if (energyMax != null) 'energyMax': energyMax.toString(),
      'count': count.toString(),
    };
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/sonic/radio',
      params: params,
    );
    final box = data['sonicRadio'] as Map<String, dynamic>? ?? data;
    final rawTracks = box['tracks'] as List<dynamic>? ?? const [];
    final tracks = <Track>[];
    for (final item in rawTracks) {
      if (item is Map<String, dynamic>) {
        final entry = item['entry'];
        if (entry is Map<String, dynamic>) {
          tracks.add(Track.fromJson(entry));
        } else if (item['id'] != null) {
          tracks.add(Track.fromJson(item));
        }
      }
    }
    return tracks;
  }

  /// Standard OpenSubsonic similar tracks (`getSimilarSongs2`).
  Future<List<Track>> getSimilarSongs2(String id, {int count = 30}) async {
    final env = await call(
      'getSimilarSongs2',
      params: {'id': id, 'count': count.toString()},
    );
    final box = env['similarSongs2'] as Map<String, dynamic>? ?? const {};
    final raw = box['song'] as List<dynamic>? ?? const [];
    return raw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
  }

  Future<List<Track>> getRandomSongs({
    int size = 40,
    String? genre,
    String? musicFolderId,
  }) async {
    final env = await call(
      'getRandomSongs',
      params: {
        'size': size.toString(),
        if (genre != null && genre.isNotEmpty) 'genre': genre,
        if (musicFolderId != null && musicFolderId.isNotEmpty)
          'musicFolderId': musicFolderId,
      },
    );
    final box = env['randomSongs'] as Map<String, dynamic>? ?? const {};
    final raw = box['song'] as List<dynamic>? ?? const [];
    return raw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
  }

  Future<List<Track>> getSongsByGenre(
    String genre, {
    int count = 30,
    int offset = 0,
    String? musicFolderId,
  }) async {
    final env = await call(
      'getSongsByGenre',
      params: {
        'genre': genre,
        'count': count.toString(),
        if (offset > 0) 'offset': offset.toString(),
        if (musicFolderId != null && musicFolderId.isNotEmpty)
          'musicFolderId': musicFolderId,
      },
    );
    final box = env['songsByGenre'] as Map<String, dynamic>? ?? const {};
    final raw = box['song'] as List<dynamic>? ?? const [];
    return raw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
  }

  Future<List<ShareInfo>> getShares() async {
    final env = await call('getShares');
    final box = env['shares'] as Map<String, dynamic>? ?? const {};
    final raw = box['share'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ShareInfo.fromJson)
        .toList();
  }

  Future<ShareInfo> createShare({
    required List<String> ids,
    String? description,
    int? expiresMs,
    String? password,
  }) async {
    final params = <String, String>{};
    if (description != null && description.trim().isNotEmpty) {
      params['description'] = description.trim();
    }
    if (expiresMs != null && expiresMs > 0) {
      params['expires'] = expiresMs.toString();
    }
    if (password != null && password.isNotEmpty) {
      params['password'] = password;
    }
    final env = await call(
      'createShare',
      params: params,
      multiParams: {'id': ids},
    );
    final box = env['shares'] as Map<String, dynamic>? ?? const {};
    final raw = box['share'] as List<dynamic>? ?? const [];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        return ShareInfo.fromJson(item);
      }
    }
    throw SubsonicException(
      code: 0,
      message: _l10n.coreCErrShareCreationEmpty,
    );
  }

  Future<void> updateShare({
    required String id,
    String? description,
    int? expires,
    String? password,
  }) async {
    final params = <String, String>{'id': id};
    if (description != null) {
      params['description'] = description.trim();
    }
    if (expires != null) {
      params['expires'] = expires.toString();
    }
    if (password != null) {
      params['password'] = password;
    }
    await call('updateShare', params: params);
  }

  Future<void> deleteShare(String id) async {
    await call('deleteShare', params: {'id': id});
  }

  Future<ScanStatus> startScan() async {
    final env = await call('startScan');
    final box = env['scanStatus'] as Map<String, dynamic>? ?? const {};
    return ScanStatus.fromJson(box);
  }

  Future<List<MusicFolder>> getMusicFolders() async {
    final env = await call('getMusicFolders');
    final box = env['musicFolders'] as Map<String, dynamic>? ?? const {};
    final raw = box['musicFolder'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(MusicFolder.fromJson)
        .toList();
  }

  /// Feature-detects whether the server exposes `upload.view`.
  Future<bool> supportsUpload() async {
    try {
      await call('upload', logApiErrors: false);
      return true;
    } on SubsonicException catch (e) {
      if (e.isNetworkError) rethrow;
      return e.code == 10;
    }
  }

  /// Uploads a local audio file or archive via OpenSubsonic `upload.view`.
  ///
  /// Creates a cancellable, server-scoped [http.Client] honoring
  /// [ServerConfig.allowSelfSignedCert] and [ServerConfig.customHeaders].
  /// The caller owns the returned client and must call `close()`.
  http.Client createCancellableHttpClient() => createServerHttpClient(server);

  /// Prefer passing [byteStream] + [length] so large FLAC albums and archives
  /// stream directly from disk without buffering in RAM. [bytes] is retained
  /// for backward compatibility with small in-memory uploads and tests.
  Future<UploadResult> uploadFile({
    required String filename,
    Stream<List<int>>? byteStream,
    int? length,
    List<int>? bytes,
    String? folderId,
    void Function(int sent, int total)? onProgress,
    http.Client? cancelClient,
    String? relativePath,
    String? batchId,
    bool? batchComplete,
    Duration sendTimeout = const Duration(minutes: 30),
    Duration responseTimeout = const Duration(minutes: 10),
  }) async {
    final Stream<List<int>> sourceStream;
    final int totalLength;
    if (byteStream != null && length != null) {
      sourceStream = byteStream;
      totalLength = length;
    } else if (bytes != null) {
      sourceStream = Stream<List<int>>.value(bytes);
      totalLength = bytes.length;
    } else {
      throw ArgumentError(
        'Either bytes or both byteStream and length must be provided',
      );
    }

    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    final params = _restAuthParams(
      extra: {
        if (folderId != null && folderId.isNotEmpty) 'sid': folderId,
        if (relativePath != null && relativePath.isNotEmpty)
          'relativePath': relativePath,
        if (batchId != null && batchId.isNotEmpty) 'batchId': batchId,
        if (batchComplete == true) 'batchComplete': 'true',
      },
    );
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/upload.view',
      queryParameters: params,
    );

    var sentBytes = 0;
    final Stream<List<int>> trackedStream = onProgress == null
        ? sourceStream
        : sourceStream.map<List<int>>((chunk) {
            sentBytes += chunk.length;
            onProgress(
              sentBytes > totalLength && totalLength > 0
                  ? totalLength
                  : sentBytes,
              totalLength,
            );
            return chunk;
          });

    final req = http.MultipartRequest('POST', uri)
      ..headers.addAll(_restAuthHeaders())
      ..files.add(
        http.MultipartFile(
          'file',
          http.ByteStream(trackedStream),
          totalLength,
          filename: filename,
        ),
      );
    final activeHttp = cancelClient != null
        ? wrapInjectedHttpClient(cancelClient, server)
        : _http;
    http.Response resp;
    try {
      final streamed = await activeHttp.send(req).timeout(sendTimeout);
      resp = await _readStreamedResponse(streamed, responseTimeout);
    } on TimeoutException {
      logger?.error(
        '[api] Upload timed out for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadTimedOut,
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      logger?.error(
        '[api] Upload network error for "$filename" (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadNetworkError(e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      logger?.error(
        '[api] Upload TLS error for "$filename" (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadError(e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      logger?.error(
        '[api] Upload client error for "$filename" (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadError(e.message),
        isNetworkError: true,
      );
    }
    if (resp.statusCode == 404) {
      logger?.warn(
        '[api] Upload unsupported (HTTP 404) for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrServerNoUpload,
      );
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      logger?.error(
        '[api] Upload auth failure (HTTP ${resp.statusCode}) for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: resp.statusCode == 401 ? 40 : 50,
        message: _l10n.coreCErrUploadAuthFailed(resp.statusCode),
      );
    }
    if (resp.statusCode == 413) {
      logger?.warn(
        '[api] Upload rejected (HTTP 413) for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadTooLarge,
      );
    }
    if (resp.statusCode >= 500) {
      logger?.error(
        '[api] Upload failed (HTTP ${resp.statusCode}) for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadFailedHttpFromServer(resp.statusCode),
        isNetworkError: true,
      );
    }

    Map<String, dynamic> decoded;
    try {
      final Object? body = (!kIsWeb && resp.bodyBytes.length > 64 * 1024)
          ? await compute(_decodeJsonPayloadBytes, resp.bodyBytes)
          : jsonDecode(utf8.decode(resp.bodyBytes));
      if (body is! Map<String, dynamic>) {
        throw const FormatException('Root JSON is not an object');
      }
      decoded = body;
    } on FormatException catch (e) {
      logger?.error(
        '[api] Upload invalid response (HTTP ${resp.statusCode}) for "$filename" (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw SubsonicException(
          code: 0,
          message: _l10n.coreCErrUploadFailedHttp(resp.statusCode),
        );
      }
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrInvalidUploadResponse(e.message),
      );
    }

    final env = decoded['subsonic-response'];
    if (env is! Map<String, dynamic>) {
      logger?.error(
        '[api] Upload missing envelope (HTTP ${resp.statusCode}) for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: 0,
        message: resp.statusCode < 200 || resp.statusCode >= 300
            ? _l10n.coreCErrUploadFailedHttp(resp.statusCode)
            : _l10n.coreCErrMissingSubsonicEnvelope,
      );
    }
    if (env['status'] != 'ok') {
      final errObj = env['error'] as Map<String, dynamic>?;
      final code = (errObj?['code'] as num?)?.toInt() ?? 0;
      final msg = errObj?['message']?.toString() ?? _l10n.coreCErrUploadFailed;
      logger?.error(
        '[api] Upload error ($code) for "$filename" (${AppLogger.redactUri(uri)}): $msg',
      );
      throw SubsonicException(code: code, message: msg);
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      logger?.error(
        '[api] Upload failed (HTTP ${resp.statusCode}) for "$filename" (${AppLogger.redactUri(uri)})',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadFailedHttp(resp.statusCode),
      );
    }
    final rawUpload = env['upload'];
    final resBox = rawUpload is Map<String, dynamic> ? rawUpload : env;
    return UploadResult.fromJson(resBox);
  }

  /// Finalizes a staged multi-file upload batch (e.g. when the last file failed
  /// or the user cancelled mid-batch) so previously uploaded files in [batchId]
  /// are not left stranded on the server.
  Future<UploadResult> finalizeUploadBatch({
    required String batchId,
    String? folderId,
    Duration requestTimeout = const Duration(seconds: 30),
  }) async {
    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    final params = buildAuthParams(
      server,
      extra: {
        if (folderId != null && folderId.isNotEmpty) 'sid': folderId,
        'batchId': batchId,
        'batchComplete': 'true',
      },
    );
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/upload.view',
      queryParameters: params,
    );
    final req = http.MultipartRequest('POST', uri)
      ..fields['batchId'] = batchId
      ..fields['batchComplete'] = 'true';
    if (folderId != null && folderId.isNotEmpty) {
      req.fields['sid'] = folderId;
    }

    http.Response resp;
    try {
      final streamed = await _http.send(req).timeout(requestTimeout);
      resp = await _readStreamedResponse(streamed, requestTimeout);
    } on TimeoutException {
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadBatchFinalizeTimedOut,
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadBatchFinalizeNetworkError(e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadBatchFinalizeError(e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrUploadBatchFinalizeError(e.message),
        isNetworkError: true,
      );
    }

    Map<String, dynamic> decoded;
    try {
      final Object? body = jsonDecode(utf8.decode(resp.bodyBytes));
      if (body is! Map<String, dynamic>) {
        throw const FormatException('Root JSON is not an object');
      }
      decoded = body;
    } on FormatException catch (e) {
      throw SubsonicException(
        code: resp.statusCode >= 400 ? resp.statusCode : 0,
        message: resp.statusCode >= 400
            ? _l10n.coreCErrUploadBatchFinalizeFailedHttp(resp.statusCode)
            : _l10n.coreCErrInvalidUploadBatchFinalizeResponse(e.message),
      );
    }

    final env = decoded['subsonic-response'];
    if (env is! Map<String, dynamic> || env['status'] != 'ok') {
      final errObj = env is Map<String, dynamic>
          ? env['error'] as Map<String, dynamic>?
          : null;
      final code = (errObj?['code'] as num?)?.toInt() ?? 0;
      final msg =
          errObj?['message']?.toString() ??
          _l10n.coreCErrUploadBatchFinalizeFailed;
      throw SubsonicException(code: code, message: msg);
    }
    final rawUpload = env['upload'];
    final resBox = rawUpload is Map<String, dynamic> ? rawUpload : env;
    return UploadResult.fromJson(resBox);
  }

  /// Queries the caller's own Onzoku upload library status (`onzoku/uploadLibrary`).
  Future<OnzokuUploadLibrary?> getOnzokuUploadLibrary() async {
    final env = await call('onzoku/uploadLibrary', params: {'action': 'status'});
    final box = env['onzokuUploadLibrary'] as Map<String, dynamic>?;
    if (box == null || box.isEmpty) return null;
    return OnzokuUploadLibrary.fromJson(box);
  }

  /// Toggles visibility (`share` vs `unshare`) of the caller's upload library.
  Future<void> setOnzokuUploadLibraryShared(bool shared) async {
    await call(
      'onzoku/uploadLibrary',
      params: {'action': shared ? 'share' : 'unshare'},
    );
  }

  /// Admin: lists all libraries registered on a Onzoku server (`onzoku/library`).
  Future<List<OnzokuLibraryItem>> getOnzokuLibraries() async {
    final env = await call('onzoku/library', params: {'action': 'list'});
    final box = env['onzokuLibraries'] as Map<String, dynamic>? ?? const {};
    final raw = box['onzokuLibrary'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(OnzokuLibraryItem.fromJson)
        .toList();
  }

  /// Admin: shares (`share`) or makes private (`unshare`) any upload library.
  Future<void> setOnzokuLibraryShared(int libraryId, bool shared) async {
    await call(
      'onzoku/library',
      params: {'action': shared ? 'share' : 'unshare', 'id': '$libraryId'},
    );
  }

  /// Admin: unregisters a library row from Onzoku (`onzoku/library?action=remove`).
  Future<void> removeOnzokuLibrary(int libraryId) async {
    await call(
      'onzoku/library',
      params: {'action': 'remove', 'id': '$libraryId'},
    );
  }

  /// Owner or admin: triggers a force scan of a specific upload library (`onzoku/scan`).
  Future<void> forceScanOnzokuLibrary(int libraryId) async {
    await call(
      'onzoku/scan',
      params: {'action': 'force', 'libraryId': '$libraryId'},
    );
  }

  Future<OnzokuLibraryItem> addOnzokuLibrary(String path) async {
    final env = await call(
      'onzoku/library',
      params: {'action': 'add', 'path': path},
    );
    final box = env['onzokuLibraries'] as Map<String, dynamic>? ?? const {};
    final raw = box['onzokuLibrary'] as List<dynamic>? ?? const [];
    final first = raw.whereType<Map<String, dynamic>>().firstOrNull;
    if (first == null) {
      return OnzokuLibraryItem(id: 0, name: path, path: path);
    }
    return OnzokuLibraryItem.fromJson(first);
  }

  Future<OnzokuServerInfo> getOnzokuServerInfo() async {
    final env = await call('onzoku/server');
    final box = env['onzokuServerInfo'] as Map<String, dynamic>? ?? const {};
    return OnzokuServerInfo.fromJson(box);
  }

  Future<OnzokuScanStatus> getOnzokuScanStatus() async {
    final env = await call('onzoku/scan', params: {'action': 'status'});
    final box = env['onzokuScan'] as Map<String, dynamic>? ?? const {};
    return OnzokuScanStatus.fromJson(box);
  }

  Future<OnzokuScanStatus> triggerOnzokuScan({int? libraryId}) async {
    final env = await call(
      'onzoku/scan',
      params: {
        'action': 'trigger',
        if (libraryId != null) 'libraryId': '$libraryId',
      },
    );
    final box = env['onzokuScan'] as Map<String, dynamic>? ?? const {};
    return OnzokuScanStatus.fromJson(box);
  }

  Future<OnzokuScanStatus> pauseOnzokuScan({int? libraryId}) async {
    final env = await call(
      'onzoku/scan',
      params: {
        'action': 'pause',
        if (libraryId != null) 'libraryId': '$libraryId',
      },
    );
    final box = env['onzokuScan'] as Map<String, dynamic>? ?? const {};
    return OnzokuScanStatus.fromJson(box);
  }

  Future<List<SubsonicUser>> getUsers() async {
    final env = await call('getUsers');
    final box = env['users'] as Map<String, dynamic>? ?? const {};
    final raw = box['user'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(SubsonicUser.fromJson)
        .toList(growable: false);
  }

  Future<void> createUser({
    required String username,
    required String password,
    String email = '',
    Map<String, bool> roles = const {},
    List<int>? musicFolderIds,
  }) async {
    final params = <String, String>{
      'username': username,
      'password': password,
      if (email.trim().isNotEmpty) 'email': email.trim(),
      for (final e in roles.entries) e.key: e.value ? 'true' : 'false',
    };
    final multi = musicFolderIds != null && musicFolderIds.isNotEmpty
        ? {'musicFolderId': musicFolderIds.map((e) => '$e').toList()}
        : const <String, List<String>>{};
    await call('createUser', params: params, multiParams: multi);
  }

  Future<void> updateUser({
    required String username,
    String? newUsername,
    String? password,
    String? email,
    int? maxBitRate,
    Map<String, bool> roles = const {},
    List<int>? musicFolderIds,
  }) async {
    final trimmedNewUsername = newUsername?.trim();
    final params = <String, String>{
      'username': username,
      if (trimmedNewUsername != null && trimmedNewUsername.isNotEmpty)
        'newUsername': trimmedNewUsername,
      if (password != null && password.isNotEmpty) 'password': password,
      if (email != null) 'email': email.trim(),
      if (maxBitRate != null) 'maxBitRate': '$maxBitRate',
      for (final e in roles.entries) e.key: e.value ? 'true' : 'false',
    };
    final multi = musicFolderIds != null
        ? {'musicFolderId': musicFolderIds.map((e) => '$e').toList()}
        : const <String, List<String>>{};
    await call('updateUser', params: params, multiParams: multi);
  }

  Future<void> deleteUser(String username) async {
    await call('deleteUser', params: {'username': username});
  }

  /// Changes a user's password via standard Subsonic `/rest/changePassword`.
  Future<void> changePassword({
    required String username,
    required String password,
  }) async {
    await call(
      'changePassword',
      params: {'username': username, 'password': password},
    );
  }

  /// Fetches the authenticated user's self-service account info
  /// (`GET /rest/onzoku/user/account`).
  Future<OnzokuAccountInfo> getOnzokuUserAccount() async {
    final data = await _callOnzokuJson('GET', 'onzoku/user/account');
    return OnzokuAccountInfo.fromJson(data);
  }

  /// Updates the authenticated user's own account details
  /// (`PUT /rest/onzoku/user/account`).
  Future<OnzokuAccountInfo> updateOnzokuUserAccount({
    String? newUsername,
    String? email,
    String? password,
  }) async {
    final trimmedNewUsername = newUsername?.trim();
    final body = <String, dynamic>{
      if (trimmedNewUsername != null && trimmedNewUsername.isNotEmpty)
        'newUsername': trimmedNewUsername,
      if (email != null) 'email': email.trim(),
      if (password != null && password.isNotEmpty) 'password': password,
    };
    final data = await _callOnzokuJson(
      'PUT',
      'onzoku/user/account',
      jsonBody: body,
    );
    return OnzokuAccountInfo.fromJson(data);
  }

  /// Admin: creates a user with a one-time invite/setup link instead of a
  /// manually-entered password (`POST /rest/onzoku/admin/users/invite`).
  Future<OnzokuUserInviteResult> createOnzokuUserInvite({
    required String username,
    String? email,
    int? maxBitRate,
    Map<String, bool> roles = const {},
    List<int>? musicFolderIds,
  }) async {
    final body = <String, dynamic>{
      'username': username.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (maxBitRate != null && maxBitRate > 0) 'maxBitRate': maxBitRate,
      if (roles.isNotEmpty) ...roles,
      if (roles.isNotEmpty) 'roles': roles,
      'musicFolderIds': ?musicFolderIds,
    };
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/admin/users/invite',
      jsonBody: body,
    );
    return OnzokuUserInviteResult.fromJson(data);
  }

  /// Admin: generates a one-time password reset link for an existing user
  /// (`POST /rest/onzoku/admin/users/reset-link`).
  Future<OnzokuUserInviteResult> createOnzokuUserResetLink({
    required String username,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/admin/users/reset-link',
      jsonBody: {'username': username.trim()},
    );
    return OnzokuUserInviteResult.fromJson(data, defaultKind: 'reset');
  }

  Future<List<OnzokuApiKeyItem>> listOnzokuApiKeys() async {
    final env = await call('onzoku/apiKey', params: {'action': 'list'});
    final box = env['onzokuApiKeys'] as Map<String, dynamic>? ?? const {};
    final raw = box['onzokuApiKey'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(OnzokuApiKeyItem.fromJson)
        .toList(growable: false);
  }

  Future<OnzokuApiKeyItem> createOnzokuApiKey({
    required String name,
    String user = '',
    String expiresIso = '',
  }) async {
    final env = await call(
      'onzoku/apiKey',
      params: {
        'action': 'create',
        'name': name,
        if (user.trim().isNotEmpty) 'user': user.trim(),
        if (expiresIso.trim().isNotEmpty) 'expires': expiresIso.trim(),
      },
    );
    final box = env['onzokuApiKeys'] as Map<String, dynamic>? ?? const {};
    final raw = box['onzokuApiKey'] as List<dynamic>? ?? const [];
    final first = raw.whereType<Map<String, dynamic>>().firstOrNull;
    if (first == null) {
      throw SubsonicException(code: 0, message: _l10n.coreCErrNoKeyReturned);
    }
    return OnzokuApiKeyItem.fromJson(first);
  }

  Future<void> revokeOnzokuApiKey(String id) async {
    await call('onzoku/apiKey', params: {'action': 'revoke', 'id': id});
  }

  Future<OnzokuIntegrationsStatus> getOnzokuIntegrations({
    String user = '',
    int? libraryId,
  }) async {
    final env = await call(
      'onzoku/integrations',
      params: {
        if (user.trim().isNotEmpty) 'user': user.trim(),
        if (libraryId != null && libraryId > 0) 'libraryId': '$libraryId',
      },
    );
    final box = env['integrations'] as Map<String, dynamic>? ?? const {};
    return OnzokuIntegrationsStatus.fromJson(box);
  }

  Future<String> linkListenBrainz({
    required String token,
    String user = '',
  }) async {
    final env = await call(
      'onzoku/integrations/listenBrainz/link',
      params: {
        'token': token,
        if (user.trim().isNotEmpty) 'user': user.trim(),
      },
    );
    final box = env['listenBrainzLink'] as Map<String, dynamic>? ?? const {};
    return box['username']?.toString() ?? '';
  }

  Future<void> unlinkListenBrainz({String user = ''}) async {
    await call(
      'onzoku/integrations/listenBrainz/unlink',
      params: {if (user.trim().isNotEmpty) 'user': user.trim()},
    );
  }

  Future<void> syncListenBrainz({String user = ''}) async {
    await call(
      'onzoku/integrations/listenBrainz/sync',
      params: {if (user.trim().isNotEmpty) 'user': user.trim()},
    );
  }

  Future<void> triggerMusicBrainzArtistInfo({int? libraryId}) async {
    await call(
      'onzoku/integrations/musicBrainz/artistInfo',
      params: {
        if (libraryId != null && libraryId > 0) 'libraryId': '$libraryId',
      },
    );
  }

  Future<void> triggerMusicBrainzAlbumInfo({int? libraryId}) async {
    await call(
      'onzoku/integrations/musicBrainz/albumInfo',
      params: {
        if (libraryId != null && libraryId > 0) 'libraryId': '$libraryId',
      },
    );
  }

  Future<OnzokuLyricProviders> getLyricProvidersConfig() async {
    final env = await call('getLyricProviders');
    final box =
        env['onzokuLyricProviders'] as Map<String, dynamic>? ?? const {};
    return OnzokuLyricProviders.fromJson(box);
  }

  Future<List<OnzokuLyricProviderItem>> getLyricProviders() async {
    final cfg = await getLyricProvidersConfig();
    return cfg.providers;
  }

  Future<OnzokuLyricProviders> setLyricProvidersConfig(
    List<OnzokuLyricProviderItem> providers, {
    bool? allowByModel,
  }) async {
    final spec = providers
        .map((p) {
          final token =
              p.quality.isNotEmpty ? '${p.provider}:${p.quality}' : p.provider;
          return p.enabled ? token : 'off:$token';
        })
        .join(',');
    final env = await call(
      'setLyricProviders',
      params: {
        if (spec.isNotEmpty) 'providers': spec,
        if (allowByModel != null) 'allowByModel': allowByModel.toString(),
      },
    );
    final box =
        env['onzokuLyricProviders'] as Map<String, dynamic>? ?? const {};
    return OnzokuLyricProviders.fromJson(box);
  }

  Future<List<OnzokuLyricProviderItem>> setLyricProviders(
    List<OnzokuLyricProviderItem> providers, {
    bool? allowByModel,
  }) async {
    final cfg = await setLyricProvidersConfig(
      providers,
      allowByModel: allowByModel,
    );
    return cfg.providers;
  }

  /// Fetches server-curated daily Quick Picks from Onzoku (`/rest/onzoku/getQuickPicks.view`).
  Future<List<QuickPick>> getOnzokuQuickPicks({bool refresh = false}) async {
    final env = await call(
      'onzoku/getQuickPicks',
      params: {if (refresh) 'refresh': 'true'},
    );
    final rawRoot = env['onzokuQuickPicks'] ?? env['quickPicks'];
    final List<dynamic> rawList;
    if (rawRoot is List) {
      rawList = rawRoot;
    } else if (rawRoot is Map<String, dynamic>) {
      rawList =
          (rawRoot['pick'] ??
                  rawRoot['quickPick'] ??
                  rawRoot['picks'] ??
                  rawRoot['onzokuQuickPick'])
              as List<dynamic>? ??
          const [];
    } else {
      rawList = const [];
    }

    final out = <QuickPick>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final rawSongs =
          (item['song'] ??
                  item['songs'] ??
                  item['track'] ??
                  item['tracks'] ??
                  item['entry'])
              as List<dynamic>? ??
          const [];
      final tracks = rawSongs
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(growable: false);
      final rawSeed = item['seed'] ?? item['seedTrack'];
      final Track seedTrack;
      final List<Track> pool;
      if (rawSeed is Map<String, dynamic>) {
        final parsedSeed = Track.fromJson(rawSeed);
        seedTrack = parsedSeed;
        pool = tracks
            .where((t) => t.id != parsedSeed.id)
            .toList(growable: false);
      } else if (tracks.isNotEmpty) {
        seedTrack = tracks.first;
        pool = tracks.skip(1).toList(growable: false);
      } else {
        continue;
      }

      final covers = <String>[];
      final seenCovers = <String>{};
      final rawCovers =
          item['collageCoverIds'] ?? item['coverIds'] ?? item['coverArt'];
      if (rawCovers is List) {
        for (final c in rawCovers) {
          final cid = c?.toString() ?? '';
          if (cid.isNotEmpty && seenCovers.add(cid)) {
            covers.add(cid);
            if (covers.length == 4) break;
          }
        }
      }
      if (covers.length < 4) {
        for (final t in [seedTrack, ...pool]) {
          final cid = t.coverArt.isNotEmpty
              ? t.coverArt
              : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : '');
          if (cid.isNotEmpty && seenCovers.add(cid)) {
            covers.add(cid);
            if (covers.length == 4) break;
          }
        }
      }

      out.add(
        QuickPick(
          id: item['id']?.toString() ?? '',
          title: item['title']?.toString() ?? '',
          subtitle: item['subtitle']?.toString() ?? '',
          seedTrack: seedTrack,
          collageCoverIds: covers,
          heuristicPool: pool,
        ),
      );
    }
    return out;
  }

  Future<OnzokuLyricsTrace> traceOnzokuLyrics({
    required String trackId,
    bool enhanced = true,
    bool providerOnly = false,
    bool live = true,
    bool allProviders = true,
  }) async {
    final env = await call(
      'onzoku/lyricsTrace',
      params: {
        'id': trackId,
        'enhanced': enhanced ? 'true' : 'false',
        if (providerOnly) 'enhancedSource': 'provider',
        if (live) 'live': 'true',
        if (allProviders) 'all': 'true',
      },
    );
    final box = env['onzokuLyricsTrace'] as Map<String, dynamic>? ?? const {};
    return OnzokuLyricsTrace.fromJson(box);
  }

  static Map<String, dynamic> _unwrapRawLyricsPayload(
    Map<String, dynamic> env,
  ) {
    final nested = env['onzokuRawLyrics'] ?? env['lyrics'];
    if (nested is Map<String, dynamic>) return nested;
    return env;
  }

  Future<OnzokuRawLyrics> getOnzokuRawLyrics(String trackId) async {
    final env = await _callOnzokuJson(
      'GET',
      'onzoku/lyrics/raw',
      params: {'id': trackId},
    );
    return OnzokuRawLyrics.fromJson(_unwrapRawLyricsPayload(env));
  }

  Future<OnzokuRawLyrics> saveOnzokuLyrics({
    required String trackId,
    required String lrc,
    String? lyricsfile,
  }) async {
    final env = await _callOnzokuJson(
      'POST',
      'onzoku/lyrics/save',
      jsonBody: {
        'id': trackId,
        'lrc': lrc,
        'lyricsfile': ?lyricsfile,
      },
    );
    return OnzokuRawLyrics.fromJson(_unwrapRawLyricsPayload(env));
  }

  Future<OnzokuRawLyrics> refetchOnzokuLyrics(String trackId) async {
    final env = await _callOnzokuJson(
      'POST',
      'onzoku/lyrics/refetch',
      jsonBody: {'id': trackId},
    );
    return OnzokuRawLyrics.fromJson(_unwrapRawLyricsPayload(env));
  }

  Future<OnzokuTranscodeList> listOnzokuTranscodeProfiles() async {
    final env = await call(
      'onzoku/transcodeProfile',
      params: {'action': 'list'},
    );
    final box =
        env['onzokuTranscodeProfiles'] as Map<String, dynamic>? ?? const {};
    return OnzokuTranscodeList.fromJson(box);
  }

  Future<void> createOnzokuTranscodeProfile({
    required String format,
    required int bitRate,
  }) async {
    await call(
      'onzoku/transcodeProfile',
      params: {'action': 'create', 'format': format, 'bitrate': '$bitRate'},
    );
  }

  Future<void> setOnzokuTranscodeProfileEnabled({
    required String id,
    required bool enabled,
  }) async {
    await call(
      'onzoku/transcodeProfile',
      params: {
        'action': 'update',
        'id': id,
        'enabled': enabled ? '1' : '0',
      },
    );
  }

  Future<void> deleteOnzokuTranscodeProfile(String id) async {
    await call(
      'onzoku/transcodeProfile',
      params: {'action': 'delete', 'id': id},
    );
  }

  Future<void> setOnzokuTranscodeOverride({
    required String user,
    String clientName = '',
    required String format,
    required int bitRate,
  }) async {
    await call(
      'onzoku/transcodeProfile',
      params: {
        'action': 'setOverride',
        'user': user,
        if (clientName.trim().isNotEmpty) 'client': clientName.trim(),
        'format': format,
        'bitrate': '$bitRate',
      },
    );
  }

  Future<void> clearOnzokuTranscodeOverride({
    required String user,
    String clientName = '',
  }) async {
    await call(
      'onzoku/transcodeProfile',
      params: {
        'action': 'clearOverride',
        'user': user,
        if (clientName.trim().isNotEmpty) 'client': clientName.trim(),
      },
    );
  }

  Future<OnzokuLogPage> getOnzokuLogs({
    String level = '',
    String query = '',
    int? after,
    int limit = 200,
  }) async {
    final env = await call(
      'onzoku/logs',
      params: {
        if (level.isNotEmpty) 'level': level,
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (after != null) 'after': '$after',
        'limit': '$limit',
      },
    );
    final box = env['onzokuLogEntries'] as Map<String, dynamic>? ?? const {};
    return OnzokuLogPage.fromJson(box);
  }

  Future<String> downloadOnzokuLogsText() => _getRawText(
    'onzoku/logs/download',
    logLabel: 'Log download',
    localizedLabel: _l10n.coreCLabelLogDownload,
  );

  /// Exports a standard or smart playlist as raw M3U8 text
  /// (`GET /rest/onzoku/playlist/export.m3u8?id=<playlistId>`).
  Future<String> exportPlaylistM3U8(String playlistId) => _getRawText(
    'onzoku/playlist/export.m3u8',
    params: {'id': playlistId},
    logLabel: 'Playlist export',
    localizedLabel: _l10n.coreCLabelPlaylistExport,
  );

  /// Imports an M3U/M3U8 playlist payload (`POST /rest/onzoku/playlist/import.m3u8`).
  Future<M3UImportResult> importPlaylistM3U8({
    String? name,
    String? playlistId,
    String? comment,
    bool? public,
    String mode = 'replace',
    required String content,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/playlist/import.m3u8',
      jsonBody: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (playlistId != null && playlistId.trim().isNotEmpty)
          'playlistId': playlistId.trim(),
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
        'public': ?public,
        'mode': mode,
        'content': content,
      },
    );
    return M3UImportResult.fromJson(data);
  }

  Future<String> _getRawText(
    String endpoint, {
    Map<String, String> params = const {},
    required String logLabel,
    required String localizedLabel,
  }) async {
    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final uri = baseUri.replace(
      path: '${baseUri.path}/rest/$cleanEndpoint',
      queryParameters: _restAuthParams(extra: params),
    );
    final authHeaders = _restAuthHeaders();
    final sw = Stopwatch()..start();
    http.Response resp;
    try {
      resp = await _http
          .get(uri, headers: authHeaders.isEmpty ? null : authHeaders)
          .timeout(timeout);
    } on TimeoutException {
      sw.stop();
      logger?.error(
        '[api] $logLabel timed out (${sw.elapsedMilliseconds}ms): ${AppLogger.redactUri(uri)}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrLabeledTimedOut(localizedLabel),
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      sw.stop();
      logger?.error(
        '[api] $logLabel network error (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrLabeledNetworkError(localizedLabel, e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      sw.stop();
      logger?.error(
        '[api] $logLabel TLS error (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrLabeledError(localizedLabel, e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      sw.stop();
      logger?.error(
        '[api] $logLabel client error (${AppLogger.redactUri(uri)}): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrLabeledError(localizedLabel, e.message),
        isNetworkError: true,
      );
    }
    sw.stop();
    if (sw.elapsedMilliseconds > _slowRequestThresholdMs) {
      logger?.warn(
        '[api] Slow GET ${AppLogger.redactUri(uri)} (${sw.elapsedMilliseconds}ms, HTTP ${resp.statusCode})',
      );
    }
    if (resp.statusCode >= 500) {
      logger?.error(
        '[api] $logLabel failed (HTTP ${resp.statusCode}): ${AppLogger.redactUri(uri)}',
      );
      throw SubsonicException(
        code: resp.statusCode,
        message: _l10n.coreCErrLabeledFailedHttp(
          localizedLabel,
          resp.statusCode,
        ),
        isNetworkError: true,
      );
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      logger?.error(
        '[api] $logLabel auth failure (HTTP ${resp.statusCode}): ${AppLogger.redactUri(uri)}',
      );
      throw SubsonicException(
        code: resp.statusCode == 401 ? 40 : 50,
        message: _l10n.coreCErrLabeledAuthFailed(
          localizedLabel,
          resp.statusCode,
        ),
      );
    }
    if (resp.statusCode >= 400) {
      var errMsg = _l10n.coreCErrLabeledFailedHttp(
        localizedLabel,
        resp.statusCode,
      );
      try {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          final rawErr = decoded['error']?.toString();
          if (rawErr != null && rawErr.isNotEmpty) {
            errMsg = rawErr;
          }
        }
      } catch (_) {}
      logger?.error(
        '[api] $logLabel failed (HTTP ${resp.statusCode}): ${AppLogger.redactUri(uri)}',
      );
      throw SubsonicException(
        code: resp.statusCode,
        message: errMsg,
      );
    }
    return utf8.decode(resp.bodyBytes, allowMalformed: true);
  }

  /// Sends a GET, POST, PUT, or DELETE request to an Onzoku JSON extension
  /// endpoint (`/rest/<endpoint>`), supporting both raw JSON and
  /// `subsonic-response` envelopes cleanly.
  Future<Map<String, dynamic>> _callOnzokuJson(
    String method,
    String endpoint, {
    Map<String, String> params = const {},
    Object? jsonBody,
    bool rawApiPath = false,
  }) async {
    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final pathPrefix = rawApiPath ? '' : '/rest';
    final uri = baseUri.replace(
      path: '${baseUri.path}$pathPrefix/$cleanEndpoint',
      queryParameters: _restAuthParams(extra: params),
    );
    final baseHeaders = _restAuthHeaders();
    final jsonHeaders = _restAuthHeaders(
      jsonBody != null
          ? const {'Content-Type': 'application/json; charset=utf-8'}
          : null,
    );
    final sw = Stopwatch()..start();
    http.Response resp;
    try {
      final upper = method.toUpperCase();
      if (upper == 'POST') {
        resp = await _http
            .post(
              uri,
              headers: jsonHeaders.isEmpty ? null : jsonHeaders,
              body: jsonBody != null ? jsonEncode(jsonBody) : null,
            )
            .timeout(timeout);
      } else if (upper == 'PUT') {
        resp = await _http
            .put(
              uri,
              headers: jsonHeaders.isEmpty ? null : jsonHeaders,
              body: jsonBody != null ? jsonEncode(jsonBody) : null,
            )
            .timeout(timeout);
      } else if (upper == 'DELETE') {
        resp = await _http
            .delete(uri, headers: baseHeaders.isEmpty ? null : baseHeaders)
            .timeout(timeout);
      } else {
        resp = await _http
            .get(uri, headers: baseHeaders.isEmpty ? null : baseHeaders)
            .timeout(timeout);
      }
    } on TimeoutException {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} timed out after ${sw.elapsedMilliseconds}ms',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrRequestTimedOut,
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} network error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrServerUnreachable(e.message),
        isNetworkError: true,
      );
    } on TlsException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} TLS error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      sw.stop();
      logger?.warn(
        '[api] $method ${AppLogger.redactUri(uri)} client error (${sw.elapsedMilliseconds}ms): ${e.message}',
      );
      throw SubsonicException(
        code: 0,
        message: _l10n.coreCErrNetworkError(e.message),
        isNetworkError: true,
      );
    }
    sw.stop();
    if (sw.elapsedMilliseconds > _slowRequestThresholdMs) {
      logger?.warn(
        '[api] Slow $method ${AppLogger.redactUri(uri)} (${sw.elapsedMilliseconds}ms, HTTP ${resp.statusCode})',
      );
    }

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw SubsonicException(
        code: resp.statusCode == 401 ? 40 : 50,
        message: _l10n.coreCErrHttpAuthFailed(resp.statusCode),
      );
    }

    Map<String, dynamic> decoded = const {};
    if (resp.bodyBytes.isNotEmpty) {
      try {
        final rawText = utf8.decode(resp.bodyBytes).trim();
        if (rawText.isNotEmpty) {
          final parsed = jsonDecode(rawText);
          if (parsed is Map<String, dynamic>) {
            decoded = parsed;
          }
        }
      } on FormatException catch (e) {
        if (resp.statusCode >= 400) {
          throw SubsonicException(
            code: resp.statusCode,
            message: _l10n.coreCErrHttpFromServer(resp.statusCode),
            isNetworkError: resp.statusCode >= 500,
          );
        }
        throw SubsonicException(
          code: 0,
          message: _l10n.coreCErrInvalidServerResponse(e.message),
        );
      }
    }

    final envelope = decoded['subsonic-response'];
    if (envelope is Map<String, dynamic>) {
      if (envelope['status'] != 'ok') {
        final errObj = envelope['error'] as Map<String, dynamic>?;
        final code = (errObj?['code'] as num?)?.toInt() ?? resp.statusCode;
        final msg =
            errObj?['message']?.toString() ?? _l10n.coreCErrUnknownOpenSubsonic;
        throw SubsonicException(code: code, message: msg);
      }
      onApiSuccess?.call();
      return envelope;
    }

    if (resp.statusCode >= 400 || decoded['ok'] == false) {
      final errMsg =
          decoded['error']?.toString() ??
          decoded['message']?.toString() ??
          _l10n.coreCErrHttpFromServer(resp.statusCode);
      throw SubsonicException(
        code: resp.statusCode,
        message: errMsg,
        isNetworkError: resp.statusCode >= 500,
      );
    }

    onApiSuccess?.call();
    return decoded;
  }

  // ---------------------------------------------------------------------------
  // Onzoku User Preferences
  // ---------------------------------------------------------------------------

  /// Fetches synced per-user preferences from Onzoku
  /// (`GET /rest/onzoku/user/preferences`).
  Future<({Map<String, dynamic> preferences, int updatedAt})>
  getOnzokuUserPreferences() async {
    final data = await _callOnzokuJson('GET', 'onzoku/user/preferences');
    final box = data['userPreferences'] is Map<String, dynamic>
        ? data['userPreferences'] as Map<String, dynamic>
        : data;
    final rawPrefs = box['preferences'];
    final prefs = rawPrefs is Map
        ? Map<String, dynamic>.from(rawPrefs)
        : <String, dynamic>{};
    final rawUpdated = box['updatedAt'];
    final updatedAt = rawUpdated is num
        ? rawUpdated.toInt()
        : (rawUpdated is String ? int.tryParse(rawUpdated) ?? 0 : 0);
    return (preferences: prefs, updatedAt: updatedAt);
  }

  /// Updates synced per-user preferences on Onzoku
  /// (`PUT /rest/onzoku/user/preferences`).
  Future<void> updateOnzokuUserPreferences(
    Map<String, dynamic> preferences, {
    bool merge = false,
  }) async {
    await _callOnzokuJson(
      'PUT',
      'onzoku/user/preferences',
      jsonBody: <String, dynamic>{
        'preferences': preferences,
        'merge': merge,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Onzoku Server-Side Discord Presence
  // ---------------------------------------------------------------------------

  /// Fetches the current user's server-side Discord Presence configuration
  /// (`GET /rest/onzoku/user/discord-presence`).
  Future<OnzokuDiscordPresenceConfig> getOnzokuDiscordPresence() async {
    final data = await _callOnzokuJson('GET', 'onzoku/user/discord-presence');
    return OnzokuDiscordPresenceConfig.fromJson(data);
  }

  /// Updates the current user's server-side Discord Presence configuration
  /// (`PUT /rest/onzoku/user/discord-presence`).
  Future<OnzokuDiscordPresenceConfig> updateOnzokuDiscordPresence({
    bool? enabled,
    String? token,
    bool clearToken = false,
    bool? showSessionParty,
    bool? showWhenPaused,
    int? displayType,
    int? activityType,
    bool? showTimestamps,
    String? imagePriority,
    String? clientId,
  }) async {
    final body = <String, dynamic>{
      'enabled': ?enabled,
      if (clearToken) 'token': '' else 'token': ?token,
      'showSessionParty': ?showSessionParty,
      'showWhenPaused': ?showWhenPaused,
      'displayType': ?displayType,
      'activityType': ?activityType,
      'showTimestamps': ?showTimestamps,
      'imagePriority': ?imagePriority,
      'clientId': ?clientId,
    };
    final data = await _callOnzokuJson(
      'PUT',
      'onzoku/user/discord-presence',
      jsonBody: body,
    );
    return OnzokuDiscordPresenceConfig.fromJson(data);
  }

  /// Deletes the current user's server-side Discord Presence token and disables
  /// presence (`DELETE /rest/onzoku/user/discord-presence`).
  Future<void> deleteOnzokuDiscordPresence() async {
    await _callOnzokuJson('DELETE', 'onzoku/user/discord-presence');
  }

  /// Starts an ephemeral Discord Remote Auth (QR Login) session on Onzoku
  /// (`POST /rest/onzoku/discordPresence/qr/start`).
  Future<OnzokuDiscordQrSession> startOnzokuDiscordQrLogin() async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/discordPresence/qr/start',
    );
    return OnzokuDiscordQrSession.fromJson(data);
  }

  /// Polls the status of a Discord QR Login session
  /// (`GET /rest/onzoku/discordPresence/qr/status`).
  Future<OnzokuDiscordQrSession> getOnzokuDiscordQrStatus(
    String sessionId,
  ) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/discordPresence/qr/status',
      params: {'sessionId': sessionId},
    );
    return OnzokuDiscordQrSession.fromJson(data);
  }

  /// Cancels an active Discord QR Login session
  /// (`POST /rest/onzoku/discordPresence/qr/cancel`).
  Future<void> cancelOnzokuDiscordQrLogin(String sessionId) async {
    await _callOnzokuJson(
      'POST',
      'onzoku/discordPresence/qr/cancel',
      jsonBody: {'sessionId': sessionId},
    );
  }

  // ---------------------------------------------------------------------------
  // Onzoku Listening Stats
  // ---------------------------------------------------------------------------

  /// Fetches listening recap stats (`/rest/onzoku/stats`).
  Future<ListeningStats> getStats({
    String range = '30d',
    int limit = 10,
  }) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/stats',
      params: {'range': range, 'limit': '$limit'},
    );
    final box =
        (data['stats'] ?? data['listeningStats'] ?? data['onzokuStats'])
            as Map<String, dynamic>? ??
        data;
    return ListeningStats.fromJson(box);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Smart Playlists
  // ---------------------------------------------------------------------------

  /// Lists all smart playlists (`/rest/onzoku/smartPlaylist`).
  Future<List<SmartPlaylist>> getSmartPlaylists() async {
    final data = await _callOnzokuJson('GET', 'onzoku/smartPlaylist');
    final raw =
        (data['smartPlaylists'] ??
                (data['onzokuSmartPlaylists'] is Map<String, dynamic>
                    ? (data['onzokuSmartPlaylists']
                          as Map<String, dynamic>)['smartPlaylist']
                    : null))
            as List<dynamic>? ??
        const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(SmartPlaylist.fromJson)
        .toList(growable: false);
  }

  /// Creates or updates a smart playlist (`POST /rest/onzoku/smartPlaylist`).
  Future<SmartPlaylist> saveSmartPlaylist(SmartPlaylist playlist) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/smartPlaylist',
      jsonBody: playlist.toJson(),
    );
    final box =
        (data['smartPlaylist'] ?? data['playlist']) as Map<String, dynamic>? ??
        data;
    if (box['name'] == null && playlist.name.isNotEmpty) {
      return playlist;
    }
    return SmartPlaylist.fromJson(box);
  }

  /// Previews matching track count and sample tracks for [rules]
  /// (`POST /rest/onzoku/smartPlaylist/preview`).
  Future<SmartPlaylistPreview> previewSmartPlaylist(
    SmartPlaylistRules rules, {
    String sortBy = 'random',
    int maxItems = 50,
    int sampleLimit = 10,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/smartPlaylist/preview',
      jsonBody: {
        'rules': rules.toJson(),
        'sortBy': sortBy,
        'maxItems': maxItems,
        'sampleLimit': sampleLimit,
      },
    );
    return SmartPlaylistPreview.fromJson(data);
  }

  /// Deletes a smart playlist (`DELETE /rest/onzoku/smartPlaylist?id=...`).
  Future<void> deleteSmartPlaylist(String id) async {
    await _callOnzokuJson(
      'DELETE',
      'onzoku/smartPlaylist',
      params: {'id': id},
    );
  }

  /// Evaluates [smartPlaylistId] and materializes its matching tracks as a new
  /// static playlist owned by the caller
  /// (`POST /rest/onzoku/smartPlaylist/freeze`).
  Future<Playlist> freezeSmartPlaylist(
    String smartPlaylistId, {
    String? name,
    String? comment,
    bool? isPublic,
  }) async {
    final trimmedName = name?.trim();
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/smartPlaylist/freeze',
      jsonBody: <String, dynamic>{
        'id': smartPlaylistId.trim(),
        if (trimmedName != null && trimmedName.isNotEmpty) 'name': trimmedName,
        'comment': ?comment,
        'public': ?isPublic,
      },
    );
    final box = data['playlist'] as Map<String, dynamic>? ?? data;
    return Playlist.fromJson(box);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Beets Tagger (Admin)
  // ---------------------------------------------------------------------------

  /// Fetches Beets tagger status, presets, and library list.
  Future<TaggerStatus> getTaggerStatus() async {
    final data = await _callOnzokuJson('GET', 'onzoku/tagger/status');
    return TaggerStatus.fromJson(data);
  }

  /// Starts installing the Beets tagger environment on the server.
  Future<TaggerStatus> installTagger() async {
    final data = await _callOnzokuJson('POST', 'onzoku/tagger/install');
    return TaggerStatus.fromJson(data);
  }

  /// Uninstalls the Beets tagger environment on the server.
  Future<TaggerStatus> uninstallTagger() async {
    final data = await _callOnzokuJson('POST', 'onzoku/tagger/uninstall');
    return TaggerStatus.fromJson(data);
  }

  /// Updates Beets tagger configuration on the server.
  Future<TaggerStatus> updateTaggerConfig(TaggerConfig config) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tagger/config',
      jsonBody: config.toJson(),
    );
    return TaggerStatus.fromJson(data);
  }

  /// Previews sample destination paths for a path [template].
  Future<TaggerPathPreview> previewTaggerPath(String template) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tagger/previewPath',
      jsonBody: {'template': template},
    );
    return TaggerPathPreview.fromJson(data);
  }

  /// Fetches the Beets tagger review queue.
  Future<List<TaggerQueueItem>> getTaggerQueue() async {
    final data = await _callOnzokuJson('GET', 'onzoku/tagger/queue');
    final raw = data['items'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(TaggerQueueItem.fromJson)
        .toList(growable: false);
  }

  /// Runs identification on a directory or set of tracks.
  Future<TaggerQueueItem> identifyTagger({
    int? libraryId,
    String? dir,
    List<String>? trackIds,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tagger/identify',
      jsonBody: {
        if (libraryId != null && libraryId > 0) 'libraryId': libraryId,
        if (dir != null && dir.isNotEmpty) 'dir': dir,
        if (trackIds != null && trackIds.isNotEmpty) 'trackIds': trackIds,
      },
    );
    final item = data['item'] as Map<String, dynamic>? ?? data;
    return TaggerQueueItem.fromJson(item);
  }

  /// Applies a selected candidate's tags (and optional file organization) to a queue item.
  Future<TaggerQueueItem> applyTagger({
    required String queueId,
    String? candidateId,
    List<TaggerTrackTags>? overrides,
    bool? organizeFiles,
    bool? fetchArt,
    String? pathTemplate,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tagger/apply',
      jsonBody: {
        'queueId': queueId,
        if (candidateId != null && candidateId.isNotEmpty)
          'candidateId': candidateId,
        if (overrides != null && overrides.isNotEmpty)
          'overrides': [for (final o in overrides) o.toJson()],
        'organizeFiles': ?organizeFiles,
        'fetchArt': ?fetchArt,
        if (pathTemplate != null && pathTemplate.isNotEmpty)
          'pathTemplate': pathTemplate,
      },
    );
    final item = data['item'] as Map<String, dynamic>? ?? data;
    return TaggerQueueItem.fromJson(item);
  }

  /// Marks a tagger queue item as skipped.
  Future<void> skipTagger(String id) async {
    await _callOnzokuJson(
      'POST',
      'onzoku/tagger/skip',
      jsonBody: {'id': id},
    );
  }

  /// Removes a tagger queue item from the server queue.
  Future<void> deleteTaggerQueueItem(String id) async {
    await _callOnzokuJson(
      'POST',
      'onzoku/tagger/delete',
      jsonBody: {'id': id},
    );
  }

  /// Re-runs Beets identification on an existing queue item
  /// (`POST /api/tagger/queue/reidentify`). When [splitSingles] is `true`,
  /// splits a multi-file queue item into individual singleton queue items.
  Future<List<TaggerQueueItem>> reidentifyTaggerQueueItem(
    String queueId, {
    bool splitSingles = false,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'api/tagger/queue/reidentify',
      rawApiPath: true,
      jsonBody: {'queueId': queueId, 'splitSingles': splitSingles},
    );
    final rawItems = data['items'] as List<dynamic>?;
    if (rawItems != null) {
      return rawItems
          .whereType<Map<String, dynamic>>()
          .map(TaggerQueueItem.fromJson)
          .toList(growable: false);
    }
    final single = data['item'];
    if (single is Map<String, dynamic>) {
      return [TaggerQueueItem.fromJson(single)];
    }
    return const [];
  }

  /// Searches MusicBrainz / Beets candidates interactively for a queue item
  /// (`POST /api/tagger/queue/search`).
  Future<List<TaggerCandidate>> searchTaggerCandidates({
    required String queueId,
    String? artist,
    String? album,
    String? title,
    String? query,
    String? releaseId,
    String? recordingId,
    int limit = 15,
  }) async {
    final trimmedArtist = artist?.trim();
    final trimmedAlbum = album?.trim();
    final trimmedTitle = title?.trim();
    final trimmedQuery = query?.trim();
    final trimmedReleaseId = releaseId?.trim();
    final trimmedRecordingId = recordingId?.trim();

    final data = await _callOnzokuJson(
      'POST',
      'api/tagger/queue/search',
      rawApiPath: true,
      jsonBody: {
        'queueId': queueId,
        if (trimmedArtist != null && trimmedArtist.isNotEmpty)
          'artist': trimmedArtist,
        if (trimmedAlbum != null && trimmedAlbum.isNotEmpty)
          'album': trimmedAlbum,
        if (trimmedTitle != null && trimmedTitle.isNotEmpty)
          'title': trimmedTitle,
        if (trimmedQuery != null && trimmedQuery.isNotEmpty)
          'query': trimmedQuery,
        if (trimmedReleaseId != null && trimmedReleaseId.isNotEmpty)
          'releaseId': trimmedReleaseId,
        if (trimmedRecordingId != null && trimmedRecordingId.isNotEmpty)
          'recordingId': trimmedRecordingId,
        'limit': limit,
      },
    );
    final raw = data['candidates'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(TaggerCandidate.fromJson)
        .toList(growable: false);
  }

  /// Attaches a selected MusicBrainz candidate (or Release / Recording MBID)
  /// to an existing tagger queue item (`POST /api/tagger/queue/attach`).
  Future<({TaggerQueueItem item, TaggerCandidate? candidate})>
  attachTaggerCandidate({
    required String queueId,
    String? releaseId,
    String? recordingId,
    TaggerCandidate? candidate,
  }) async {
    final trimmedReleaseId = releaseId?.trim();
    final trimmedRecordingId = recordingId?.trim();

    final data = await _callOnzokuJson(
      'POST',
      'api/tagger/queue/attach',
      rawApiPath: true,
      jsonBody: {
        'queueId': queueId,
        if (trimmedReleaseId != null && trimmedReleaseId.isNotEmpty)
          'releaseId': trimmedReleaseId,
        if (trimmedRecordingId != null && trimmedRecordingId.isNotEmpty)
          'recordingId': trimmedRecordingId,
        if (candidate != null) 'candidate': candidate.toJson(),
      },
    );
    final rawItem = data['item'] as Map<String, dynamic>? ?? data;
    final rawCandidate = data['candidate'];
    return (
      item: TaggerQueueItem.fromJson(rawItem),
      candidate: rawCandidate is Map<String, dynamic>
          ? TaggerCandidate.fromJson(rawCandidate)
          : null,
    );
  }

  /// Enqueues existing library items (songs, an album, or an artist) into the
  /// Beets tagger review queue (`POST /rest/onzoku/tagger/enqueue-library`).
  Future<TaggerEnqueueResult> enqueueLibraryForTagger({
    List<String>? songIds,
    String? albumId,
    String? artistId,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tagger/enqueue-library',
      jsonBody: {
        if (songIds != null && songIds.isNotEmpty) 'songIds': songIds,
        if (albumId != null && albumId.isNotEmpty) 'albumId': albumId,
        if (artistId != null && artistId.isNotEmpty) 'artistId': artistId,
      },
    );
    return TaggerEnqueueResult.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Existing-Library Tag Management (Admin)
  // ---------------------------------------------------------------------------

  /// Fetches full editable tags for a single song (`GET /rest/onzoku/tags/song`).
  Future<EditableSongTags> getSongTags(String songId) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/tags/song',
      params: {'id': songId},
    );
    return EditableSongTags.fromJson(data);
  }

  /// Writes updated tags to a single song (`POST /rest/onzoku/tags/song`).
  /// Only non-null fields are sent in the request body.
  Future<TagUpdateResult> updateSongTags(
    String songId, {
    String? title,
    String? artist,
    String? album,
    String? albumArtist,
    String? genre,
    int? year,
    int? track,
    int? trackTotal,
    int? disc,
    int? discTotal,
    String? comment,
    String? label,
    String? explicitStatus,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tags/song',
      jsonBody: {
        'id': songId,
        'title': ?title,
        'artist': ?artist,
        'album': ?album,
        'albumArtist': ?albumArtist,
        'genre': ?genre,
        'year': ?year,
        'track': ?track,
        'trackTotal': ?trackTotal,
        'disc': ?disc,
        'discTotal': ?discTotal,
        'comment': ?comment,
        'label': ?label,
        'explicitStatus': ?explicitStatus,
      },
    );
    return TagUpdateResult.fromJson(data);
  }

  /// Fetches editable album-level tags (`GET /rest/onzoku/tags/album`).
  Future<EditableAlbumTags> getAlbumTags(String albumId) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/tags/album',
      params: {'id': albumId},
    );
    return EditableAlbumTags.fromJson(data);
  }

  /// Batch-updates album-level tags across all tracks (`POST /rest/onzoku/tags/album`).
  /// Only non-null fields are sent in the request body.
  Future<TagUpdateResult> updateAlbumTags(
    String albumId, {
    String? album,
    String? albumArtist,
    String? artist,
    String? genre,
    int? year,
    String? label,
    String? explicitStatus,
    int? discTotal,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tags/album',
      jsonBody: {
        'id': albumId,
        'album': ?album,
        'albumArtist': ?albumArtist,
        'artist': ?artist,
        'genre': ?genre,
        'year': ?year,
        'label': ?label,
        'explicitStatus': ?explicitStatus,
        'discTotal': ?discTotal,
      },
    );
    return TagUpdateResult.fromJson(data);
  }

  /// Fetches editable artist-level tag metadata (`GET /rest/onzoku/tags/artist`).
  Future<EditableArtistTags> getArtistTags(String artistId) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/tags/artist',
      params: {'id': artistId},
    );
    return EditableArtistTags.fromJson(data);
  }

  /// Renames an artist across matching tracks/albums (`POST /rest/onzoku/tags/artist`).
  Future<TagUpdateResult> renameArtistTags(
    String artistId, {
    required String newName,
    bool updateTrackArtists = true,
    bool updateAlbumArtists = true,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/tags/artist',
      jsonBody: {
        'id': artistId,
        'newName': newName,
        'updateTrackArtists': updateTrackArtists,
        'updateAlbumArtists': updateAlbumArtists,
      },
    );
    return TagUpdateResult.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Automatic Explicit Song Tagger (Admin)
  // ---------------------------------------------------------------------------

  /// Fetches automatic explicit song tagger status and library coverage stats.
  Future<OnzokuExplicitTaggerStatus> getExplicitTaggerStatus({
    int? libraryId,
  }) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/explicit/status',
      params: {if (libraryId != null) 'libraryId': '$libraryId'},
    );
    return OnzokuExplicitTaggerStatus.fromJson(data);
  }

  /// Starts Onzoku's automatic explicit song tagger pass.
  Future<OnzokuExplicitTaggerStatus> startExplicitTagger({
    int? libraryId,
    bool force = false,
    bool writeTags = true,
    int? delayMs,
    int? limit,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/explicit/tagger',
      jsonBody: {
        'action': 'start',
        'libraryId': ?libraryId,
        'force': force,
        'writeTags': writeTags,
        'delayMs': ?delayMs,
        'limit': ?limit,
      },
    );
    return OnzokuExplicitTaggerStatus.fromJson(data);
  }

  /// Cancels an active automatic explicit song tagger run.
  Future<OnzokuExplicitTaggerStatus> cancelExplicitTagger({
    int? libraryId,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/explicit/tagger',
      jsonBody: {
        'action': 'cancel',
        'libraryId': ?libraryId,
      },
    );
    return OnzokuExplicitTaggerStatus.fromJson(data);
  }

  /// Lists tracks filtered by explicit status (`untagged`, `explicit`, or `clean`).
  Future<OnzokuExplicitTrackPage> listExplicitTaggerTracks({
    String status = 'untagged',
    int? libraryId,
    String? query,
    int limit = 100,
    int offset = 0,
  }) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/explicit/tracks',
      params: {
        'status': status,
        if (libraryId != null) 'libraryId': '$libraryId',
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    return OnzokuExplicitTrackPage.fromJson(data);
  }

  /// Manually updates a track's explicit status (`explicit`, `clean`, or `""`)
  /// and returns the refreshed [OnzokuExplicitTaggerStatus].
  Future<OnzokuExplicitTaggerStatus> setTrackExplicitStatus({
    required String trackId,
    required String explicitStatus,
    bool writeTags = true,
    int? libraryId,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/explicit/set',
      jsonBody: {
        'trackId': trackId,
        'explicitStatus': explicitStatus,
        'writeTags': writeTags,
        'libraryId': ?libraryId,
      },
    );
    return OnzokuExplicitTaggerStatus.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Sonic Analyzer (Admin)
  // ---------------------------------------------------------------------------

  OnzokuSonicStatus _parseSonicStatus(Map<String, dynamic> data) {
    final box = data['sonicStatus'] as Map<String, dynamic>? ?? data;
    return OnzokuSonicStatus.fromJson(box);
  }

  /// Fetches Sonic Analyzer status, progress, and library stats.
  Future<OnzokuSonicStatus> getSonicStatus({int? libraryId}) async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/sonic/status',
      params: {if (libraryId != null) 'libraryId': '$libraryId'},
    );
    return _parseSonicStatus(data);
  }

  /// Starts installing the Sonic Analyzer environment on the server.
  Future<OnzokuSonicStatus> installSonicAnalyzer() async {
    final data = await _callOnzokuJson('POST', 'onzoku/sonic/install');
    return _parseSonicStatus(data);
  }

  /// Uninstalls the Sonic Analyzer environment on the server.
  Future<OnzokuSonicStatus> uninstallSonicAnalyzer() async {
    final data = await _callOnzokuJson('POST', 'onzoku/sonic/uninstall');
    return _parseSonicStatus(data);
  }

  /// Updates Sonic Analyzer configuration on the server.
  Future<OnzokuSonicStatus> updateSonicConfig({
    required bool enabled,
    required bool autoAnalyze,
    int? workers,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sonic/config',
      jsonBody: {
        'enabled': enabled,
        'autoAnalyze': autoAnalyze,
        'workers': ?workers,
      },
    );
    return _parseSonicStatus(data);
  }

  /// Starts sonic analysis across the library (or a single [libraryId]).
  Future<OnzokuSonicStatus> startSonicAnalysis({
    bool force = false,
    int? libraryId,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sonic/analyze',
      params: {
        if (force) 'force': 'true',
        if (libraryId != null) 'libraryId': '$libraryId',
      },
    );
    return _parseSonicStatus(data);
  }

  /// Stops an in-progress sonic analysis run.
  Future<OnzokuSonicStatus> stopSonicAnalysis() async {
    final data = await _callOnzokuJson('POST', 'onzoku/sonic/stop');
    return _parseSonicStatus(data);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Shared Listening Sessions
  // ---------------------------------------------------------------------------

  /// Fetches a single track by ID via `/rest/getSong.view`.
  Future<Track> getSong(String id) async {
    final env = await call('getSong', params: {'id': id});
    final box = env['song'] as Map<String, dynamic>?;
    if (box == null) {
      throw SubsonicException(code: 70, message: _l10n.coreCErrSongNotFound);
    }
    return Track.fromJson(box);
  }

  /// Lists active listening sessions owned by or joined by the current user
  /// (`GET /rest/onzoku/sessions`).
  Future<SessionListResponse> listSharedSessions() async {
    final data = await _callOnzokuJson('GET', 'onzoku/sessions');
    return SessionListResponse.fromJson(data);
  }

  /// Creates a new shared listening session (or updates an existing session
  /// owned by this device) via `POST /rest/onzoku/sessions/create`.
  Future<SessionResponse> createSharedSession({
    required String deviceId,
    required String deviceName,
    required String platform,
    String? name,
    List<SessionAudioOutput> audioOutputs = const [],
    String activeOutputId = '',
    List<String>? queue,
    int? currentIndex,
    bool? playing,
    int? positionMs,
    bool? shuffle,
    String? repeatMode,
    double? volume,
    bool? allowOthers,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sessions/create',
      jsonBody: {
        if (name != null && name.isNotEmpty) 'name': name,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'platform': platform,
        'audioOutputs': [for (final o in audioOutputs) o.toJson()],
        if (activeOutputId.isNotEmpty) 'activeOutputId': activeOutputId,
        'queue': ?queue,
        'currentIndex': ?currentIndex,
        'playing': ?playing,
        'positionMs': ?positionMs,
        'shuffle': ?shuffle,
        if (repeatMode != null && repeatMode.isNotEmpty)
          'repeatMode': repeatMode,
        'volume': ?volume,
        'allowOthers': ?allowOthers,
      },
    );
    return SessionResponse.fromJson(data);
  }

  /// Joins an existing listening session by [sessionId] or [joinCode] via
  /// `POST /rest/onzoku/sessions/join`, optionally federating via [remoteServer].
  Future<SessionResponse> joinSharedSession({
    String? sessionId,
    String? joinCode,
    String? remoteServer,
    required String deviceId,
    required String deviceName,
    required String platform,
    List<SessionAudioOutput> audioOutputs = const [],
    String activeOutputId = '',
    double? volume,
    int? rttMs,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sessions/join',
      jsonBody: {
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (joinCode != null && joinCode.isNotEmpty) 'joinCode': joinCode,
        if (remoteServer != null && remoteServer.isNotEmpty)
          'remoteServer': remoteServer,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'platform': platform,
        'audioOutputs': [for (final o in audioOutputs) o.toJson()],
        if (activeOutputId.isNotEmpty) 'activeOutputId': activeOutputId,
        'volume': ?volume,
        if (rttMs != null && rttMs > 0) 'rttMs': rttMs,
      },
    );
    return SessionResponse.fromJson(data);
  }

  /// Leaves a listening session (`POST /rest/onzoku/sessions/leave`).
  Future<SessionLeaveResponse> leaveSharedSession({
    required String sessionId,
    required String deviceId,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sessions/leave',
      jsonBody: {
        'sessionId': sessionId,
        'deviceId': deviceId,
      },
    );
    return SessionLeaveResponse.fromJson(data);
  }

  /// Sends a playback, queue, output, volume, shareability, or heartbeat
  /// command to a shared session (`POST /rest/onzoku/sessions/command`).
  Future<SessionResponse> sendSharedSessionCommand({
    required String sessionId,
    required String command,
    int? positionMs,
    int? index,
    int? fromIndex,
    int? toIndex,
    List<String>? trackIds,
    int? currentIndex,
    bool? playing,
    String? mode,
    bool? shuffle,
    String? repeatMode,
    String? targetDeviceId,
    bool? exclusive,
    bool? active,
    String? audioOutputId,
    double? volume,
    bool? allowOthers,
    bool? showInDiscordRpc,
    String? guestAccess,
    String? deviceId,
    String? deviceName,
    List<SessionAudioOutput>? audioOutputs,
    String? activeOutputId,
    int? rttMs,
  }) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/sessions/command',
      jsonBody: {
        'sessionId': sessionId,
        'command': command,
        'positionMs': ?positionMs,
        'index': ?index,
        'fromIndex': ?fromIndex,
        'toIndex': ?toIndex,
        'trackIds': ?trackIds,
        'currentIndex': ?currentIndex,
        'playing': ?playing,
        if (mode != null && mode.isNotEmpty) 'mode': mode,
        'shuffle': ?shuffle,
        if (repeatMode != null && repeatMode.isNotEmpty)
          'repeatMode': repeatMode,
        if (targetDeviceId != null && targetDeviceId.isNotEmpty)
          'targetDeviceId': targetDeviceId,
        'exclusive': ?exclusive,
        'active': ?active,
        if (audioOutputId != null && audioOutputId.isNotEmpty)
          'audioOutputId': audioOutputId,
        'volume': ?volume,
        'allowOthers': ?allowOthers,
        'showInDiscordRpc': ?showInDiscordRpc,
        if (guestAccess != null && guestAccess.isNotEmpty)
          'guestAccess': guestAccess,
        if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        if (deviceName != null && deviceName.isNotEmpty)
          'deviceName': deviceName,
        if (audioOutputs != null)
          'audioOutputs': [for (final o in audioOutputs) o.toJson()],
        if (activeOutputId != null && activeOutputId.isNotEmpty)
          'activeOutputId': activeOutputId,
        if (rttMs != null && rttMs > 0) 'rttMs': rttMs,
      },
    );
    return SessionResponse.fromJson(data);
  }

  /// Toggles whether a Listen-Along session is advertised in Discord Rich
  /// Presence (`POST /rest/onzoku/sessions/command` with `command: 'setDiscordRpc'`).
  Future<SharedSession> setOnzokuSessionDiscordRpc(
    String sessionId, {
    required bool enabled,
    required String deviceId,
  }) async {
    final resp = await sendSharedSessionCommand(
      sessionId: sessionId,
      command: 'setDiscordRpc',
      showInDiscordRpc: enabled,
      deviceId: deviceId,
    );
    return resp.session;
  }

  /// Builds the authenticated SSE stream URI for `/rest/onzoku/sessions/events`.
  Uri buildSharedSessionEventsUri(String sessionId, {String? deviceId}) {
    final baseUri = _parseBaseUri(server.effectiveBaseUrl, l10n: _l10n);
    return baseUri.replace(
      path: '${baseUri.path}/rest/onzoku/sessions/events',
      queryParameters: buildAuthParams(
        server,
        extra: {
          'sessionId': sessionId,
          if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        },
      ),
    );
  }

  /// Opens the cross-platform SSE event stream for [sessionId].
  Stream<SessionSseEvent> openSharedSessionEvents(
    String sessionId, {
    String? deviceId,
  }) {
    final uri = buildSharedSessionEventsUri(sessionId, deviceId: deviceId);
    return openSessionSseStream(uri);
  }

  // ---------------------------------------------------------------------------
  // Onzoku Live Runtime Server Settings (Admin)
  // ---------------------------------------------------------------------------

  /// Fetches live runtime server settings (`GET /rest/onzoku/settings`).
  Future<OnzokuRuntimeSettings> getOnzokuSettings() async {
    final data = await _callOnzokuJson('GET', 'onzoku/settings');
    final box =
        (data['settings'] ?? data['onzokuSettings']) as Map<String, dynamic>? ??
        data;
    return OnzokuRuntimeSettings.fromJson(box);
  }

  /// Fetches transcoder FFmpeg readiness and disk cache statistics
  /// (`GET /rest/onzoku/transcodeStats`).
  Future<OnzokuTranscodeStats> getTranscodeStats() async {
    final data = await _callOnzokuJson('GET', 'onzoku/transcodeStats');
    return OnzokuTranscodeStats.fromJson(data);
  }

  /// Clears cached transcoded files on the server and returns the removed count
  /// (`POST /rest/onzoku/transcodeClear`).
  Future<int> clearTranscodeCache() async {
    final data = await _callOnzokuJson('POST', 'onzoku/transcodeClear');
    final box =
        (data['onzokuTranscodeClear'] ?? data['transcodeClear'])
            as Map<String, dynamic>? ??
        data;
    final raw = box['removed'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  /// Updates live runtime server settings (`POST /rest/onzoku/settings`).
  Future<OnzokuRuntimeSettings> updateOnzokuSettings(
    OnzokuRuntimeSettings settings,
  ) async {
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/settings',
      jsonBody: settings.toJson(),
    );
    final box =
        (data['settings'] ?? data['onzokuSettings']) as Map<String, dynamic>? ??
        data;
    if (box.containsKey('publicUrl') ||
        box.containsKey('federationEnabled') ||
        box.containsKey('watchEnabled') ||
        box.containsKey('logLevel') ||
        box.containsKey('uploadFolder')) {
      return OnzokuRuntimeSettings.fromJson(box);
    }
    return settings;
  }

  // ---------------------------------------------------------------------------
  // Onzoku TV / Device Pairing
  // ---------------------------------------------------------------------------

  /// Approves a pending TV / device pairing code for the signed-in user
  /// (`POST /rest/onzoku/devicePair/approve`).
  Future<Map<String, dynamic>> approveDevicePair(
    String code, {
    String? deviceName,
  }) {
    final trimmedName = deviceName?.trim();
    return _callOnzokuJson(
      'POST',
      'onzoku/devicePair/approve',
      jsonBody: <String, dynamic>{
        'code': code.trim(),
        if (trimmedName != null && trimmedName.isNotEmpty)
          'deviceName': trimmedName,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Onzoku ListenBrainz-Compatible Scrobble Targets (#O-20)
  // ---------------------------------------------------------------------------

  /// Lists all ListenBrainz-compatible scrobble targets configured for the
  /// signed-in user (`GET /rest/onzoku/integrations/scrobbleTargets`).
  Future<List<ScrobbleTarget>> getScrobbleTargets() async {
    final data = await _callOnzokuJson(
      'GET',
      'onzoku/integrations/scrobbleTargets',
    );
    final raw = data['targets'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ScrobbleTarget.fromJson)
        .toList(growable: false);
  }

  /// Creates (`POST`) or updates (`PUT`) a ListenBrainz-compatible scrobble
  /// target (`POST/PUT /rest/onzoku/integrations/scrobbleTargets[/{id}]`).
  Future<ScrobbleTarget> upsertScrobbleTarget({
    String? id,
    String? name,
    required String baseUrl,
    String? token,
    bool? enabled,
    bool? scrobbleEnabled,
    bool? nowPlayingEnabled,
    bool? loveEnabled,
    bool? verify,
  }) async {
    final trimmedId = id?.trim();
    final isUpdate = trimmedId != null && trimmedId.isNotEmpty;
    final endpoint = isUpdate
        ? 'onzoku/integrations/scrobbleTargets/${Uri.encodeComponent(trimmedId)}'
        : 'onzoku/integrations/scrobbleTargets';
    final body = <String, dynamic>{
      'baseUrl': baseUrl.trim(),
      if (name != null) 'name': name.trim(),
      if (token != null) 'token': token.trim(),
      'enabled': ?enabled,
      'scrobbleEnabled': ?scrobbleEnabled,
      'nowPlayingEnabled': ?nowPlayingEnabled,
      'loveEnabled': ?loveEnabled,
      'verify': ?verify,
    };
    final data = await _callOnzokuJson(
      isUpdate ? 'PUT' : 'POST',
      endpoint,
      jsonBody: body,
    );
    final box = data['target'] as Map<String, dynamic>? ?? data;
    return ScrobbleTarget.fromJson(box);
  }

  /// Deletes a configured ListenBrainz-compatible scrobble target
  /// (`DELETE /rest/onzoku/integrations/scrobbleTargets/{id}`).
  Future<void> deleteScrobbleTarget(String id) async {
    final encodedId = Uri.encodeComponent(id.trim());
    await _callOnzokuJson(
      'DELETE',
      'onzoku/integrations/scrobbleTargets/$encodedId',
    );
  }

  /// Tests connectivity and token validity for a ListenBrainz-compatible
  /// scrobble target (`POST /rest/onzoku/integrations/scrobbleTargets/{id}/test`).
  Future<ScrobbleTargetTestResult> testScrobbleTarget(String id) async {
    final encodedId = Uri.encodeComponent(id.trim());
    final data = await _callOnzokuJson(
      'POST',
      'onzoku/integrations/scrobbleTargets/$encodedId/test',
    );
    return ScrobbleTargetTestResult.fromJson(data);
  }
}

/// A collaborator entry with per-playlist role (`'viewer'` or `'editor'`).
class PlaylistCollaborator {
  const PlaylistCollaborator({
    this.userId = '',
    required this.username,
    this.role = 'viewer',
  });

  final String userId;
  final String username;
  final String role;

  factory PlaylistCollaborator.fromJson(Map<String, dynamic> json) =>
      PlaylistCollaborator(
        userId: json['userId']?.toString() ?? '',
        username: json['username']?.toString() ?? '',
        role: json['role']?.toString() ?? 'viewer',
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (userId.isNotEmpty) 'userId': userId,
    'username': username,
    'role': role,
  };
}

/// Collaborator access summary returned by `/rest/onzokuPlaylistAccess`.
class PlaylistAccessInfo {
  const PlaylistAccessInfo({
    required this.playlistId,
    required this.allowedUsers,
    required this.collaborators,
    required this.role,
  });

  final String playlistId;
  final List<String> allowedUsers;
  final List<PlaylistCollaborator> collaborators;
  final String role;

  factory PlaylistAccessInfo.fromJson(Map<String, dynamic> json) {
    final rawAllowed = json['allowedUser'] as List<dynamic>? ?? const [];
    final rawCollabs = json['collaborators'] as List<dynamic>? ?? const [];
    return PlaylistAccessInfo(
      playlistId: json['playlistId']?.toString() ?? '',
      allowedUsers: rawAllowed.map((e) => e.toString()).toList(growable: false),
      collaborators: rawCollabs
          .whereType<Map<String, dynamic>>()
          .map(PlaylistCollaborator.fromJson)
          .toList(growable: false),
      role: json['role']?.toString() ?? '',
    );
  }
}

/// Result of `POST /rest/onzoku/playlists/patch`, capturing both successful
/// revisions and HTTP `409 Conflict` server state.
class PlaylistPatchResult {
  const PlaylistPatchResult({
    required this.isConflict,
    required this.revision,
    required this.trackCount,
    required this.trackIds,
    this.currentRevision,
    this.currentTrackIds = const [],
  });

  final bool isConflict;
  final String revision;
  final int trackCount;
  final List<String> trackIds;
  final String? currentRevision;
  final List<String> currentTrackIds;
}

/// A ListenBrainz-compatible scrobble target configured on Onzoku.
class ScrobbleTarget {
  const ScrobbleTarget({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.username = '',
    this.hasToken = false,
    this.enabled = true,
    this.scrobbleEnabled = true,
    this.nowPlayingEnabled = true,
    this.loveEnabled = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String username;
  final bool hasToken;
  final bool enabled;
  final bool scrobbleEnabled;
  final bool nowPlayingEnabled;
  final bool loveEnabled;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ScrobbleTarget.fromJson(Map<String, dynamic> json) => ScrobbleTarget(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    baseUrl: json['baseUrl']?.toString() ?? '',
    username: json['username']?.toString() ?? '',
    hasToken: json['hasToken'] == true,
    enabled: json['enabled'] != false,
    scrobbleEnabled: json['scrobbleEnabled'] != false,
    nowPlayingEnabled: json['nowPlayingEnabled'] != false,
    loveEnabled: json['loveEnabled'] != false,
    createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
  );
}

/// Result of testing a ListenBrainz-compatible scrobble target.
class ScrobbleTargetTestResult {
  const ScrobbleTargetTestResult({
    required this.ok,
    this.username = '',
    this.latencyMs = 0,
  });

  final bool ok;
  final String username;
  final int latencyMs;

  factory ScrobbleTargetTestResult.fromJson(Map<String, dynamic> json) {
    final rawLatency = json['latencyMs'];
    return ScrobbleTargetTestResult(
      ok: json['ok'] == true,
      username: json['username']?.toString() ?? '',
      latencyMs: rawLatency is num
          ? rawLatency.toInt()
          : int.tryParse(rawLatency?.toString() ?? '') ?? 0,
    );
  }
}

String _encodeQuery(
  Map<String, String> single,
  Map<String, List<String>> multi,
) {
  final parts = <String>[
    for (final e in single.entries)
      '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
    for (final e in multi.entries)
      for (final v in e.value)
        '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(v)}',
  ];
  return parts.join('&');
}
