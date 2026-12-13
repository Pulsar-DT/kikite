import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';
import '../audio/queue_engine.dart';

/// Snapshot of player state exported over MPRIS D-Bus.
@immutable
class MprisPlayerSnapshot {
  const MprisPlayerSnapshot({
    this.track,
    this.playing = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1.0,
    this.shuffled = false,
    this.repeatMode = RepeatMode.off,
    this.artUrl,
  });

  final Track? track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final double volume;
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
    this.onRaise,
    this.onQuit,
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
  final Future<void> Function()? onRaise;
  final Future<void> Function()? onQuit;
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
Map<String, DBusValue> buildMprisMetadata(MprisPlayerSnapshot snapshot) {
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

  final map = <String, DBusValue>{
    'mpris:trackid': mprisTrackObjectPath(track.id),
    'mpris:length': DBusInt64(durationUs),
    'xesam:title': DBusString(track.title),
    'xesam:artist': DBusArray.string(artists),
    if (track.album.isNotEmpty) 'xesam:album': DBusString(track.album),
    if (track.track > 0) 'xesam:trackNumber': DBusInt32(track.track),
    if (track.discNumber > 0) 'xesam:discNumber': DBusInt32(track.discNumber),
    if (snapshot.artUrl != null && snapshot.artUrl!.isNotEmpty)
      'mpris:artUrl': DBusString(snapshot.artUrl!),
  };
  return map;
}

/// Exports `org.mpris.MediaPlayer2.kikite` on the Linux session D-Bus.
class LinuxMprisService {
  LinuxMprisService({required this.handlers});

  static const String busName = 'org.mpris.MediaPlayer2.kikite';
  static const String objectPath = '/org/mpris/MediaPlayer2';
  static const String rootInterface = 'org.mpris.MediaPlayer2';
  static const String playerInterface = 'org.mpris.MediaPlayer2.Player';

  final MprisCommandHandlers handlers;
  DBusClient? _client;
  _MprisDBusObject? _object;
  MprisPlayerSnapshot _snapshot = const MprisPlayerSnapshot();
  DateTime _positionAnchorTime = DateTime.now();
  bool _started = false;
  bool _disposed = false;

  bool get isRunning => _started;

  /// Connects to the session D-Bus and exports the MPRIS2 interfaces.
  Future<void> start() async {
    if (_started || _disposed || kIsWeb || !Platform.isLinux) return;
    try {
      final client = DBusClient.session();
      final obj = _MprisDBusObject(this);
      await client.registerObject(obj);
      await client.requestName(
        busName,
        flags: {DBusRequestNameFlag.replaceExisting},
      );
      _client = client;
      _object = obj;
      _started = true;
    } catch (_) {
      // Session D-Bus may be unavailable inside headless containers or tests.
      await _cleanupClient();
    }
  }

  /// Updates exported MPRIS properties and emits `PropertiesChanged` deltas.
  Future<void> updateSnapshot(
    MprisPlayerSnapshot next, {
    bool seeked = false,
  }) async {
    final prev = _snapshot;
    _snapshot = next;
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
    if (prev.track?.id != next.track?.id ||
        prev.artUrl != next.artUrl ||
        prev.duration != next.duration) {
      changed['Metadata'] = DBusDict.stringVariant(buildMprisMetadata(next));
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
      } catch (_) {}
    }
    if (seeked) {
      try {
        await obj.emitSignal(playerInterface, 'Seeked', [
          DBusInt64(_effectivePositionUs()),
        ]);
      } catch (_) {}
    }
  }

  int _effectivePositionUs() {
    var baseUs = _snapshot.position.inMicroseconds;
    if (_snapshot.playing) {
      baseUs += DateTime.now().difference(_positionAnchorTime).inMicroseconds;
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
      } catch (_) {}
    }
    if (client != null) {
      try {
        await client.releaseName(busName);
      } catch (_) {}
      try {
        await client.close();
      } catch (_) {}
    }
  }

  /// Releases the D-Bus name and closes the session bus connection.
  Future<void> dispose() async {
    _disposed = true;
    await _cleanupClient();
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
    'DesktopEntry': const DBusString('kikite'),
    'SupportedUriSchemes': DBusArray.string(const ['http', 'https']),
    'SupportedMimeTypes': DBusArray.string(const [
      'audio/mpeg',
      'audio/flac',
      'audio/ogg',
      'audio/mp4',
      'audio/wav',
    ]),
  };

  Map<String, DBusValue> _playerProperties() {
    final s = _service._snapshot;
    return {
      'PlaybackStatus': DBusString(s.playbackStatus),
      'LoopStatus': DBusString(s.loopStatus),
      'Rate': const DBusDouble(1.0),
      'Shuffle': DBusBoolean(s.shuffled),
      'Metadata': DBusDict.stringVariant(buildMprisMetadata(s)),
      'Volume': DBusDouble(s.volume.clamp(0.0, 1.0)),
      'Position': DBusInt64(_service._effectivePositionUs()),
      'MinimumRate': const DBusDouble(1.0),
      'MaximumRate': const DBusDouble(1.0),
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
          return DBusMethodErrorResponse.notSupported();
        default:
          return DBusMethodErrorResponse.unknownMethod();
      }
    }

    return DBusMethodErrorResponse.unknownInterface();
  }
}
