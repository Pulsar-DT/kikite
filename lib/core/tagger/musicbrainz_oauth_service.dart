import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Locale;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../l10n/l10n.dart';
import '../persistence/secure_credential_store.dart';
import 'musicbrainz_tagger_listener.dart';

/// Optional compile-time MusicBrainz / MetaBrainz OAuth2 Client ID for official
/// Kikite builds (registered at https://metabrainz.org/profile/applications).
const String kDefaultMusicBrainzOAuthClientId = String.fromEnvironment(
  'KIKITE_MB_OAUTH_CLIENT_ID',
);

/// Optional compile-time MetaBrainz OAuth2 Client Secret (omit for public PKCE
/// installed clients).
const String kDefaultMusicBrainzOAuthClientSecret = String.fromEnvironment(
  'KIKITE_MB_OAUTH_CLIENT_SECRET',
);

/// Official MetaBrainz OAuth2 scopes requested by Picard (`picard/const/__init__.py`).
const String kMusicBrainzOAuthScopes =
    'profile '
    'musicbrainz:tag '
    'musicbrainz:rating '
    'musicbrainz:collection '
    'musicbrainz:submit_isrc '
    'musicbrainz:submit_barcode';

const String kMetaBrainzApplicationsUrl =
    'https://metabrainz.org/profile/applications';

const String _kStorageKey = 'musicbrainz_oauth_v1';

/// Encodes [bytes] as unpadded Base64url per RFC 7636 Appendix A.
String base64UrlEncodeNoPadding(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

/// Generates a 32-byte cryptographically random PKCE code verifier (RFC 7636).
String createPkceCodeVerifier([Random? rng]) {
  final random = rng ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));
  return base64UrlEncodeNoPadding(bytes);
}

/// Computes the `S256` PKCE code challenge for [codeVerifier] (RFC 7636).
String computePkceCodeChallenge(String codeVerifier) {
  final digest = sha256.convert(ascii.encode(codeVerifier));
  return base64UrlEncodeNoPadding(digest.bytes);
}

/// Generates a random CSRF `state` token for OAuth2 authorization requests.
String createOAuthState([Random? rng]) {
  final random = rng ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  return base64UrlEncodeNoPadding(bytes);
}

@immutable
class MusicBrainzOAuthState {
  const MusicBrainzOAuthState({
    this.loaded = false,
    this.username = '',
    this.hasRefreshToken = false,
    this.scopes = '',
    this.customClientId = '',
    this.customClientSecret = '',
    this.defaultClientId = kDefaultMusicBrainzOAuthClientId,
    this.defaultClientSecret = kDefaultMusicBrainzOAuthClientSecret,
    this.isLoggingIn = false,
    this.isLoggingOut = false,
    this.lastError,
  });

  final bool loaded;
  final String username;
  final bool hasRefreshToken;
  final String scopes;
  final String customClientId;
  final String customClientSecret;
  final String defaultClientId;
  final String defaultClientSecret;
  final bool isLoggingIn;
  final bool isLoggingOut;
  final String? lastError;

  String get effectiveClientId =>
      customClientId.trim().isNotEmpty ? customClientId.trim() : defaultClientId.trim();

  String get effectiveClientSecret {
    if (customClientId.trim().isNotEmpty) {
      return customClientSecret.trim();
    }
    return customClientSecret.trim().isNotEmpty
        ? customClientSecret.trim()
        : defaultClientSecret.trim();
  }

  bool get hasClientId => effectiveClientId.isNotEmpty;
  bool get hasBuiltInClientId => defaultClientId.trim().isNotEmpty;
  bool get isAuthorized => hasRefreshToken && scopes.isNotEmpty;
  bool get isLoggedIn => isAuthorized && username.isNotEmpty;

