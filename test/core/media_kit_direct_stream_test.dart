import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart' show Track;
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/logging/app_logger.dart';
import 'package:media_kit/media_kit.dart' hide Track;

PlaybackTrackSource _losslessSource(String id) => PlaybackTrackSource(
  uid: 'uid-$id',
  track: Track(
    id: id,
    title: 'Lossless Track $id',
    artist: 'Artist',
    album: 'Album',
    duration: 240,
  ),
  uri: 'https://example.test/stream/$id?format=raw',
  quality: const ResolvedQuality(
    source: PlaybackSource.stream,
    effectiveFormat: 'flac',
    effectiveBitrate: 0,
    requestFormat: 'raw',
    requestMaxBitRate: null,
  ),
);

class _FakePlayerStream implements PlayerStream {
  final playlistCtrl = StreamController<Playlist>.broadcast();
  final playingCtrl = StreamController<bool>.broadcast();
  final completedCtrl = StreamController<bool>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration>.broadcast();
  final volumeCtrl = StreamController<double>.broadcast();
  final rateCtrl = StreamController<double>.broadcast();
  final pitchCtrl = StreamController<double>.broadcast();
  final bufferingCtrl = StreamController<bool>.broadcast();
  final bufferCtrl = StreamController<Duration>.broadcast();
  final playlistModeCtrl = StreamController<PlaylistMode>.broadcast();
  final audioBitrateCtrl = StreamController<double?>.broadcast();
  final audioDeviceCtrl = StreamController<AudioDevice>.broadcast();
  final audioDevicesCtrl = StreamController<List<AudioDevice>>.broadcast();
  final errorCtrl = StreamController<String>.broadcast();
  final logCtrl = StreamController<PlayerLog>.broadcast();

  @override
  Stream<Playlist> get playlist => playlistCtrl.stream;
  @override
  Stream<bool> get playing => playingCtrl.stream;
  @override
  Stream<bool> get completed => completedCtrl.stream;
  @override
  Stream<Duration> get position => positionCtrl.stream;
  @override
  Stream<Duration> get duration => durationCtrl.stream;
  @override
  Stream<double> get volume => volumeCtrl.stream;
  @override
  Stream<double> get rate => rateCtrl.stream;
  @override
  Stream<double> get pitch => pitchCtrl.stream;
  @override
  Stream<bool> get buffering => bufferingCtrl.stream;
  @override
  Stream<Duration> get buffer => bufferCtrl.stream;
  @override
  Stream<PlaylistMode> get playlistMode => playlistModeCtrl.stream;
  @override
  Stream<double?> get audioBitrate => audioBitrateCtrl.stream;
  @override
  Stream<AudioDevice> get audioDevice => audioDeviceCtrl.stream;
  @override
  Stream<List<AudioDevice>> get audioDevices => audioDevicesCtrl.stream;
  @override
  Stream<String> get error => errorCtrl.stream;
  @override
  Stream<PlayerLog> get log => logCtrl.stream;

