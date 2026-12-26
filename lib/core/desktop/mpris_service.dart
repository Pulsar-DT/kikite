import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/core/logging/app_logger.dart';
import 'package:path/path.dart' as p;

import '../api/subsonic_models.dart';
import '../audio/queue_engine.dart';
import 'desktop_media_controls.dart';
import 'linux_portal_plugins.dart';

const Set<String> _sensitiveArtQueryKeys = {
  'p',
  't',
  's',
  'apikey',
  'password',
  'pass',
  'token',
  'auth',
  'secret',
  'key',
  'session',
  'jwt',
};

void _logMprisDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[mpris] $message'));
  }
}

/// Returns true when [artUrl] is an HTTP(S) URL that may carry credentials
/// (such as a Subsonic `/rest/getCoverArt` endpoint or sensitive query params)
/// and therefore must not be broadcast verbatim over D-Bus.
bool isAuthenticatedMprisArtUrl(String? artUrl) {
  if (artUrl == null || artUrl.isEmpty) return false;
  final uri = Uri.tryParse(artUrl);
  if (uri == null) return false;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return false;
  if (uri.userInfo.isNotEmpty) return true;
  if (uri.path.toLowerCase().contains('/rest/getcoverart')) return true;
  for (final key in uri.queryParametersAll.keys) {
    if (_sensitiveArtQueryKeys.contains(key.toLowerCase())) {
      return true;
    }
  }
  return false;
}

/// Snapshot of player state exported over MPRIS D-Bus.
@immutable
class MprisPlayerSnapshot {
  const MprisPlayerSnapshot({
    this.track,
    this.playing = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1.0,
    this.playbackSpeed = 1.0,
    this.shuffled = false,
    this.repeatMode = RepeatMode.off,
    this.artUrl,
  });

  final Track? track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final double volume;
  final double playbackSpeed;
  final bool shuffled;
  final RepeatMode repeatMode;
  final String? artUrl;

  String get playbackStatus {
    if (track == null) return 'Stopped';
    return playing ? 'Playing' : 'Paused';
  }

  String get loopStatus => switch (repeatMode) {
    RepeatMode.off => 'None',
    RepeatMode.one => 'Track',
    RepeatMode.all => 'Playlist',
  };
}

/// Callback interface handling inbound MPRIS method calls and property writes.
@immutable
class MprisCommandHandlers {
  const MprisCommandHandlers({
    required this.onPlay,
    required this.onPause,
    required this.onPlayPause,
    required this.onStop,
    required this.onNext,
    required this.onPrevious,
    required this.onSeekBy,
    required this.onSetPosition,
    required this.onSetVolume,
    required this.onSetShuffle,
    required this.onSetLoopStatus,
    this.onSetRate,
    this.onToggleFavorite,
    this.onRaise,
    this.onQuit,
    this.onOpenUri,
  });

  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function() onPlayPause;
  final Future<void> Function() onStop;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrevious;
  final Future<void> Function(Duration offset) onSeekBy;
  final Future<void> Function(Duration position) onSetPosition;
  final Future<void> Function(double volume01) onSetVolume;
  final Future<void> Function(bool shuffled) onSetShuffle;
  final Future<void> Function(RepeatMode mode) onSetLoopStatus;
  final Future<void> Function(double rate)? onSetRate;
  final Future<void> Function()? onToggleFavorite;
  final Future<void> Function()? onRaise;
  final Future<void> Function()? onQuit;
  final Future<void> Function(String uri)? onOpenUri;
}

/// Converts a Kikite [Track] id into a spec-valid D-Bus object path.
DBusObjectPath mprisTrackObjectPath(String? trackId) {
  if (trackId == null || trackId.isEmpty) {
    return DBusObjectPath('/org/mpris/MediaPlayer2/TrackList/NoTrack');
  }
  final sanitized = trackId.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
  return DBusObjectPath('/com/kikite/track/$sanitized');
}