  MusicBrainzOAuthState copyWith({
    bool? loaded,
    String? username,
    bool? hasRefreshToken,
    String? scopes,
    String? customClientId,
    String? customClientSecret,
    bool? isLoggingIn,
    bool? isLoggingOut,
    String? lastError,
    bool clearError = false,
  }) {
    return MusicBrainzOAuthState(
      loaded: loaded ?? this.loaded,
      username: username ?? this.username,
      hasRefreshToken: hasRefreshToken ?? this.hasRefreshToken,
      scopes: scopes ?? this.scopes,
      customClientId: customClientId ?? this.customClientId,
      customClientSecret: customClientSecret ?? this.customClientSecret,
      defaultClientId: defaultClientId,
      defaultClientSecret: defaultClientSecret,
      isLoggingIn: isLoggingIn ?? this.isLoggingIn,
      isLoggingOut: isLoggingOut ?? this.isLoggingOut,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class _PendingAuthorization {
  const _PendingAuthorization({
    required this.state,
    required this.codeVerifier,
    required this.redirectUri,
    required this.scopes,
  });

  final String state;
  final String codeVerifier;
  final String redirectUri;
  final String scopes;
}

class MusicBrainzOAuthException implements Exception {
  const MusicBrainzOAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Picard-compatible MetaBrainz / MusicBrainz OAuth2 PKCE client.
///
/// Mirrors `picard/oauth.py`, `picard/mblogin.py`, and `picard/oauth_redirect.py`:
/// - Uses MetaBrainz OAuth2 (`https://metabrainz.org/oauth2/*`)
/// - Authorization Code Flow with PKCE (`S256`), CSRF `state`, and `access_type=offline`
/// - Loopback HTTP redirect (`http://127.0.0.1:<port>/auth`) via the active
///   [MusicBrainzTaggerListener] or a short-lived ephemeral loopback receiver
/// - Automatic access-token refresh with single-use refresh-token rotation
/// - Secure persistence via [SecureCredentialStore]
class MusicBrainzOAuthService {
  MusicBrainzOAuthService({
    required SecureCredentialStore credentialStore,
    http.Client? httpClient,
    this.oauthHost = 'metabrainz.org',
    this.oauthScheme = 'https',
    this.oauthPort,
    this.scopes = kMusicBrainzOAuthScopes,
    this.userAgent = 'Kikite/1.0 (https://github.com/Pulsar-DT/kikite)',
    String defaultClientId = kDefaultMusicBrainzOAuthClientId,
    String defaultClientSecret = kDefaultMusicBrainzOAuthClientSecret,
    Future<MusicBrainzOAuthCallbackReceiver?> Function()?
    ephemeralReceiverFactory,
    DateTime Function()? now,
    AppLocalizations? l10n,
    AppLocalizations Function()? l10nProvider,
  }) : _credentialStore = credentialStore, // ignore: prefer_initializing_formals
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _ephemeralReceiverFactory =
           ephemeralReceiverFactory ?? startEphemeralMusicBrainzOAuthReceiver,
       _now = now ?? DateTime.now,
       // ignore: prefer_initializing_formals
       _l10n = l10n,
       // ignore: prefer_initializing_formals
       _l10nProvider = l10nProvider,
       _state = MusicBrainzOAuthState(
         defaultClientId: defaultClientId,
         defaultClientSecret: defaultClientSecret,
       );

  static AppLocalizations _defaultL10n() =>
      lookupAppLocalizations(const Locale('en'));

  final SecureCredentialStore _credentialStore;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final String oauthHost;
  final String oauthScheme;
  final int? oauthPort;
  final String scopes;
  final String userAgent;
  final Future<MusicBrainzOAuthCallbackReceiver?> Function()
  _ephemeralReceiverFactory;
  final DateTime Function() _now;
  final AppLocalizations? _l10n;
  final AppLocalizations Function()? _l10nProvider;
  String? _localeCode;

  /// Updates the active locale code used for user-facing OAuth errors when no
  /// explicit `l10n` or `l10nProvider` is supplied.
  void setLocaleCode(String? localeCode) {
    _localeCode = localeCode;
  }

  AppLocalizations _resolveL10n([AppLocalizations? override]) {
    if (override != null) return override;
    final provider = _l10nProvider;
    if (provider != null) return provider();
    if (_l10n != null) return _l10n;
    final parsed = parseAppLocaleCode(_localeCode);
    if (parsed != null) return lookupAppLocalizations(parsed);
    return _defaultL10n();
  }

  final StreamController<MusicBrainzOAuthState> _stateController =
      StreamController<MusicBrainzOAuthState>.broadcast();

  MusicBrainzOAuthState _state;
  String _refreshToken = '';
  String _accessToken = '';
  int _accessTokenExpiresAtMs = 0;

  MusicBrainzOAuthCallbackReceiver? _activeEphemeralReceiver;
  // Cancelled in _cleanupPendingLoginResources / dispose.
  // ignore: cancel_subscriptions
  StreamSubscription<MusicBrainzOAuthRedirect>? _activeListenerSub;
  Completer<MusicBrainzOAuthRedirect>? _activeRedirectCompleter;
  Future<String?>? _inFlightRefresh;
  bool _disposed = false;

  MusicBrainzOAuthState get state => _state;
  Stream<MusicBrainzOAuthState> get stateStream => _stateController.stream;

  Uri _endpointUri(String path, [Map<String, String>? queryParameters]) => Uri(
    scheme: oauthScheme,
    host: oauthHost,
    port: oauthPort,
    path: path,
    queryParameters: queryParameters,
  );

  void _emit(MusicBrainzOAuthState next) {
    _state = next;
    if (!_disposed && !_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  /// Loads persisted OAuth credentials/tokens from [SecureCredentialStore].
  Future<MusicBrainzOAuthState> load() async {
    try {
      final raw = await _credentialStore.read(_kStorageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _refreshToken = (decoded['refreshToken'] as String? ?? '').trim();
          _accessToken = (decoded['accessToken'] as String? ?? '').trim();
          _accessTokenExpiresAtMs =
              (decoded['accessTokenExpiresAtMs'] as num?)?.toInt() ?? 0;
          final storedScopes = (decoded['scopes'] as String? ?? '').trim();
          final username = (decoded['username'] as String? ?? '').trim();
          final customClientId =
              (decoded['customClientId'] as String? ?? '').trim();
          final customClientSecret =
              (decoded['customClientSecret'] as String? ?? '').trim();
          _emit(
            _state.copyWith(
              loaded: true,
              username: username,
              hasRefreshToken: _refreshToken.isNotEmpty,
              scopes: storedScopes,
              customClientId: customClientId,
              customClientSecret: customClientSecret,
              clearError: true,
            ),
          );
          return _state;
        }
      }
    } catch (_) {
      // Ignore corrupt persisted blob and start signed out.
    }
    _emit(_state.copyWith(loaded: true, clearError: true));
    return _state;
  }

  Future<void> _persist() async {
    final payload = <String, dynamic>{
      'refreshToken': _refreshToken,
      'accessToken': _accessToken,
      'accessTokenExpiresAtMs': _accessTokenExpiresAtMs,
      'scopes': _state.scopes,
      'username': _state.username,
      'customClientId': _state.customClientId,
      'customClientSecret': _state.customClientSecret,
    };
    await _credentialStore.write(_kStorageKey, jsonEncode(payload));
  }

  /// Saves a user-configured MetaBrainz OAuth2 Client ID (and optional secret).
  Future<void> saveCustomClientCredentials({
    required String clientId,
    String clientSecret = '',
  }) async {
    _emit(
      _state.copyWith(
        customClientId: clientId.trim(),
        customClientSecret: clientSecret.trim(),
        clearError: true,
      ),
    );
    await _persist();
  }

  /// Builds a PKCE `S256` authorization URL and returns both the URL and its
  /// pending state for verification.
  ({Uri authorizationUri, String state, String codeVerifier})
  createAuthorizationRequest({
    required String redirectUri,
    String? scopesOverride,
    AppLocalizations? l10n,
  }) {
    final loc = _resolveL10n(l10n);
    final clientId = _state.effectiveClientId;
    if (clientId.isEmpty) {
      throw MusicBrainzOAuthException(loc.coreBMbOAuthErrConfigureClientId);
    }
    final codeVerifier = createPkceCodeVerifier();
    final stateToken = createOAuthState();
    final effectiveScopes = (scopesOverride?.trim().isNotEmpty == true)
        ? scopesOverride!.trim()
        : scopes;
    final uri = _endpointUri('/oauth2/authorize', <String, String>{
      'response_type': 'code',
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'code_challenge_method': 'S256',
      'code_challenge': computePkceCodeChallenge(codeVerifier),
      'scope': effectiveScopes,
      'access_type': 'offline',
      'state': stateToken,
    });
    return (
      authorizationUri: uri,
      state: stateToken,
      codeVerifier: codeVerifier,
    );
  }

  /// Runs the full Picard-style browser OAuth2 login flow:
  /// 1. Uses [activeListener] (`http://127.0.0.1:<port>/auth`) if running, else
  ///    starts an ephemeral loopback HTTP receiver (`http://127.0.0.1:<port>/auth`).
  /// 2. Opens the MetaBrainz authorization URL in the user's browser.
  /// 3. Exchanges the returned authorization code + PKCE verifier for tokens.
  /// 4. Fetches the MusicBrainz username from `/oauth2/userinfo`.
  Future<MusicBrainzOAuthState> login({
    required Future<bool> Function(Uri uri) launchUri,
    MusicBrainzTaggerListener? activeListener,
    Duration timeout = const Duration(minutes: 3),
    AppLocalizations? l10n,
  }) async {
    final loc = _resolveL10n(l10n);
    if (!_state.loaded) {
      await load();
    }
    if (!_state.hasClientId) {
      final msg = loc.coreBMbOAuthErrNoClientId;
      _emit(_state.copyWith(lastError: msg));
      throw MusicBrainzOAuthException(msg);
    }

    await cancelPendingLogin(l10n: loc);
    _emit(_state.copyWith(isLoggingIn: true, clearError: true));

    try {
      String redirectUri;
      Future<MusicBrainzOAuthRedirect> redirectFuture;

      if (activeListener != null &&
          activeListener.isRunning &&
          activeListener.boundPort != null) {
        redirectUri = 'http://127.0.0.1:${activeListener.boundPort}/auth';
        final completer = Completer<MusicBrainzOAuthRedirect>();
        _activeRedirectCompleter = completer;
        redirectFuture = completer.future.timeout(timeout);
      } else {
        final receiver = await _ephemeralReceiverFactory();
        if (receiver == null) {
          throw MusicBrainzOAuthException(loc.coreBMbOAuthErrLoopbackListener);
        }
        _activeEphemeralReceiver = receiver;
        redirectUri = receiver.redirectUri.toString();
        redirectFuture = receiver.waitForRedirect(timeout: timeout);
      }

      final authReq = createAuthorizationRequest(
        redirectUri: redirectUri,
        l10n: loc,
      );
      final pending = _PendingAuthorization(
        state: authReq.state,
        codeVerifier: authReq.codeVerifier,
        redirectUri: redirectUri,
        scopes: scopes,
      );

      if (_activeRedirectCompleter != null && activeListener != null) {
        _activeListenerSub = activeListener.oauthRedirects.listen((redirect) {
          if (redirect.state == pending.state &&
              _activeRedirectCompleter != null &&
              !_activeRedirectCompleter!.isCompleted) {
            _activeRedirectCompleter!.complete(redirect);
          }
        });
      }

      final opened = await launchUri(authReq.authorizationUri);
      if (!opened) {
        throw MusicBrainzOAuthException(loc.coreBMbOAuthErrOpenBrowser);
      }

      final redirect = await redirectFuture;
      if (redirect.state != pending.state) {
        throw MusicBrainzOAuthException(loc.coreBMbOAuthErrStateMismatch);
      }
      if (redirect.hasError) {
        final desc = redirect.errorDescription.isNotEmpty
            ? redirect.errorDescription
            : redirect.error;
        throw MusicBrainzOAuthException(loc.coreBMbOAuthErrRejected(desc));
      }
      if (!redirect.hasCode) {
        throw MusicBrainzOAuthException(loc.coreBMbOAuthErrNoCode);
      }

      await _exchangeAuthorizationCode(redirect.code, pending, loc);
      final username = await _fetchUsername(loc);
      _emit(
        _state.copyWith(
          loaded: true,
          username: username,
          hasRefreshToken: _refreshToken.isNotEmpty,
          scopes: pending.scopes,
          isLoggingIn: false,
          clearError: true,
        ),
      );
      await _persist();
      return _state;
    } on TimeoutException {
      final msg = loc.coreBMbOAuthErrTimedOut;
      _emit(_state.copyWith(isLoggingIn: false, lastError: msg));
      throw MusicBrainzOAuthException(msg);
    } on MusicBrainzOAuthException catch (e) {
      _emit(_state.copyWith(isLoggingIn: false, lastError: e.message));
      rethrow;
    } catch (e) {
      final msg = '$e';
      _emit(_state.copyWith(isLoggingIn: false, lastError: msg));
      throw MusicBrainzOAuthException(msg);
    } finally {
      await _cleanupPendingLoginResources();
    }
  }

  Future<void> _cleanupPendingLoginResources() async {
    final sub = _activeListenerSub;
    _activeListenerSub = null;
    if (sub != null) {
      await sub.cancel();
    }
    _activeRedirectCompleter = null;
    final receiver = _activeEphemeralReceiver;
    _activeEphemeralReceiver = null;
    if (receiver != null) {
      await receiver.close();
    }
  }

  /// Cancels any in-progress browser login attempt cleanly.
  Future<void> cancelPendingLogin({AppLocalizations? l10n}) async {
    final loc = _resolveL10n(l10n);
    final completer = _activeRedirectCompleter;
    _activeRedirectCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        MusicBrainzOAuthException(loc.coreBMbOAuthErrCancelled),
      );
    }
    await _cleanupPendingLoginResources();
    if (_state.isLoggingIn) {
      _emit(_state.copyWith(isLoggingIn: false));
    }
  }

  Map<String, String> _withClientParams(Map<String, String> params) {
    final out = Map<String, String>.from(params);
    out['client_id'] = _state.effectiveClientId;
    if (_state.effectiveClientSecret.isNotEmpty) {
      out['client_secret'] = _state.effectiveClientSecret;
    }
    return out;
  }

  Future<void> _exchangeAuthorizationCode(
    String code,
    _PendingAuthorization pending,
    AppLocalizations loc,
  ) async {
    final resp = await _httpClient.post(
      _endpointUri('/oauth2/token'),
      headers: <String, String>{
        'Content-Type': 'application/x-www-form-urlencoded',
        'Accept': 'application/json',
        'User-Agent': userAgent,
      },
      body: _withClientParams(<String, String>{
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': pending.redirectUri,
        'code_verifier': pending.codeVerifier,
      }),
    );

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw MusicBrainzOAuthException(
        _extractOAuthError(resp, loc.coreBMbOAuthErrTokenExchangeFailed, loc),
      );
    }

    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw MusicBrainzOAuthException(loc.coreBMbOAuthErrUnexpectedTokenResp);
    }
    final accessToken = (decoded['access_token'] as String? ?? '').trim();
    final refreshToken = (decoded['refresh_token'] as String? ?? '').trim();
    final expiresIn = (decoded['expires_in'] as num?)?.toInt() ?? 3600;
    if (accessToken.isEmpty || refreshToken.isEmpty) {
      throw MusicBrainzOAuthException(loc.coreBMbOAuthErrMissingTokens);
    }
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _accessTokenExpiresAtMs = _now()
        .add(Duration(seconds: max(0, expiresIn - 60)))
        .millisecondsSinceEpoch;
  }

  Future<String> _fetchUsername(AppLocalizations loc) async {
    if (_accessToken.isEmpty) {
      throw MusicBrainzOAuthException(loc.coreBMbOAuthErrMissingAccessToken);
    }
    final resp = await _httpClient.get(
      _endpointUri('/oauth2/userinfo'),
      headers: <String, String>{
        'Authorization': 'Bearer $_accessToken',
        'Accept': 'application/json',
        'User-Agent': userAgent,
      },
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw MusicBrainzOAuthException(
        _extractOAuthError(resp, loc.coreBMbOAuthErrFetchProfileFailed, loc),
      );
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw MusicBrainzOAuthException(
        loc.coreBMbOAuthErrUnexpectedUserinfoResp,
      );
    }
    // Match Picard (`picard/oauth.py`): `data.get('username', data['sub'])`.
    final username = (decoded['username'] as String? ?? '').trim().isNotEmpty
        ? (decoded['username'] as String).trim()
        : (decoded['sub'] as String? ?? '').trim();
    if (username.isEmpty) {
      throw MusicBrainzOAuthException(loc.coreBMbOAuthErrMissingUsername);
    }
    return username;
  }

  /// Returns a valid Bearer access token, refreshing automatically (and
  /// persisting rotated single-use refresh tokens) when expired.
  Future<String?> getValidAccessToken() async {
    if (!_state.loaded) {
      await load();
    }
    if (_refreshToken.isEmpty || !_state.hasClientId) return null;
    if (_accessToken.isNotEmpty &&
        _now().millisecondsSinceEpoch < _accessTokenExpiresAtMs) {
      return _accessToken;
    }
    final existing = _inFlightRefresh;
    if (existing != null) return existing;

    final future = _refreshAccessToken();
    _inFlightRefresh = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightRefresh, future)) {
        _inFlightRefresh = null;
      }
    }
  }

  Future<String?> _refreshAccessToken() async {
    final resp = await _httpClient.post(
      _endpointUri('/oauth2/token'),
      headers: <String, String>{
        'Content-Type': 'application/x-www-form-urlencoded',
        'Accept': 'application/json',
        'User-Agent': userAgent,
      },
      body: _withClientParams(<String, String>{
        'grant_type': 'refresh_token',
        'refresh_token': _refreshToken,
      }),
    );

    if (resp.statusCode == 400 || resp.statusCode == 401) {
      // Refresh token revoked or expired — forget local grant cleanly.
      await _clearTokensLocally();
      return null;
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return null;
    }

    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) return null;
    final newAccess = (decoded['access_token'] as String? ?? '').trim();
    if (newAccess.isEmpty) return null;
    final expiresIn = (decoded['expires_in'] as num?)?.toInt() ?? 3600;
    final rotatedRefresh = (decoded['refresh_token'] as String? ?? '').trim();
    if (rotatedRefresh.isNotEmpty && rotatedRefresh != _refreshToken) {
      _refreshToken = rotatedRefresh;
    }
    _accessToken = newAccess;
    _accessTokenExpiresAtMs = _now()
        .add(Duration(seconds: max(0, expiresIn - 60)))
        .millisecondsSinceEpoch;
    await _persist();
    return _accessToken;
  }

  /// Logs out by revoking the refresh token grant on MetaBrainz (matching
  /// Picard's `revoke_tokens`) and clearing local tokens.
  Future<void> logout({
    bool forceLocalOnError = false,
    AppLocalizations? l10n,
  }) async {
    final loc = _resolveL10n(l10n);
    _emit(_state.copyWith(isLoggingOut: true, clearError: true));
    try {
      if (_refreshToken.isNotEmpty && _state.hasClientId) {
        final resp = await _httpClient.post(
          _endpointUri('/oauth2/revoke'),
          headers: <String, String>{
            'Content-Type': 'application/x-www-form-urlencoded',
            'User-Agent': userAgent,
          },
          body: _withClientParams(<String, String>{'token': _refreshToken}),
        );
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          final msg = _extractOAuthError(
            resp,
            loc.coreBMbOAuthErrRevokeFailed,
            loc,
          );
          if (!forceLocalOnError) {
            _emit(_state.copyWith(isLoggingOut: false, lastError: msg));
            throw MusicBrainzOAuthException(msg);
          }
        }
      }
      await _clearTokensLocally();
    } finally {
      if (_state.isLoggingOut) {
        _emit(_state.copyWith(isLoggingOut: false));
      }
    }
  }

  Future<void> _clearTokensLocally() async {
    _refreshToken = '';
    _accessToken = '';
    _accessTokenExpiresAtMs = 0;
    _emit(
      _state.copyWith(
        username: '',
        hasRefreshToken: false,
        scopes: '',
        isLoggingOut: false,
        clearError: true,
      ),
    );
    await _persist();
  }

  String _extractOAuthError(
    http.Response resp,
    String fallback,
    AppLocalizations loc,
  ) {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) {
        final desc = (decoded['error_description'] as String? ?? '').trim();
        if (desc.isNotEmpty) return desc;
        final err = (decoded['error'] as String? ?? '').trim();
        if (err.isNotEmpty) return err;
      }
    } catch (_) {}
    return loc.coreBMbOAuthErrHttpStatus(fallback, resp.statusCode);
  }

  Future<void> dispose() async {
    _disposed = true;
    await _cleanupPendingLoginResources();
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    if (!_stateController.isClosed) {
      await _stateController.close();
    }
  }
}