  Future<void> close() async {
    await playlistCtrl.close();
    await playingCtrl.close();
    await completedCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await volumeCtrl.close();
    await rateCtrl.close();
    await pitchCtrl.close();
    await bufferingCtrl.close();
    await bufferCtrl.close();
    await playlistModeCtrl.close();
    await audioBitrateCtrl.close();
    await audioDeviceCtrl.close();
    await audioDevicesCtrl.close();
    await errorCtrl.close();
    await logCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNativePlayer implements NativePlayer {
  _FakeNativePlayer({this.gateOnProperty, this.propertyGate});

  final String? gateOnProperty;
  final Completer<void>? propertyGate;

  final Map<String, String> properties = {};
  final List<String> events = [];
  int getPropertyCalls = 0;

  @override
  Future<void> setProperty(
    String property,
    String value, {
    bool waitForInitialization = true,
  }) async {
    events.add('setProperty:$property=$value');
    if (gateOnProperty == property && propertyGate != null) {
      await propertyGate!.future;
    }
    properties[property] = value;
  }

  @override
  Future<String> getProperty(
    String property, {
    bool waitForInitialization = true,
  }) async {
    getPropertyCalls++;
    events.add('getProperty:$property');
    return '';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDirectStreamPlayer implements Player {
  _FakeDirectStreamPlayer({
    required this.nativePlatform,
    this.duration = Duration.zero,
    this.playing = false,
    this.buffering = false,
  });

  final _FakeNativePlayer nativePlatform;
  final _FakePlayerStream _stream = _FakePlayerStream();

  final List<Media> _medias = [];
  int _index = -1;
  Duration duration;
  bool playing;
  bool buffering;

  @override
  PlatformPlayer? get platform => nativePlatform;

  @override
  PlayerStream get stream => _stream;

  @override
  PlayerState get state => PlayerState(
    playlist: Playlist(List<Media>.unmodifiable(_medias), index: _index),
    playing: playing,
    buffering: buffering,
    duration: duration,
  );

  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    nativePlatform.events.add('open');
    _medias.clear();
    if (playable is Playlist) {
      _medias.addAll(playable.medias);
      _index = playable.medias.isEmpty ? -1 : playable.index;
    } else if (playable is Media) {
      _medias.add(playable);
      _index = 0;
    }
    playing = play;
    _stream.playlistCtrl.add(state.playlist);
  }

  @override
  Future<void> stop() async {
    _medias.clear();
    _index = -1;
    playing = false;
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setRate(double rate) async {}

  @override
  Future<void> dispose() async {
    await _stream.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAppLogger implements AppLogger {
  final List<String> infoMessages = [];
  final List<String> warnMessages = [];
  final List<String> errorMessages = [];

  @override
  void info(String message) => infoMessages.add(message);

  @override
  void warn(String message) => warnMessages.add(message);

  @override
  void error(String message) => errorMessages.add(message);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('MediaKitPlayerService direct-stream configuration', () {
    test('buildNetworkProperties configures fast, bounded, disk-free streaming', () {
      final props = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: true,
      );

      expect(props['cache'], 'yes');
      expect(props['cache-on-disk'], 'no');
      expect(props['cache-pause-initial'], 'no');
      expect(props['cache-pause-wait'], '0.5');
      expect(props['audio-display'], 'no');
      expect(props['prefetch-playlist'], 'no');
      expect(
        props['stream-lavf-o'],
        'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,'
        'reconnect_delay_max=3,reconnect_max_retries=3,rw_timeout=10000000',
      );
    });

    test('openPlaylist awaits _networkConfigFuture before calling open', () async {
      final gate = Completer<void>();
      final native = _FakeNativePlayer(
        gateOnProperty: 'stream-lavf-o',
        propertyGate: gate,
      );
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      var openCompleted = false;
      final openFuture = service
          .openPlaylist([_losslessSource('1')], initialIndex: 0, play: true)
          .then((_) => openCompleted = true);

      // Give microtasks a chance to run; open must remain blocked on network config.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(openCompleted, isFalse);
      expect(native.events.contains('open'), isFalse);

      // Release network configuration; all properties must be set before `open`.
      gate.complete();
      await openFuture;

      expect(openCompleted, isTrue);
      expect(native.properties['cache-on-disk'], 'no');
      expect(native.properties['cache-pause-initial'], 'no');
      expect(native.properties['cache-pause-wait'], '0.5');
      expect(native.properties['audio-display'], 'no');
      expect(
        native.properties['stream-lavf-o'],
        contains('reconnect_max_retries=3'),
      );
      expect(
        native.properties['stream-lavf-o'],
        contains('rw_timeout=10000000'),
      );

      final openIdx = native.events.indexOf('open');
      final lavfIdx = native.events.indexWhere(
        (e) => e.startsWith('setProperty:stream-lavf-o='),
      );
      final cacheOnDiskIdx = native.events.indexOf(
        'setProperty:cache-on-disk=no',
      );
      expect(openIdx, greaterThan(lavfIdx));
      expect(openIdx, greaterThan(cacheOnDiskIdx));
    });

    test('logs error and fatal mpv log entries to AppLogger', () async {
      final logger = _RecordingAppLogger();
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(
        player: fakePlayer,
        logger: logger,
      );
      addTearDown(service.dispose);

      fakePlayer._stream.logCtrl.add(
        const PlayerLog(prefix: 'ffmpeg', level: 'info', text: 'opening stream'),
      );
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'ffmpeg/http',
          level: 'error',
          text: 'Connection timed out',
        ),
      );
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'demux',
          level: 'fatal',
          text: 'FLAC header corrupt',
        ),
      );

      await Future<void>.delayed(Duration.zero);

      expect(
        logger.errorMessages,
        contains('[media_kit] mpv[error](ffmpeg/http): Connection timed out'),
      );
      expect(
        logger.errorMessages,
        contains('[media_kit] mpv[fatal](demux): FLAC header corrupt'),
      );
      expect(
        logger.errorMessages.any((m) => m.contains('opening stream')),
        isFalse,
      );
      expect(
        logger.infoMessages.any((m) => m.contains('opening stream')),
        isFalse,
      );
    });

    test('skips visualizer FFI polling while buffering or duration is zero', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(
        nativePlatform: native,
        playing: true,
        buffering: true,
        duration: Duration.zero,
      );
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.setVisualizerEnabled(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(native.getPropertyCalls, 0);

      // Even after buffering clears, duration == 0 still skips polling.
      fakePlayer.buffering = false;
      fakePlayer._stream.bufferingCtrl.add(false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(native.getPropertyCalls, 0);

      // Once duration > 0 and not buffering, visualizer polling resumes.
      fakePlayer.duration = const Duration(seconds: 240);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(native.getPropertyCalls, greaterThan(0));
    });
  });
}