/// Builds the MPRIS `Metadata` `a{sv}` dictionary for [snapshot].
///
/// When [resolvedArtUrl] is provided (for example, a locally cached `file://`
/// URI), it takes precedence over [MprisPlayerSnapshot.artUrl]. Authenticated
/// HTTP(S) URLs are never emitted directly over D-Bus.
Map<String, DBusValue> buildMprisMetadata(
  MprisPlayerSnapshot snapshot, {
  String? resolvedArtUrl,
}) {
  final track = snapshot.track;
  if (track == null) {
    return {'mpris:trackid': mprisTrackObjectPath(null)};
  }
  final artists = track.artists.isNotEmpty
      ? track.artists.map((a) => a.name).where((n) => n.isNotEmpty).toList()
      : <String>[
          if (track.artist.isNotEmpty) track.artist else 'Unknown Artist',
        ];
  final durationUs = snapshot.duration > Duration.zero
      ? snapshot.duration.inMicroseconds
      : (track.duration * 1000000);

  final candidateArt = resolvedArtUrl ?? snapshot.artUrl;
  final safeArtUrl =
      (candidateArt != null &&
          candidateArt.isNotEmpty &&
          !isAuthenticatedMprisArtUrl(candidateArt))
      ? candidateArt
      : null;

  final handoffUri = track.id.isNotEmpty
      ? () {
          final baseUri = 'kikite://track/${Uri.encodeComponent(track.id)}';
          return snapshot.position > Duration.zero
              ? '$baseUri?positionMs=${snapshot.position.inMilliseconds}'
                    '&autoPlay=${snapshot.playing ? '1' : '0'}'
              : baseUri;
        }()
      : null;

  final map = <String, DBusValue>{
    'mpris:trackid': mprisTrackObjectPath(track.id),
    'mpris:length': DBusInt64(durationUs),
    'xesam:title': DBusString(track.title),
    'xesam:artist': DBusArray.string(artists),
    if (track.album.isNotEmpty) 'xesam:album': DBusString(track.album),
    if (track.track > 0) 'xesam:trackNumber': DBusInt32(track.track),
    if (track.discNumber > 0) 'xesam:discNumber': DBusInt32(track.discNumber),
    if (safeArtUrl != null) 'mpris:artUrl': DBusString(safeArtUrl),
    if (handoffUri != null) 'xesam:url': DBusString(handoffUri),
  };
  return map;
}

/// Exports `org.mpris.MediaPlayer2.kikite` on the Linux session D-Bus.
class LinuxMprisService implements DesktopMediaControls {
  LinuxMprisService({
    required this.handlers,
    http.Client? httpClient,
    Directory? artCacheDir,
  }) : _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _customArtCacheDir = artCacheDir;

  static const String busName = 'org.mpris.MediaPlayer2.kikite';
  static const String objectPath = '/org/mpris/MediaPlayer2';
  static const String rootInterface = 'org.mpris.MediaPlayer2';
  static const String playerInterface = 'org.mpris.MediaPlayer2.Player';
  static const List<String> supportedUriSchemes = ['kikite', 'onzoku'];
  static const List<String> supportedMimeTypes = [
    'audio/mpeg',
    'audio/flac',
    'audio/ogg',
    'audio/mp4',
    'audio/opus',
    'audio/wav',
    'x-scheme-handler/kikite',
    'x-scheme-handler/onzoku',
  ];
  static const int _maxCachedArtFiles = 20;
  static const int _maxArtBytes = 10 * 1024 * 1024;

  final MprisCommandHandlers handlers;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Directory? _customArtCacheDir;
  Directory? _resolvedArtCacheDir;
  Future<Directory?>? _artCacheDirFuture;
  final LinkedHashMap<String, String> _artUrlCache =
      LinkedHashMap<String, String>();
  final Map<String, Future<String?>> _inFlightArtFetches = {};

  DBusClient? _client;
  _MprisDBusObject? _object;
  MprisPlayerSnapshot _snapshot = const MprisPlayerSnapshot();
  String? _effectiveArtUrl;
  DateTime _positionAnchorTime = DateTime.now();
  bool _started = false;
  bool _disposed = false;

