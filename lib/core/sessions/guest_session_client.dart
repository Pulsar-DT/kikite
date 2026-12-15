import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import 'session_sse_client.dart';
import 'shared_session_models.dart';

/// Stateless HTTP + SSE client for Onzoku's unauthenticated Temporary Guest
/// Listen-Along endpoints (`/rest/onzoku/sessions/guest/*`).
///
/// Authenticates strictly with a session-scoped `guestToken` (plus `sessionId`,
/// `deviceId`, and `code`) without requiring any saved [ServerConfig] or
/// `AppDatabase` server row.
class GuestSessionClient {
  GuestSessionClient({
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 20),
  }) : _http = httpClient ?? http.Client(),
       _ownsHttp = httpClient == null;

  final http.Client _http;
  final bool _ownsHttp;
  final Duration timeout;

  /// Joins a shareable Onzoku Listen-Along session as a temporary guest via
  /// `POST <serverUrl>/rest/onzoku/sessions/guest/join`.
  Future<GuestSessionJoinResponse> joinGuestSession({
    required String serverUrl,
    required String code,
    required String deviceId,
    required String displayName,
    required String platform,
    List<SessionAudioOutput> audioOutputs = const [],
    String activeOutputId = '',
    double? volume,
    int? rttMs,
    String? guestToken,
  }) async {
    final uri = _buildEndpointUri(serverUrl, 'onzoku/sessions/guest/join');
    final cleanCode = code.trim().toUpperCase();
    final body = <String, dynamic>{
      'code': cleanCode,
      'joinCode': cleanCode,
      'deviceId': deviceId,
      'deviceName': displayName.trim(),
      'platform': platform,
      'audioOutputs': [for (final o in audioOutputs) o.toJson()],
      if (activeOutputId.isNotEmpty) 'activeOutputId': activeOutputId,
      'volume': ?volume,
      if (rttMs != null && rttMs > 0) 'rttMs': rttMs,
      if (guestToken != null && guestToken.isNotEmpty) 'guestToken': guestToken,
    };
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
      if (guestToken != null && guestToken.isNotEmpty)
        'X-Onzoku-Session-Token': guestToken,
    };
    final data = await _postJson(uri, body, headers: headers);
    return GuestSessionJoinResponse.fromJson(data);
  }

  /// Sends a playback, queue, output, volume, or heartbeat command as a guest
  /// via `POST <serverUrl>/rest/onzoku/sessions/guest/command`.
  Future<SessionResponse> sendGuestCommand({
    required GuestSessionCredentials credentials,
    required String deviceId,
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
    String? deviceName,
    List<SessionAudioOutput>? audioOutputs,
    String? activeOutputId,
    int? rttMs,
  }) async {
    final uri = _buildEndpointUri(
      credentials.serverUrl,
      'onzoku/sessions/guest/command',
    );
    final cleanCode = credentials.joinCode.trim().toUpperCase();
    final body = <String, dynamic>{
      'sessionId': credentials.sessionId,
      'deviceId': deviceId,
      'code': cleanCode,
      'joinCode': cleanCode,
      'guestToken': credentials.guestToken,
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
      if (repeatMode != null && repeatMode.isNotEmpty) 'repeatMode': repeatMode,
      if (targetDeviceId != null && targetDeviceId.isNotEmpty)
        'targetDeviceId': targetDeviceId,
      'exclusive': ?exclusive,
      'active': ?active,
      if (audioOutputId != null && audioOutputId.isNotEmpty)
        'audioOutputId': audioOutputId,
      'volume': ?volume,
      if (deviceName != null && deviceName.isNotEmpty) 'deviceName': deviceName,
      if (audioOutputs != null)
        'audioOutputs': [for (final o in audioOutputs) o.toJson()],
      if (activeOutputId != null && activeOutputId.isNotEmpty)
        'activeOutputId': activeOutputId,
      if (rttMs != null && rttMs > 0) 'rttMs': rttMs,
    };
    final data = await _postJson(
      uri,
      body,
      headers: _guestJsonHeaders(credentials.guestToken),
    );
    return SessionResponse.fromJson(data);
  }

  /// Leaves the guest Listen-Along session via
  /// `POST <serverUrl>/rest/onzoku/sessions/guest/leave`.
  Future<SessionLeaveResponse> leaveGuestSession({
    required GuestSessionCredentials credentials,
    required String deviceId,
  }) async {
    final uri = _buildEndpointUri(
      credentials.serverUrl,
      'onzoku/sessions/guest/leave',
    );
    final cleanCode = credentials.joinCode.trim().toUpperCase();
    final body = <String, dynamic>{
      'sessionId': credentials.sessionId,
      'deviceId': deviceId,
      'code': cleanCode,
      'joinCode': cleanCode,
      'guestToken': credentials.guestToken,
    };
    final data = await _postJson(
      uri,
      body,
      headers: _guestJsonHeaders(credentials.guestToken),
    );
    return SessionLeaveResponse.fromJson(data);
  }

  /// Resolves track metadata for [trackId] via
  /// `GET <serverUrl>/rest/onzoku/sessions/guest/track`.
  ///
  /// Rewrites `coverArt` to the guest-authenticated `/guest/coverArt` URL so
  /// all Kikite artwork widgets render cover art without a saved server.
  Future<Track> getGuestTrack({
    required GuestSessionCredentials credentials,
    required String trackId,
  }) async {
    final uri = buildGuestSessionTrackUri(
      credentials.serverUrl,
      sessionId: credentials.sessionId,
      code: credentials.joinCode,
      trackId: trackId,
      guestToken: credentials.guestToken,
    );
    if (uri == null) {
      throw const SubsonicException(
        code: 0,
        message: 'Invalid guest track request',
      );
    }
    final data = await _getJson(
      uri,
      headers: _guestGetHeaders(credentials.guestToken),
    );
    final rawTrack = data['track'];
    if (rawTrack is! Map<String, dynamic>) {
      throw const SubsonicException(
        code: 70,
        message: 'Track not found in guest session',
      );
    }
    final parsed = Track.fromJson(rawTrack);
    final guestCoverUri = buildGuestSessionCoverArtUri(
      credentials.serverUrl,
      sessionId: credentials.sessionId,
      code: credentials.joinCode,
      trackId: parsed.id.isNotEmpty ? parsed.id : trackId,
      guestToken: credentials.guestToken,
    );
    if (guestCoverUri == null) return parsed;
    return parsed.copyWith(coverArt: guestCoverUri.toString());
  }

  /// Fetches structured lyrics for [trackId] via
  /// `GET <serverUrl>/rest/onzoku/sessions/guest/lyrics`.
  Future<List<StructuredLyrics>> getGuestLyrics({
    required GuestSessionCredentials credentials,
    required String trackId,
    bool enhanced = true,
  }) async {
    final uri = buildGuestSessionLyricsUri(
      credentials.serverUrl,
      sessionId: credentials.sessionId,
      code: credentials.joinCode,
      trackId: trackId,
      guestToken: credentials.guestToken,
      enhanced: enhanced,
    );
    if (uri == null) return const [];
    final data = await _getJson(
      uri,
      headers: _guestGetHeaders(credentials.guestToken),
    );
    final rawList = data['structuredLyrics'];
    if (rawList is! List) return const [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(StructuredLyrics.fromJson)
        .toList(growable: false);
  }

  /// Opens the guest SSE stream at
  /// `GET <serverUrl>/rest/onzoku/sessions/guest/events`.
  Stream<SessionSseEvent> openGuestEvents({
    required GuestSessionCredentials credentials,
    required String deviceId,
  }) {
    final uri = buildGuestSessionEventsUri(
      credentials.serverUrl,
      sessionId: credentials.sessionId,
      deviceId: deviceId,
      code: credentials.joinCode,
      guestToken: credentials.guestToken,
    );
    if (uri == null) {
      return Stream<SessionSseEvent>.error(
        const SubsonicException(code: 0, message: 'Invalid guest events URI'),
      );
    }
    return openSessionSseStream(
      uri,
      httpClient: _ownsHttp ? null : _http,
      headers: {'X-Onzoku-Session-Token': credentials.guestToken},
    );
  }

  void close() {
    if (_ownsHttp) {
      _http.close();
    }
  }

  static Map<String, String> _guestJsonHeaders(String guestToken) => {
    'Content-Type': 'application/json; charset=utf-8',
    'Accept': 'application/json',
    'X-Onzoku-Session-Token': guestToken,
  };

  static Map<String, String> _guestGetHeaders(String guestToken) => {
    'Accept': 'application/json',
    'X-Onzoku-Session-Token': guestToken,
  };

  static Uri _buildEndpointUri(String serverUrl, String subPath) {
    final normalized = normalizeServerUrl(serverUrl);
    final baseUri = Uri.tryParse(normalized);
    if (baseUri == null ||
        (baseUri.scheme != 'http' && baseUri.scheme != 'https') ||
        baseUri.host.isEmpty) {
      throw const SubsonicException(code: 0, message: 'Invalid server URL');
    }
    return baseUri.replace(path: '${baseUri.path}/rest/$subPath');
  }

  Future<Map<String, dynamic>> _getJson(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    final resp = await _http.get(uri, headers: headers).timeout(timeout);
    return _decodeJsonResponse(resp);
  }

  Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, dynamic> body, {
    required Map<String, String> headers,
  }) async {
    final resp = await _http
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(timeout);
    return _decodeJsonResponse(resp);
  }

  Map<String, dynamic> _decodeJsonResponse(http.Response resp) {
    Map<String, dynamic>? decoded;
    if (resp.bodyBytes.isNotEmpty) {
      try {
        final raw = jsonDecode(utf8.decode(resp.bodyBytes));
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } on FormatException {
        decoded = null;
      }
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final errCode = (decoded?['code'] is num)
          ? (decoded!['code'] as num).toInt()
          : resp.statusCode;
      final errMsg = (decoded?['error'] ?? decoded?['message'])
              ?.toString()
              .trim() ??
          'HTTP ${resp.statusCode}';
      throw SubsonicException(code: errCode, message: errMsg);
    }
    if (decoded == null) {
      throw SubsonicException(
        code: resp.statusCode,
        message: 'Unexpected non-JSON response from guest session endpoint',
      );
    }
    if (decoded['ok'] == false) {
      final errCode = (decoded['code'] is num)
          ? (decoded['code'] as num).toInt()
          : 0;
      final errMsg =
          (decoded['error'] ?? 'Guest session request failed').toString();
      throw SubsonicException(code: errCode, message: errMsg);
    }
    return decoded;
  }
}
