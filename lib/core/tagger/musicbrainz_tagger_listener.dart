import 'package:flutter/foundation.dart';

import 'musicbrainz_tagger_listener_web.dart'
    if (dart.library.io) 'musicbrainz_tagger_listener_io.dart'
    as impl;

enum MusicBrainzTaggerEventKind { release, recording }

@immutable
class MusicBrainzTaggerEvent {
  const MusicBrainzTaggerEvent({
    required this.kind,
    required this.id,
    required this.receivedAt,
  });

  final MusicBrainzTaggerEventKind kind;
  final String id;
  final DateTime receivedAt;

  String get kindLabel =>
      kind == MusicBrainzTaggerEventKind.release ? 'Release' : 'Recording';
}

/// Parsed OAuth2 loopback callback payload received at `/auth` (matching
/// Picard's `picard/oauth_redirect.py`).
@immutable
class MusicBrainzOAuthRedirect {
  const MusicBrainzOAuthRedirect({
    required this.state,
    this.code = '',
    this.error = '',
    this.errorDescription = '',
  });

  final String state;
  final String code;
  final String error;
  final String errorDescription;

  bool get hasCode => code.isNotEmpty;
  bool get hasError => error.isNotEmpty;
}

final RegExp _mbCallbackUuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Parses a Picard-compatible MusicBrainz browser integration callback URI:
/// - `/openalbum?id=<release-uuid>`
/// - `/openrelease?id=<release-uuid>`
/// - `/opennat?id=<recording-uuid>`
/// - `/openrecording?id=<recording-uuid>`
///
/// Returns `null` for unrecognized paths or missing/invalid UUIDs.
({MusicBrainzTaggerEventKind kind, String id})?
parseMusicBrainzTaggerCallbackUri(Uri uri) {
  final rawPath = uri.path.trim().toLowerCase();
  final normalizedPath = rawPath.endsWith('/') && rawPath.length > 1
      ? rawPath.substring(0, rawPath.length - 1)
      : rawPath;

  final MusicBrainzTaggerEventKind? kind = switch (normalizedPath) {
    '/openalbum' || '/openrelease' => MusicBrainzTaggerEventKind.release,
    '/opennat' || '/openrecording' => MusicBrainzTaggerEventKind.recording,
    _ => null,
  };
  if (kind == null) return null;

  final rawId = (uri.queryParameters['id'] ?? '').trim();
  if (!_mbCallbackUuidPattern.hasMatch(rawId)) return null;

  return (kind: kind, id: rawId.toLowerCase());
}

/// Parses an OAuth2 loopback redirect URI (`/auth?state=...&code=...` or
/// `/auth?state=...&error=...`), matching Picard's `parse_login_redirect`.
MusicBrainzOAuthRedirect? parseMusicBrainzOAuthRedirectUri(Uri uri) {
  final rawPath = uri.path.trim().toLowerCase();
  final normalizedPath = rawPath.endsWith('/') && rawPath.length > 1
      ? rawPath.substring(0, rawPath.length - 1)
      : rawPath;
  if (normalizedPath != '/auth') return null;

  final state = (uri.queryParameters['state'] ?? '').trim();
  final code = (uri.queryParameters['code'] ?? '').trim();
  final error = (uri.queryParameters['error'] ?? '').trim();
  final errorDescription =
      (uri.queryParameters['error_description'] ?? '').trim();
  if (state.isEmpty || (code.isEmpty && error.isEmpty)) return null;
  return MusicBrainzOAuthRedirect(
    state: state,
    code: code,
    error: error,
    errorDescription: errorDescription,
  );
}

/// Ephemeral loopback HTTP receiver used during MusicBrainz OAuth2 login when
/// the persistent MusicBrainz browser integration listener is not running.
abstract class MusicBrainzOAuthCallbackReceiver {
  Uri get redirectUri;

  Future<MusicBrainzOAuthRedirect> waitForRedirect({
    Duration timeout = const Duration(minutes: 3),
  });

  Future<void> close();
}

/// Picard-compatible loopback HTTP listener (`127.0.0.1:<port>`) for
/// MusicBrainz's browser integration (`tport` / green `[Tagger]` button),
/// one-shot release/recording `POST` seeding, and OAuth2 `/auth` callbacks.
abstract class MusicBrainzTaggerListener {
  /// Default port used by MusicBrainz Picard browser integration.
  static const int defaultPort = 8000;

  /// Whether a local loopback HTTP server can run on this platform.
  static bool get isSupported => impl.isMusicBrainzTaggerListenerSupported;

  bool get isRunning;

  int? get boundPort;

  Stream<MusicBrainzTaggerEvent> get events;

  /// Emits OAuth2 browser redirects received at `/auth` while running.
  Stream<MusicBrainzOAuthRedirect> get oauthRedirects;

  /// Starts listening on `127.0.0.1:[port]` and returns the bound port.
  Future<int> start({int port = defaultPort});

  /// Stops listening and releases the socket.
  Future<void> stop();

  /// Registers a short-lived one-shot auto-POST HTML form for seeding
  /// MusicBrainz (`/release/add` or `/recording/create`) and returns its
  /// loopback URL, or `null` when not running.
  Uri? registerOneShotSeedPost(
    Map<String, String> fields, {
    String path = '/release/add',
    int? taggerPort,
  });

  /// Stops the server and closes the event streams.
  Future<void> dispose();
}

MusicBrainzTaggerListener createMusicBrainzTaggerListener() =>
    impl.createPlatformMusicBrainzTaggerListener();

/// Opens a pre-filled MusicBrainz Release Editor (`/release/add`) or Standalone
/// Recording (`/recording/create`) form using an HTTP `POST` request — matching
/// Picard's `addrelease.py` and MusicBrainz `ReleaseEditor.pm`.
///
/// On IO platforms, serves the one-shot auto-POST HTML through [activeListener]
/// when running, or spins up an ephemeral loopback server (`127.0.0.1:0`) that
/// shuts itself down once served (so `POST` seeding works even when the
/// MusicBrainz `[Tagger]` listener switch is off). On Web, submits a hidden
/// `<form method="POST" target="_blank">` directly via DOM interop.
Future<bool> launchMusicBrainzSeedPost({
  required Map<String, String> fields,
  String path = '/release/add',
  int? taggerPort,
  MusicBrainzTaggerListener? activeListener,
  required Future<bool> Function(Uri uri) launchUri,
}) => impl.launchPlatformMusicBrainzSeedPost(
  fields: fields,
  path: path,
  taggerPort: taggerPort,
  activeListener: activeListener,
  launchUri: launchUri,
);

/// Starts an ephemeral loopback receiver on `http://127.0.0.1:<port>/auth`
/// for a single MusicBrainz OAuth2 login, or returns `null` on Web.
Future<MusicBrainzOAuthCallbackReceiver?>
startEphemeralMusicBrainzOAuthReceiver() =>
    impl.startPlatformEphemeralMusicBrainzOAuthReceiver();