  bool get isRunning => _started;

  /// Creates the underlying D-Bus object for unit testing without a live bus.
  @visibleForTesting
  DBusObject createDBusObjectForTesting() => _MprisDBusObject(this);

  /// Connects to the session D-Bus and exports the MPRIS2 interfaces.
  @override
  Future<void> start() async {
    if (_started || _disposed || kIsWeb || !Platform.isLinux) return;
    DBusClient? client;
    _MprisDBusObject? obj;
    var registered = false;
    var nameRequested = false;
    try {
      client = DBusClient.session();
      obj = _MprisDBusObject(this);
      await client.registerObject(obj);
      registered = true;
      if (_disposed) {
        await _closeUnpublishedClient(
          client,
          obj: obj,
          registered: registered,
          nameRequested: nameRequested,
        );
        return;
      }
      await client.requestName(
        busName,
        flags: {DBusRequestNameFlag.replaceExisting},
      );
      nameRequested = true;
      if (_disposed) {
        await _closeUnpublishedClient(
          client,
          obj: obj,
          registered: registered,
          nameRequested: nameRequested,
        );
        return;
      }
      _client = client;
      _object = obj;
      _started = true;
    } catch (e) {
      // Session D-Bus may be unavailable inside headless containers or tests.
      _logMprisDebug('Session D-Bus unavailable; MPRIS disabled: $e');
      if (client != null && !identical(_client, client)) {
        await _closeUnpublishedClient(
          client,
          obj: obj,
          registered: registered,
          nameRequested: nameRequested,
        );
      }
      await _cleanupClient();
    }
  }

  Future<void> _closeUnpublishedClient(
    DBusClient client, {
    _MprisDBusObject? obj,
    required bool registered,
    required bool nameRequested,
  }) async {
    if (registered && obj != null) {
      try {
        await client.unregisterObject(obj);
      } catch (e) {
        _logMprisDebug('Ignoring error unregistering MPRIS object: $e');
      }
    }
    if (nameRequested) {
      try {
        await client.releaseName(busName);
      } catch (e) {
        _logMprisDebug('Ignoring error releasing MPRIS bus name: $e');
      }
    }
    try {
      await client.close();
    } catch (e) {
      _logMprisDebug('Ignoring error closing MPRIS D-Bus client: $e');
    }
  }

  /// Updates exported MPRIS properties and emits `PropertiesChanged` deltas.
  @override
  Future<void> updateSnapshot(
    MprisPlayerSnapshot next, {
    bool seeked = false,
  }) async {
    final prev = _snapshot;
    final prevArtUrl = _effectiveArtUrl;
    final nextArtUrl = _resolveArtUrlForEmit(next.artUrl);
    _snapshot = next;
    _effectiveArtUrl = nextArtUrl;
    _positionAnchorTime = DateTime.now();

    final obj = _object;
    if (obj == null || !_started) return;

    final changed = <String, DBusValue>{};
    if (prev.playbackStatus != next.playbackStatus) {
      changed['PlaybackStatus'] = DBusString(next.playbackStatus);
      changed['CanPlay'] = DBusBoolean(next.track != null);
      changed['CanPause'] = DBusBoolean(next.track != null);
      changed['CanSeek'] = DBusBoolean(
        next.track != null && next.duration > Duration.zero,
      );
    }
    if (prev.loopStatus != next.loopStatus) {
      changed['LoopStatus'] = DBusString(next.loopStatus);
    }
    if (prev.shuffled != next.shuffled) {
      changed['Shuffle'] = DBusBoolean(next.shuffled);
    }
    if ((prev.volume - next.volume).abs() > 0.005) {
      changed['Volume'] = DBusDouble(next.volume.clamp(0.0, 1.0));
    }
    final prevRate = prev.playbackSpeed.isFinite
        ? prev.playbackSpeed.clamp(0.5, 2.0).toDouble()
        : 1.0;
    final nextRate = next.playbackSpeed.isFinite
        ? next.playbackSpeed.clamp(0.5, 2.0).toDouble()
        : 1.0;
    if ((prevRate - nextRate).abs() > 0.005) {
      changed['Rate'] = DBusDouble(nextRate);
    }
    if (prev.track?.id != next.track?.id ||
        prevArtUrl != nextArtUrl ||
        prev.duration != next.duration ||
        prev.playbackStatus != next.playbackStatus ||
        seeked) {
      changed['Metadata'] = DBusDict.stringVariant(
        buildMprisMetadata(next, resolvedArtUrl: nextArtUrl),
      );
      changed['CanSeek'] = DBusBoolean(
        next.track != null && next.duration > Duration.zero,
      );
      changed['CanPlay'] = DBusBoolean(next.track != null);
      changed['CanPause'] = DBusBoolean(next.track != null);
    }

    if (changed.isNotEmpty) {
      try {
        await obj.emitPropertiesChanged(
          playerInterface,
          changedProperties: changed,
        );
      } catch (e) {
        _logMprisDebug('Failed to emit MPRIS PropertiesChanged: $e');
      }
    }
    if (seeked) {
      try {
        await obj.emitSignal(playerInterface, 'Seeked', [
          DBusInt64(_effectivePositionUs()),
        ]);
      } catch (e) {
        _logMprisDebug('Failed to emit MPRIS Seeked signal: $e');
      }
    }
  }

