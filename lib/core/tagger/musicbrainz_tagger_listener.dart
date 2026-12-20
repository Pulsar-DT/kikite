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

/// Picard-compatible loopback HTTP listener (`127.0.0.1:<port>`) for
/// MusicBrainz's browser integration (`tport` / green `[Tagger]` button).
abstract class MusicBrainzTaggerListener {
  /// Default port used by MusicBrainz Picard browser integration.
  static const int defaultPort = 8000;

  /// Whether a local loopback HTTP server can run on this platform.
  static bool get isSupported => impl.isMusicBrainzTaggerListenerSupported;

  bool get isRunning;

  int? get boundPort;

  Stream<MusicBrainzTaggerEvent> get events;

  /// Starts listening on `127.0.0.1:[port]` and returns the bound port.
  Future<int> start({int port = defaultPort});

  /// Stops listening and releases the socket.
  Future<void> stop();

  /// Registers a short-lived one-shot auto-POST HTML form for large release
  /// seeding payloads and returns its loopback URL, or `null` when not running.
  Uri? registerOneShotSeedPost(Map<String, String> fields);

  /// Stops the server and closes the event stream.
  Future<void> dispose();
}

MusicBrainzTaggerListener createMusicBrainzTaggerListener() =>
    impl.createPlatformMusicBrainzTaggerListener();