  String? _resolveArtUrlForEmit(String? rawArtUrl) {
    if (rawArtUrl == null || rawArtUrl.isEmpty) return null;
    if (!isAuthenticatedMprisArtUrl(rawArtUrl)) return rawArtUrl;

    final cached = _artUrlCache[rawArtUrl];
    if (cached != null) {
      var exists = false;
      try {
        exists = File.fromUri(Uri.parse(cached)).existsSync();
      } catch (e) {
        _logMprisDebug('Failed to stat cached MPRIS art file: $e');
      }
      if (exists) {
        _artUrlCache.remove(rawArtUrl);
        _artUrlCache[rawArtUrl] = cached;
        return cached;
      }
      _artUrlCache.remove(rawArtUrl);
    }

    if (!_disposed && !kIsWeb && !_inFlightArtFetches.containsKey(rawArtUrl)) {
      unawaited(_cacheArtAndNotify(rawArtUrl));
    }
    return null;
  }

  Future<String?> _cacheArtAndNotify(String rawArtUrl) {
    final existing = _inFlightArtFetches[rawArtUrl];
    if (existing != null) return existing;

    final future = _downloadAndCacheArt(rawArtUrl);
    _inFlightArtFetches[rawArtUrl] = future;
    return future.whenComplete(() {
      if (identical(_inFlightArtFetches[rawArtUrl], future)) {
        _inFlightArtFetches.remove(rawArtUrl);
      }
    });
  }

  Future<String?> _downloadAndCacheArt(String rawArtUrl) async {
    try {
      final uri = Uri.tryParse(rawArtUrl);
      if (uri == null || _disposed) return null;

      final streamed = await _httpClient
          .send(http.Request('GET', uri))
          .timeout(const Duration(seconds: 10));
      if (_disposed) {
        await streamed.stream.listen((_) {}, onError: (_) {}).cancel();
        return null;
      }
      final contentLength = streamed.contentLength;
      if (streamed.statusCode != 200 ||
          (contentLength != null && contentLength > _maxArtBytes)) {
        await streamed.stream.listen((_) {}, onError: (_) {}).cancel();
        _logMprisDebug(
          'Skipping MPRIS art cache for $rawArtUrl '
          '(status=${streamed.statusCode}, contentLength=$contentLength)',
        );
        return null;
      }

      final builder = BytesBuilder(copy: false);
      var totalBytes = 0;
      var exceededLimit = false;
      await for (final chunk in streamed.stream.timeout(
        const Duration(seconds: 10),
      )) {
        if (_disposed) return null;
        totalBytes += chunk.length;
        if (totalBytes > _maxArtBytes) {
          exceededLimit = true;
          break;
        }
        builder.add(chunk);
      }
      if (_disposed || exceededLimit || totalBytes == 0) {
        _logMprisDebug(
          'Skipping MPRIS art cache for $rawArtUrl '
          '(status=${streamed.statusCode}, bytes=$totalBytes, '
          'exceeded=$exceededLimit)',
        );
        return null;
      }
      final bytes = builder.takeBytes();

      final cacheDir = await _ensureArtCacheDir();
      if (_disposed || cacheDir == null) return null;

      final hash = sha256.convert(utf8.encode(rawArtUrl)).toString();
      final ext = _artExtensionFromContentType(
        streamed.headers['content-type'],
      );
      final finalPath = p.join(cacheDir.path, '$hash$ext');
      final tmpFile = File('$finalPath.tmp');
      await tmpFile.writeAsBytes(bytes, flush: true);
      await _chmodPosix(tmpFile.path, '0600');
      final finalFile = await tmpFile.rename(finalPath);
      final fileUri = Uri.file(finalFile.path).toString();

      _artUrlCache.remove(rawArtUrl);
      _artUrlCache[rawArtUrl] = fileUri;
      await _evictOverflowArtCache();

      if (!_disposed &&
          _started &&
          _snapshot.artUrl == rawArtUrl &&
          _effectiveArtUrl != fileUri) {
        _effectiveArtUrl = fileUri;
        final obj = _object;
        if (obj != null) {
          try {
            await obj.emitPropertiesChanged(
              playerInterface,
              changedProperties: {
                'Metadata': DBusDict.stringVariant(
                  buildMprisMetadata(_snapshot, resolvedArtUrl: fileUri),
                ),
              },
            );
          } catch (e) {
            _logMprisDebug('Failed to emit updated MPRIS art Metadata: $e');
          }
        }
      }
      return fileUri;
    } catch (e) {
      _logMprisDebug('Failed to cache MPRIS cover art for $rawArtUrl: $e');
      return null;
    }
  }

  Future<Directory?> _ensureArtCacheDir() {
    final existing = _resolvedArtCacheDir;
    if (existing != null && existing.existsSync()) {
      return Future<Directory?>.value(existing);
    }
    final pending = _artCacheDirFuture;
    if (pending != null) return pending;
    final future = _createArtCacheDir();
    _artCacheDirFuture = future;
    return future.whenComplete(() {
      if (identical(_artCacheDirFuture, future)) {
        _artCacheDirFuture = null;
      }
    });
  }

  Future<Directory?> _createArtCacheDir() async {
    if (_disposed) return null;
    try {
      final Directory dir;
      if (_customArtCacheDir != null) {
        dir = _customArtCacheDir;
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
      } else {
        dir = await Directory.systemTemp.createTemp('kikite_mpris_art_');
      }
      await _chmodPosix(dir.path, '0700');
      if (_disposed) {
        if (_customArtCacheDir == null) {
          try {
            await dir.delete(recursive: true);
          } catch (e) {
            _logMprisDebug(
              'Ignoring error deleting MPRIS art cache dir after dispose: $e',
            );
          }
        }
        return null;
      }
      _resolvedArtCacheDir = dir;
      return dir;
    } catch (e) {
      _logMprisDebug('Failed to prepare MPRIS art cache directory: $e');
      return null;
    }
  }

  Future<void> _evictOverflowArtCache() async {
    while (_artUrlCache.length > _maxCachedArtFiles) {
      final oldestKey = _artUrlCache.keys.first;
      final oldestUri = _artUrlCache.remove(oldestKey);
      if (oldestUri == null) continue;
      try {
        final file = File.fromUri(Uri.parse(oldestUri));
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        _logMprisDebug('Ignoring error evicting cached MPRIS art file: $e');
      }
    }
  }

  static String _artExtensionFromContentType(String? contentType) {
    final lower = (contentType ?? '').toLowerCase();
    if (lower.contains('image/png')) return '.png';
    if (lower.contains('image/webp')) return '.webp';
    if (lower.contains('image/gif')) return '.gif';
    return '.jpg';
  }

  static Future<void> _chmodPosix(String path, String mode) async {
    if (kIsWeb || Platform.isWindows) return;
    try {
      final result = await Process.run('chmod', [mode, path]);
      if (result.exitCode != 0) {
        _logMprisDebug(
          'chmod $mode on $path exited with code ${result.exitCode}: '
          '${result.stderr}',
        );
      }
    } catch (e) {
      _logMprisDebug('Ignoring chmod $mode error on $path: $e');
    }
  }

  int _effectivePositionUs() {
    var baseUs = _snapshot.position.inMicroseconds;
    if (_snapshot.playing) {
      final elapsedUs =
          DateTime.now().difference(_positionAnchorTime).inMicroseconds;
      final rate = _snapshot.playbackSpeed.isFinite
          ? _snapshot.playbackSpeed.clamp(0.5, 2.0)
          : 1.0;
      baseUs += (elapsedUs * rate).round();
    }
    final maxUs = _snapshot.duration.inMicroseconds;
    if (maxUs > 0 && baseUs > maxUs) return maxUs;
    return baseUs < 0 ? 0 : baseUs;
  }

  Future<void> _cleanupClient() async {
    final client = _client;
    final obj = _object;
    _client = null;
    _object = null;
    _started = false;
    if (client != null && obj != null) {
      try {
        await client.unregisterObject(obj);
      } catch (e) {
        _logMprisDebug('Ignoring error unregistering MPRIS object: $e');
      }
    }
    if (client != null) {
      try {
        await client.releaseName(busName);
      } catch (e) {
        _logMprisDebug('Ignoring error releasing MPRIS bus name: $e');
      }
      try {
        await client.close();
      } catch (e) {
        _logMprisDebug('Ignoring error closing MPRIS D-Bus client: $e');
      }
    }
  }

  /// Releases the D-Bus name, closes the session bus connection, and removes
  /// any private temporary cover-art cache created by this service.
  @override
  Future<void> dispose() async {
    _disposed = true;
    _artUrlCache.clear();
    _inFlightArtFetches.clear();
    await _cleanupClient();
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    final dir = _resolvedArtCacheDir;
    _resolvedArtCacheDir = null;
    _artCacheDirFuture = null;
    if (_customArtCacheDir == null && dir != null) {
      try {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (e) {
        _logMprisDebug('Ignoring error removing MPRIS art cache dir: $e');
      }
    }
  }
}

class _MprisDBusObject extends DBusObject {
  _MprisDBusObject(this._service)
    : super(DBusObjectPath(LinuxMprisService.objectPath));

  final LinuxMprisService _service;

  @override
  List<DBusIntrospectInterface> introspect() => [
    DBusIntrospectInterface(
      LinuxMprisService.rootInterface,
      methods: [
        DBusIntrospectMethod('Raise'),
        DBusIntrospectMethod('Quit'),
      ],
      properties: [
        DBusIntrospectProperty('CanQuit', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanRaise', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('HasTrackList', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Identity', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('DesktopEntry', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('SupportedUriSchemes', DBusSignature('as'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('SupportedMimeTypes', DBusSignature('as'), access: DBusPropertyAccess.read),
      ],
    ),
    DBusIntrospectInterface(
      LinuxMprisService.playerInterface,
      methods: [
        DBusIntrospectMethod('Next'),
        DBusIntrospectMethod('Previous'),
        DBusIntrospectMethod('Pause'),
        DBusIntrospectMethod('PlayPause'),
        DBusIntrospectMethod('Stop'),
        DBusIntrospectMethod('Play'),
        DBusIntrospectMethod(
          'Seek',
          args: [
            DBusIntrospectArgument(
              DBusSignature('x'),
              DBusArgumentDirection.in_,
              name: 'Offset',
            ),
          ],
        ),
        DBusIntrospectMethod(
          'SetPosition',
          args: [
            DBusIntrospectArgument(
              DBusSignature('o'),
              DBusArgumentDirection.in_,
              name: 'TrackId',
            ),
            DBusIntrospectArgument(
              DBusSignature('x'),
              DBusArgumentDirection.in_,
              name: 'Position',
            ),
          ],
        ),
        DBusIntrospectMethod(
          'OpenUri',
          args: [
            DBusIntrospectArgument(
              DBusSignature('s'),
              DBusArgumentDirection.in_,
              name: 'Uri',
            ),
          ],
        ),
      ],
      properties: [
        DBusIntrospectProperty('PlaybackStatus', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('LoopStatus', DBusSignature('s'), access: DBusPropertyAccess.readwrite),
        DBusIntrospectProperty('Rate', DBusSignature('d'), access: DBusPropertyAccess.readwrite),
        DBusIntrospectProperty('Shuffle', DBusSignature('b'), access: DBusPropertyAccess.readwrite),
        DBusIntrospectProperty('Metadata', DBusSignature('a{sv}'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Volume', DBusSignature('d'), access: DBusPropertyAccess.readwrite),
        DBusIntrospectProperty('Position', DBusSignature('x'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('MinimumRate', DBusSignature('d'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('MaximumRate', DBusSignature('d'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanGoNext', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanGoPrevious', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanPlay', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanPause', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanSeek', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('CanControl', DBusSignature('b'), access: DBusPropertyAccess.read),
      ],
    ),
  ];

  Map<String, DBusValue> _rootProperties() => {
    'CanQuit': const DBusBoolean(true),
    'CanRaise': const DBusBoolean(true),
    'HasTrackList': const DBusBoolean(false),
    'Identity': const DBusString('Kikite'),
    'DesktopEntry': const DBusString(kKikiteLinuxApplicationId),
    'SupportedUriSchemes': DBusArray.string(
      LinuxMprisService.supportedUriSchemes,
    ),
    'SupportedMimeTypes': DBusArray.string(
      LinuxMprisService.supportedMimeTypes,
    ),
  };

  Map<String, DBusValue> _playerProperties() {
    final s = _service._snapshot;
    final rate = s.playbackSpeed.isFinite
        ? s.playbackSpeed.clamp(0.5, 2.0).toDouble()
        : 1.0;
    return {
      'PlaybackStatus': DBusString(s.playbackStatus),
      'LoopStatus': DBusString(s.loopStatus),
      'Rate': DBusDouble(rate),
      'Shuffle': DBusBoolean(s.shuffled),
      'Metadata': DBusDict.stringVariant(
        buildMprisMetadata(s, resolvedArtUrl: _service._effectiveArtUrl),
      ),
      'Volume': DBusDouble(s.volume.clamp(0.0, 1.0)),
      'Position': DBusInt64(_service._effectivePositionUs()),
      'MinimumRate': const DBusDouble(0.5),
      'MaximumRate': const DBusDouble(2.0),
      'CanGoNext': const DBusBoolean(true),
      'CanGoPrevious': const DBusBoolean(true),
      'CanPlay': DBusBoolean(s.track != null),
      'CanPause': DBusBoolean(s.track != null),
      'CanSeek': DBusBoolean(s.track != null && s.duration > Duration.zero),
      'CanControl': const DBusBoolean(true),
    };
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    final props = switch (interface) {
      LinuxMprisService.rootInterface => _rootProperties(),
      LinuxMprisService.playerInterface => _playerProperties(),
      _ => null,
    };
    if (props == null) return DBusMethodErrorResponse.unknownInterface();
    final val = props[name];
    if (val == null) return DBusMethodErrorResponse.unknownProperty();
    return DBusGetPropertyResponse(val);
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async {
    return switch (interface) {
      LinuxMprisService.rootInterface =>
        DBusGetAllPropertiesResponse(_rootProperties()),
      LinuxMprisService.playerInterface =>
        DBusGetAllPropertiesResponse(_playerProperties()),
      _ => DBusMethodErrorResponse.unknownInterface(),
    };
  }

  @override
  Future<DBusMethodResponse> setProperty(
    String interface,
    String name,
    DBusValue value,
  ) async {
    if (interface != LinuxMprisService.playerInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (name) {
      case 'Volume':
        if (value is! DBusDouble) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        await _service.handlers.onSetVolume(value.value.clamp(0.0, 1.0));
        return DBusMethodSuccessResponse();
      case 'Shuffle':
        if (value is! DBusBoolean) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        await _service.handlers.onSetShuffle(value.value);
        return DBusMethodSuccessResponse();
      case 'LoopStatus':
        if (value is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final mode = switch (value.value) {
          'Track' => RepeatMode.one,
          'Playlist' => RepeatMode.all,
          'None' => RepeatMode.off,
          _ => null,
        };
        if (mode == null) return DBusMethodErrorResponse.invalidArgs();
        await _service.handlers.onSetLoopStatus(mode);
        return DBusMethodSuccessResponse();
      case 'Rate':
        if (value is! DBusDouble || !value.value.isFinite) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        await _service.handlers.onSetRate?.call(
          value.value.clamp(0.5, 2.0).toDouble(),
        );
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.propertyReadOnly();
    }
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface == LinuxMprisService.rootInterface) {
      switch (methodCall.name) {
        case 'Raise':
          await _service.handlers.onRaise?.call();
          return DBusMethodSuccessResponse();
        case 'Quit':
          await _service.handlers.onQuit?.call();
          return DBusMethodSuccessResponse();
        default:
          return DBusMethodErrorResponse.unknownMethod();
      }
    }

    if (methodCall.interface == LinuxMprisService.playerInterface) {
      switch (methodCall.name) {
        case 'Play':
          await _service.handlers.onPlay();
          return DBusMethodSuccessResponse();
        case 'Pause':
          await _service.handlers.onPause();
          return DBusMethodSuccessResponse();
        case 'PlayPause':
          await _service.handlers.onPlayPause();
          return DBusMethodSuccessResponse();
        case 'Stop':
          await _service.handlers.onStop();
          return DBusMethodSuccessResponse();
        case 'Next':
          await _service.handlers.onNext();
          return DBusMethodSuccessResponse();
        case 'Previous':
          await _service.handlers.onPrevious();
          return DBusMethodSuccessResponse();
        case 'Seek':
          if (methodCall.values.length != 1 ||
              methodCall.values.first is! DBusInt64) {
            return DBusMethodErrorResponse.invalidArgs();
          }
          final offsetUs = methodCall.values.first.asInt64();
          await _service.handlers.onSeekBy(Duration(microseconds: offsetUs));
          return DBusMethodSuccessResponse();
        case 'SetPosition':
          if (methodCall.values.length != 2 ||
              methodCall.values[0] is! DBusObjectPath ||
              methodCall.values[1] is! DBusInt64) {
            return DBusMethodErrorResponse.invalidArgs();
          }
          final trackPath = methodCall.values[0].asObjectPath();
          final currentTrack = _service._snapshot.track;
          if (currentTrack != null &&
              trackPath == mprisTrackObjectPath(currentTrack.id)) {
            final posUs = methodCall.values[1].asInt64();
            await _service.handlers.onSetPosition(
              Duration(microseconds: posUs < 0 ? 0 : posUs),
            );
          }
          return DBusMethodSuccessResponse();
        case 'OpenUri':
          if (methodCall.values.length != 1 ||
              methodCall.values.first is! DBusString) {
            return DBusMethodErrorResponse.invalidArgs();
          }
          final handler = _service.handlers.onOpenUri;
          if (handler == null) {
            return DBusMethodErrorResponse.notSupported();
          }
          await handler(methodCall.values.first.asString());
          return DBusMethodSuccessResponse();
        default:
          return DBusMethodErrorResponse.unknownMethod();
      }
    }

    return DBusMethodErrorResponse.unknownInterface();
  }
}
