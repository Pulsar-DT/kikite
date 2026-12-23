import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart'
    show ReplayGainInfo, Track;
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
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
  final List<List<String>> commands = [];
  final Map<String, String> readableProperties = {};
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
    return readableProperties[property] ?? '';
  }

  @override
  Future<void> command(
    List<String> command, {
    bool waitForInitialization = true,
  }) async {
    commands.add(List<String>.of(command));
    events.add('command:${command.join(' ')}');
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
  Duration position = Duration.zero;
  bool playing;
  bool buffering;
  double? lastVolume;
  double? lastRate;
  AudioDevice? lastAudioDevice;
  List<AudioDevice> fakeAudioDevices = const [];
  int? lastJumpedIndex;
  Completer<void>? moveGate;
  Completer<void>? addGate;
  int? staleIndexAfterMove;

  List<Media> get medias => List<Media>.unmodifiable(_medias);

  @override
  PlatformPlayer? get platform => nativePlatform;

  @override
  PlayerStream get stream => _stream;

  @override
  PlayerState get state => PlayerState(
    playlist: Playlist(List<Media>.unmodifiable(_medias), index: _index),
    playing: playing,
    buffering: buffering,
    position: position,
    duration: duration,
    audioDevices: fakeAudioDevices,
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
  Future<void> add(Media media) async {
    nativePlatform.events.add('add:${media.extras?['uid']}');
    if (addGate != null) {
      await addGate!.future;
    }
    _medias.add(media);
  }

  @override
  Future<void> move(int from, int to) async {
    nativePlatform.events.add('move:$from->$to');
    if (moveGate != null) {
      await moveGate!.future;
    }
    final item = _medias.removeAt(from);
    final insertAt = to > from ? to - 1 : to;
    _medias.insert(insertAt.clamp(0, _medias.length), item);
    if (staleIndexAfterMove != null) {
      _index = staleIndexAfterMove!;
    }
  }

  @override
  Future<void> remove(int index) async {
    nativePlatform.events.add('remove:$index');
    _medias.removeAt(index);
  }

  @override
  Future<void> jump(int index) async {
    nativePlatform.events.add('jump:$index');
    _index = index;
    lastJumpedIndex = index;
  }

  @override
  Future<void> play() async {
    playing = true;
  }

  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  Future<void> stop() async {
    _medias.clear();
    _index = -1;
    playing = false;
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
    nativePlatform.events.add('setVolume:${volume.toStringAsFixed(2)}');
  }

  @override
  Future<void> setRate(double rate) async {
    lastRate = rate;
    nativePlatform.events.add('setRate:${rate.toStringAsFixed(2)}');
  }

  @override
  Future<void> setAudioDevice(AudioDevice audioDevice) async {
    lastAudioDevice = audioDevice;
    nativePlatform.events.add('setAudioDevice:${audioDevice.name}');
  }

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
      expect(props['demuxer-readahead-secs'], '120');
      expect(props['demuxer-max-bytes'], '128MiB');
      expect(props['demuxer-max-back-bytes'], '64MiB');
      expect(props['cache-pause-initial'], 'no');
      expect(props['cache-pause-wait'], '0.5');
      expect(props['audio-buffer'], '0.1');
      expect(props['audio-display'], 'no');
      expect(props['gapless-audio'], 'yes');
      expect(props['prefetch-playlist'], 'yes');
      expect(props['curl-enabled'], 'no');
      expect(
        props['stream-lavf-o'],
        'multiple_requests=0,icy=0,'
        'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,'
        'reconnect_delay_max=3,reconnect_max_retries=3,rw_timeout=10000000',
      );

      final nonLinuxProps = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: false,
      );
      expect(nonLinuxProps.containsKey('curl-enabled'), isFalse);
      expect(
        nonLinuxProps['stream-lavf-o'],
        startsWith('multiple_requests=0,icy=0,'),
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
          prefix: 'media_kit',
          level: 'error',
          text: 'property not found _setProperty(curl-enabled, no)',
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
        logger.errorMessages.any((m) => m.contains('curl-enabled')),
        isFalse,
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

    test(
      'setVisualizerEnabled never mutates audio-buffer or af after init',
      () async {
        final native = _FakeNativePlayer();
        final fakePlayer = _FakeDirectStreamPlayer(
          nativePlatform: native,
          playing: true,
          duration: const Duration(seconds: 240),
        );
        final service = MediaKitPlayerService(player: fakePlayer);
        addTearDown(service.dispose);

        // Wait for initial network & audio filter configuration.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(native.properties['audio-buffer'], '0.1');
        expect(native.properties['af'], contains('@astats:lavfi='));

        final initialEventsCount = native.events.length;

        await service.setVisualizerEnabled(true);
        await service.setVisualizerEnabled(false);
        await service.setVisualizerEnabled(true);
        await service.setVisualizerEnabled(false);

        final toggleEvents = native.events.sublist(initialEventsCount);
        expect(
          toggleEvents.where((e) => e.startsWith('setProperty:audio-buffer=')),
          isEmpty,
        );
        expect(
          toggleEvents.where((e) => e.startsWith('setProperty:af=')),
          isEmpty,
        );
      },
    );
  });

  group('MediaKitPlayerService.filterLinuxAudioDevices', () {
    AudioOutputDevice dev(String id, [String? desc]) =>
        AudioOutputDevice(id: id, description: desc ?? id, isAuto: id == 'auto');

    test('keeps only auto and pipewire sinks when pipewire is present', () {
      final raw = [
        dev('auto', 'Default'),
        dev('pipewire/alsa_output.pci-0000_00_1f.3.analog-stereo', 'Built-in'),
        dev('pipewire/bluez_output.AA_BB', 'Headphones'),
        dev('pulse/alsa_output.pci', 'Pulse Built-in'),
        dev('alsa/default', 'ALSA Default'),
        dev('alsa/lavrate', 'Lavrate'),
        dev('jack', 'JACK'),
      ];

      final filtered = MediaKitPlayerService.filterLinuxAudioDevices(raw);
      expect(
        filtered.map((d) => d.id).toList(),
        [
          'auto',
          'pipewire/alsa_output.pci-0000_00_1f.3.analog-stereo',
          'pipewire/bluez_output.AA_BB',
        ],
      );
    });

    test('retains non-auto selectedId even if outside pipewire group', () {
      final raw = [
        dev('auto', 'Default'),
        dev('pipewire/sink1', 'Sink 1'),
        dev('alsa/hw:0,0', 'USB DAC'),
      ];

      final filtered = MediaKitPlayerService.filterLinuxAudioDevices(
        raw,
        selectedId: 'alsa/hw:0,0',
      );
      expect(
        filtered.map((d) => d.id).toList(),
        ['auto', 'pipewire/sink1', 'alsa/hw:0,0'],
      );
    });

    test('falls back to pulse sinks when pipewire is absent', () {
      final raw = [
        dev('auto', 'Default'),
        dev('pulse/sink-a', 'Pulse A'),
        dev('alsa/default', 'ALSA Default'),
        dev('openal', 'OpenAL'),
      ];

      final filtered = MediaKitPlayerService.filterLinuxAudioDevices(raw);
      expect(filtered.map((d) => d.id).toList(), ['auto', 'pulse/sink-a']);
    });

    test('filters generic backends and virtual ALSA PCMs on ALSA-only hosts', () {
      final raw = [
        dev('auto', 'Default'),
        dev('alsa/default', 'Default ALSA'),
        dev('alsa/hw:CARD=DAC,DEV=0', 'USB DAC'),
        dev('alsa/lavrate'),
        dev('alsa/samplerate'),
        dev('alsa/speexrate'),
        dev('alsa/speex'),
        dev('alsa/upmix'),
        dev('alsa/vdownmix'),
        dev('alsa/jack'),
        dev('alsa/oss'),
        dev('alsa/pipewire'),
        dev('alsa/usbstream:CARD=DAC'),
        dev('alsa/surround51:CARD=PCH'),
        dev('alsa/iec958:CARD=PCH,DEV=0'),
        dev('jack'),
        dev('openal'),
        dev('sdl'),
        dev('sndio'),
      ];

      final filtered = MediaKitPlayerService.filterLinuxAudioDevices(raw);
      expect(
        filtered.map((d) => d.id).toList(),
        ['auto', 'alsa/default', 'alsa/hw:CARD=DAC,DEV=0'],
      );
    });

    test('exposes clean direct ALSA hardware devices alongside PipeWire when includeDirectAlsa is true', () {
      final raw = [
        dev('auto', 'Default'),
        dev('pipewire/alsa_output.usb-DAC.analog-stereo', 'USB DAC'),
        dev('pulse/alsa_output.usb-DAC.analog-stereo', 'Pulse USB DAC'),
        dev('alsa/default', 'ALSA Default'),
        dev('alsa/sysdefault', 'Default Audio Device'),
        dev('alsa/sysdefault:CARD=Audio', 'USB Audio Default'),
        dev('alsa/pipewire', 'PipeWire Sound Server'),
        dev('alsa/lavrate', 'Lavrate'),
        dev('alsa/front:CARD=Audio,DEV=0', 'USB Audio Front'),
        dev('alsa/iec958:CARD=Audio,DEV=0', 'USB Audio S/PDIF'),
        dev('alsa/hdmi:CARD=NVidia,DEV=0', 'HDMI 0'),
        dev('alsa/hw:CARD=DAC,DEV=0', 'Direct DAC'),
        dev('alsa/surround51:CARD=Audio', 'Surround 5.1'),
        dev('alsa/usbstream:CARD=Audio', 'USB Stream'),
      ];

      final filtered = MediaKitPlayerService.filterLinuxAudioDevices(
        raw,
        includeDirectAlsa: true,
      );
      expect(
        filtered.map((d) => d.id).toList(),
        [
          'auto',
          'pipewire/alsa_output.usb-DAC.analog-stereo',
          'alsa/front:CARD=Audio,DEV=0',
          'alsa/iec958:CARD=Audio,DEV=0',
          'alsa/hdmi:CARD=NVidia,DEV=0',
          'alsa/hw:CARD=DAC,DEV=0',
        ],
      );
      expect(
        filtered[2].description,
        'ALSA: USB Audio Front',
      );
    });
  });

  group('MediaKitPlayerService linear volume-gain ReplayGain', () {
    PlaybackTrackSource rgSource(
      String id, {
      double? trackGain,
      double? trackPeak,
    }) => PlaybackTrackSource(
      uid: 'uid-$id',
      track: Track(
        id: id,
        title: 'RG Track $id',
        artist: 'Artist',
        album: 'Album',
        duration: 200,
        replayGain: ReplayGainInfo(
          trackGain: trackGain,
          trackPeak: trackPeak,
        ),
      ),
      uri: 'https://example.test/stream/$id',
      quality: const ResolvedQuality(
        source: PlaybackSource.stream,
        effectiveFormat: 'flac',
        effectiveBitrate: 0,
        requestFormat: 'raw',
        requestMaxBitRate: null,
      ),
    );

    test('applies server ReplayGain via linear dB volume-gain instead of cubic volume', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.setVolume(0.8);
      await service.setReplayGain(ReplayGainMode.track, preAmpDb: 0.0);
      await service.openPlaylist(
        [rgSource('1', trackGain: -7.5, trackPeak: 0.98)],
        initialIndex: 0,
        play: true,
      );

      expect(native.properties['replaygain'], 'no');
      expect(native.properties['volume-gain'], '-7.50');
      expect(fakePlayer.lastVolume, closeTo(80.0, 0.01));

      // Widened preamp range (-12..+12 dB) works beyond old +6 dB cap.
      await service.setReplayGain(ReplayGainMode.track, preAmpDb: 10.0);
      // -7.5 + 10.0 = +2.5 dB, capped by peak 0.98 -> 20*log10(1/0.98) = +0.175 dB
      expect(double.parse(native.properties['volume-gain']!), closeTo(0.18, 0.02));
      expect(fakePlayer.lastVolume, closeTo(80.0, 0.01));

      // Turning ReplayGain off resets volume-gain to 0.
      await service.setReplayGain(ReplayGainMode.off);
      expect(native.properties['replaygain'], 'no');
      expect(native.properties['volume-gain'], '0');
      expect(fakePlayer.lastVolume, closeTo(80.0, 0.01));
    });

    test('resets volume-gain to 0 when track lacks server ReplayGain metadata', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.setReplayGain(ReplayGainMode.track, preAmpDb: -10.0);
      await service.openPlaylist(
        [
          rgSource('1', trackGain: -6.0, trackPeak: 1.0),
          _losslessSource('2'),
        ],
        initialIndex: 0,
        play: true,
      );
      expect(native.properties['volume-gain'], '-16.00');

      await service.jumpToIndex(1);
      await Future<void>.delayed(Duration.zero);
      expect(native.properties['volume-gain'], '0');
      expect(native.properties['replaygain'], 'track');
      expect(native.properties['replaygain-preamp'], '-10.0');
    });
  });

  group('MediaKitPlayerService replaceSourceAt and serialized jumpToIndex', () {
    test('replaceSourceAt removes old source even if playlist.index is stale', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.openPlaylist(
        [_losslessSource('1'), _losslessSource('2'), _losslessSource('3')],
        initialIndex: 0,
        play: true,
      );

      // Simulate stale playlist.index pointing at index+1 (2) right after move.
      fakePlayer.staleIndexAfterMove = 2;
      final refreshed = PlaybackTrackSource(
        uid: 'uid-2',
        track: _losslessSource('2').track,
        uri: 'https://example.test/stream/2?refreshed=1',
        quality: _losslessSource('2').quality,
      );

      await service.replaceSourceAt(1, refreshed);

      expect(fakePlayer.medias.length, 3);
      expect(
        fakePlayer.medias.map((m) => m.extras?['uid']).toList(),
        ['uid-1', 'uid-2', 'uid-3'],
      );
      expect(fakePlayer.medias[1].uri, contains('refreshed=1'));
    });

    test('jumpToIndex serializes behind in-flight replaceSourceAt', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.openPlaylist(
        [_losslessSource('1'), _losslessSource('2'), _losslessSource('3')],
        initialIndex: 0,
        play: true,
      );

      final gate = Completer<void>();
      fakePlayer.moveGate = gate;

      final refreshed = PlaybackTrackSource(
        uid: 'uid-2',
        track: _losslessSource('2').track,
        uri: 'https://example.test/stream/2?refreshed=1',
        quality: _losslessSource('2').quality,
      );

      final replaceFut = service.replaceSourceAt(1, refreshed);
      final jumpFut = service.jumpToIndex(1);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fakePlayer.lastJumpedIndex, isNull);

      gate.complete();
      await Future.wait([replaceFut, jumpFut]);

      final removeIdx = native.events.indexOf('remove:2');
      final jumpIdx = native.events.indexOf('jump:1');
      expect(removeIdx, greaterThanOrEqualTo(0));
      expect(jumpIdx, greaterThan(removeIdx));
      expect(fakePlayer.medias.length, 3);
      expect(fakePlayer.lastJumpedIndex, 1);
    });

    test('coalesces rapid queued jumpToIndex calls to only execute the latest index', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.openPlaylist(
        [
          _losslessSource('1'),
          _losslessSource('2'),
          _losslessSource('3'),
          _losslessSource('4'),
        ],
        initialIndex: 0,
        play: true,
      );

      final gate = Completer<void>();
      fakePlayer.moveGate = gate;

      final refreshed = PlaybackTrackSource(
        uid: 'uid-2',
        track: _losslessSource('2').track,
        uri: 'https://example.test/stream/2?refreshed=1',
        quality: _losslessSource('2').quality,
      );

      // Hold the mutation queue open with an in-flight replaceSourceAt, then
      // queue 3 rapid jumps behind it; only the final jump (index 3) should run.
      final replaceFut = service.replaceSourceAt(1, refreshed);
      final j1 = service.jumpToIndex(1);
      final j2 = service.jumpToIndex(2);
      final j3 = service.jumpToIndex(3);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      gate.complete();
      await Future.wait([replaceFut, j1, j2, j3]);

      final jumpEvents =
          native.events.where((e) => e.startsWith('jump:')).toList();
      expect(jumpEvents, equals(['jump:3']));
      expect(fakePlayer.lastJumpedIndex, 3);
    });
  });

  group('MediaKitPlayerService track-load buffering & diagnostics', () {
    test('reconcileQueueKeepingCurrent index shift does not falsely re-enter buffering', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(
        nativePlatform: native,
        duration: const Duration(seconds: 240),
      );
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      final bufferingEvents = <bool>[];
      final sub = service.bufferingStream.listen(bufferingEvents.add);
      addTearDown(sub.cancel);

      final s1 = _losslessSource('1');
      final s2 = _losslessSource('2');
      final s3 = _losslessSource('3');
      await service.openPlaylist([s1, s2, s3], initialIndex: 0, play: true);
      fakePlayer.playing = true;
      fakePlayer._stream.playingCtrl.add(true);
      await Future<void>.delayed(Duration.zero);
      expect(service.buffering, isTrue);

      // Playback starts advancing -> awaiting track load clears.
      fakePlayer.position = const Duration(seconds: 5);
      fakePlayer._stream.positionCtrl.add(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      expect(service.buffering, isFalse);
      bufferingEvents.clear();

      // Reconcile queue moving active track s1 from index 0 to index 2.
      await service.reconcileQueueKeepingCurrent([s2, s3, s1], 2);
      // Simulate mpv emitting the shifted playlist index for the same track.
      fakePlayer._index = 2;
      fakePlayer._stream.playlistCtrl.add(fakePlayer.state.playlist);
      await Future<void>.delayed(Duration.zero);

      expect(service.buffering, isFalse);
      expect(bufferingEvents, isEmpty);
    });

    test('switchingOffset clears awaitingTrackLoad if position already advanced while suppressed', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(
        nativePlatform: native,
        duration: const Duration(seconds: 240),
      );
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      final offsetSource = PlaybackTrackSource(
        uid: 'uid-offset',
        track: _losslessSource('1').track,
        uri: 'https://example.test/stream/1?timeOffset=30',
        quality: _losslessSource('1').quality,
        startOffset: const Duration(seconds: 30),
      );

      // Simulate player reporting position > 0 during open while events are suppressed.
      fakePlayer.playing = true;
      fakePlayer.position = const Duration(milliseconds: 250);
      fakePlayer._stream.playingCtrl.add(true);

      await service.openPlaylist([offsetSource], initialIndex: 0, play: true);
      await Future<void>.delayed(Duration.zero);

      expect(service.buffering, isFalse);
    });

    test('attachLogger records libmpv path, redacted openPlaylist, and mpv warnings', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      final logger = _RecordingAppLogger();
      service.attachLogger(logger);

      expect(
        logger.infoMessages.any((m) => m.contains('Logger attached') && m.contains('libmpv=')),
        isTrue,
      );

      final secretSrc = PlaybackTrackSource(
        uid: 'uid-secret',
        track: _losslessSource('1').track,
        uri: 'https://music.example.test:8443/rest/stream.view?u=alice&t=SECRET_TOKEN&s=SALT',
        quality: _losslessSource('1').quality,
      );
      await service.openPlaylist([secretSrc], initialIndex: 0, play: true);

      final openLog = logger.infoMessages.firstWhere(
        (m) => m.contains('openPlaylist start'),
      );
      expect(openLog, contains('https://music.example.test:8443/rest/stream.view'));
      expect(openLog, isNot(contains('SECRET_TOKEN')));
      expect(openLog, isNot(contains('SALT')));
      expect(
        logger.infoMessages.any((m) => m.contains('openPlaylist ready')),
        isTrue,
      );

      // Real mpv warnings are logged; benign amerge / plaintext playlist warns are suppressed.
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'playlist',
          level: 'warn',
          text: 'Reading plaintext playlist.',
        ),
      );
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'ffmpeg',
          level: 'warn',
          text: 'Parsed_amerge_12: No channel layout for input 2',
        ),
      );
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'curl',
          level: 'warn',
          text: 'TLS handshake slow or retried',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        logger.warnMessages,
        contains('[media_kit] mpv[warn](curl): TLS handshake slow or retried'),
      );
      expect(
        logger.warnMessages.any((m) => m.contains('Parsed_amerge_12')),
        isFalse,
      );
      expect(
        logger.warnMessages.any((m) => m.contains('Reading plaintext playlist')),
        isFalse,
      );
    });

    test('filters benign macOS media_kit _setProperty(osc) error noise while keeping real errors', () async {
      final logger = _RecordingAppLogger();
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(
        player: fakePlayer,
        logger: logger,
      );
      addTearDown(service.dispose);

      // Benign macOS audio-only libmpv osc property error should be suppressed.
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'media_kit',
          level: 'error',
          text: 'error: property not found _setProperty(osc, 1)',
        ),
      );
      // Other media_kit errors and real libmpv errors/fatals must still be logged.
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'media_kit',
          level: 'error',
          text: 'error: audio device initialization failed',
        ),
      );
      fakePlayer._stream.logCtrl.add(
        const PlayerLog(
          prefix: 'ao/coreaudio',
          level: 'fatal',
          text: 'CoreAudio output disconnected',
        ),
      );

      await Future<void>.delayed(Duration.zero);

      expect(
        logger.errorMessages.any((m) => m.contains('_setProperty(osc')),
        isFalse,
      );
      expect(
        logger.errorMessages,
        contains(
          '[media_kit] mpv[error](media_kit): error: audio device initialization failed',
        ),
      );
      expect(
        logger.errorMessages,
        contains(
          '[media_kit] mpv[fatal](ao/coreaudio): CoreAudio output disconnected',
        ),
      );
    });

    test('skips redundant startup and pre-openPlaylist IPC calls when settings are unchanged', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      // Wait for initial _configureNetworkProperties to finish.
      await Future<void>.delayed(Duration.zero);
      native.events.clear();

      // Default settings before first openPlaylist must not trigger redundant
      // mpv property/filter/device/replaygain writes.
      await service.setAudioDevice(AudioOutputDevice.auto.id);
      await service.setEqualizer(const EqualizerConfig.flat());
      await service.setRepeatMode(RepeatMode.off);
      await service.setGapless(true);
      await service.setPlaybackSpeed(1.0);
      await service.setReplayGain(ReplayGainMode.auto, preAmpDb: 0.0);

      expect(native.events, isEmpty);

      // Opening the first playlist applies ReplayGain & opens cleanly.
      await service.openPlaylist([_losslessSource('1')], initialIndex: 0, play: true);
      expect(native.events, contains('open'));
    });

    test('preempts in-flight appendSources when a new openPlaylist arrives', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.openPlaylist([_losslessSource('old-0')], initialIndex: 0, play: true);
      native.events.clear();

      // Pause inside the first add() of a background appendSources chunk.
      final gate = Completer<void>();
      fakePlayer.addGate = gate;
      final appendFuture = service.appendSources([
        _losslessSource('old-1'),
        _losslessSource('old-2'),
        _losslessSource('old-3'),
      ]);

      // Wait until the first add() is in flight, then start a new playlist.
      await Future<void>.delayed(Duration.zero);
      final openFuture = service.openPlaylist(
        [_losslessSource('new-0')],
        initialIndex: 0,
        play: true,
      );

      // Release the blocked add() and wait for both operations to settle.
      fakePlayer.addGate = null;
      gate.complete();
      await Future.wait<void>([appendFuture, openFuture]);

      // Remaining stale appends (old-2, old-3) must be aborted rather than
      // running before the new playlist opens.
      expect(native.events, contains('add:uid-old-1'));
      expect(native.events, isNot(contains('add:uid-old-2')));
      expect(native.events, isNot(contains('add:uid-old-3')));
      expect(native.events, contains('open'));
      expect(fakePlayer.medias.map((m) => m.extras?['uid']).toList(), ['uid-new-0']);
    });

    test('skips superseded openPlaylist calls during rapid queue switches', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.openPlaylist([_losslessSource('seed')], initialIndex: 0, play: true);
      native.events.clear();

      // Block the mutation queue behind an active appendSources call.
      final gate = Completer<void>();
      fakePlayer.addGate = gate;
      final appendFuture = service.appendSources([_losslessSource('bg-1')]);
      await Future<void>.delayed(Duration.zero);

      // Queue two rapid openPlaylist calls while the lock is held.
      final firstOpen = service.openPlaylist([_losslessSource('stale')], initialIndex: 0, play: true);
      final secondOpen = service.openPlaylist([_losslessSource('winner')], initialIndex: 0, play: true);

      fakePlayer.addGate = null;
      gate.complete();
      await Future.wait<void>([appendFuture, firstOpen, secondOpen]);

      // Only the latest openPlaylist should actually invoke _player.open.
      expect(native.events.where((e) => e == 'open').length, 1);
      expect(fakePlayer.medias.map((m) => m.extras?['uid']).toList(), ['uid-winner']);
    });

    test('setReplayGain with deferApply skips redundant mpv writes for outgoing track before openPlaylist', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native);
      final service = MediaKitPlayerService(player: fakePlayer);
      addTearDown(service.dispose);

      await service.setReplayGain(ReplayGainMode.track, preAmpDb: 0.0);
      await service.openPlaylist(
        [
          PlaybackTrackSource(
            uid: 't-old',
            track: const Track(
              id: 't-old',
              title: 'Old',
              replayGain: ReplayGainInfo(trackGain: -3.0),
            ),
            uri: 'https://example.com/stream?id=t-old',
            quality: const ResolvedQuality(
              source: PlaybackSource.stream,
              effectiveFormat: 'flac',
              effectiveBitrate: 0,
              requestFormat: 'raw',
              requestMaxBitRate: null,
            ),
          ),
        ],
        initialIndex: 0,
        play: true,
      );
      native.events.clear();

      // Switching preferAlbum right before openPlaylist with deferApply: true
      // must NOT emit mpv property writes for the outgoing track.
      await service.setReplayGain(
        ReplayGainMode.auto,
        preAmpDb: 1.5,
        preferAlbum: true,
        deferApply: true,
      );
      expect(native.events, isEmpty);

      // The subsequent openPlaylist applies the new ReplayGain settings once
      // for the incoming track before calling open().
      await service.openPlaylist(
        [
          PlaybackTrackSource(
            uid: 't-new',
            track: const Track(
              id: 't-new',
              title: 'New',
              replayGain: ReplayGainInfo(trackGain: -5.0, albumGain: -8.0),
            ),
            uri: 'https://example.com/stream?id=t-new',
            quality: const ResolvedQuality(
              source: PlaybackSource.stream,
              effectiveFormat: 'flac',
              effectiveBitrate: 0,
              requestFormat: 'raw',
              requestMaxBitRate: null,
            ),
          ),
        ],
        initialIndex: 0,
        play: true,
      );
      expect(native.properties['volume-gain'], '-6.50');
      expect(native.events, contains('open'));
    });
  });

  group('MediaKitPlayerService bit-perfect / exclusive mode', () {
    test('bypasses software EQ, DSP, visualizer, ReplayGain, speed, and crossfade and reloads AO', () async {
      final native = _FakeNativePlayer();
      final fakePlayer = _FakeDirectStreamPlayer(nativePlatform: native)
        ..fakeAudioDevices = [
          AudioDevice.auto(),
          const AudioDevice('pipewire/sink-main', 'USB Speakers'),
          const AudioDevice('alsa/front:CARD=Audio,DEV=0', 'USB Audio Front'),
        ];
      final service = MediaKitPlayerService(
        player: fakePlayer,
        standbyPlayerFactory: () => _FakeDirectStreamPlayer(
          nativePlatform: _FakeNativePlayer(),
        ),
      );
      addTearDown(service.dispose);

      // Enable EQ, ReplayGain, and 1.25x playback speed first.
      await service.setEqualizer(
        const EqualizerConfig.flat().copyWith(enabled: true, preampDb: -3.0),
      );
      await service.setReplayGain(ReplayGainMode.track, preAmpDb: 0.0);
      await service.setPlaybackSpeed(1.25);
      await service.openPlaylist(
        [
          PlaybackTrackSource(
            uid: 'uid-rg',
            track: const Track(
              id: 'rg-1',
              title: 'RG Track',
              replayGain: ReplayGainInfo(trackGain: -6.0, trackPeak: 0.99),
            ),
            uri: 'https://example.test/stream/rg-1',
            quality: const ResolvedQuality(
              source: PlaybackSource.stream,
              effectiveFormat: 'flac',
              effectiveBitrate: 0,
              requestFormat: 'raw',
              requestMaxBitRate: null,
            ),
          ),
        ],
        initialIndex: 0,
        play: true,
      );

      expect(native.properties['af'], isNotEmpty);
      expect(native.properties['volume-gain'], '-6.00');
      expect(fakePlayer.lastRate, closeTo(1.25, 0.001));
      expect(service.supportsDualDeckCrossfade, isTrue);

      // Enable Exclusive / bit-perfect mode.
      await service.setDspConfig(
        const AudioDspConfig(audioExclusiveMode: true, monoDownmix: true),
      );

      expect(native.properties['af'], '');
      expect(native.properties['replaygain'], 'no');
      expect(native.properties['volume-gain'], '0');
      expect(native.properties['gapless-audio'], 'weak');
      expect(fakePlayer.lastRate, closeTo(1.0, 0.001));
      expect(service.supportsDualDeckCrossfade, isFalse);
      expect(
        native.commands,
        contains(equals(const ['ao-reload'])),
      );
      // Crossfade attenuation is ignored in bit-perfect mode.
      await service.setCrossfadeMultiplier(0.35);
      expect(fakePlayer.lastVolume, closeTo(100.0, 0.01));

      // On Linux PipeWire (`auto`), audio-exclusive stays `no` until a direct
      // ALSA hardware device is selected, then switches to `yes` BEFORE device open.
      expect(native.properties['audio-exclusive'], 'no');
      native.events.clear();
      await service.setAudioDevice('alsa/front:CARD=Audio,DEV=0');
      expect(native.properties['audio-exclusive'], 'yes');
      expect(native.properties['alsa-resample'], 'no');
      final setExclIdx = native.events.indexOf('setProperty:audio-exclusive=yes');
      final setDevIdx = native.events.indexOf(
        'setAudioDevice:alsa/front:CARD=Audio,DEV=0',
      );
      expect(setExclIdx, greaterThanOrEqualTo(0));
      expect(setDevIdx, greaterThan(setExclIdx));

      // Switching back to `auto` on PipeWire clears `audio-exclusive=no` BEFORE
      // opening PipeWire so WirePlumber never rejects the stream.
      native.readableProperties['current-ao'] = 'alsa';
      native.events.clear();
      await service.setAudioDevice('auto');
      expect(native.properties['audio-exclusive'], 'no');
      expect(native.properties['alsa-resample'], 'yes');
      final clearExclIdx = native.events.indexOf('setProperty:audio-exclusive=no');
      final setAutoIdx = native.events.indexOf('setAudioDevice:auto');
      expect(clearExclIdx, greaterThanOrEqualTo(0));
      expect(setAutoIdx, greaterThan(clearExclIdx));

      // Disabling exclusive mode restores EQ/DSP filter chain, ReplayGain,
      // playback speed, gapless=yes, dual-deck crossfade, and reloads AO.
      native.commands.clear();
      await service.setDspConfig(
        const AudioDspConfig(audioExclusiveMode: false, monoDownmix: true),
      );
      expect(native.properties['af'], isNotEmpty);
      expect(native.properties['volume-gain'], '-6.00');
      expect(native.properties['gapless-audio'], 'yes');
      expect(fakePlayer.lastRate, closeTo(1.25, 0.001));
      expect(service.supportsDualDeckCrossfade, isTrue);
      expect(native.commands, contains(equals(const ['ao-reload'])));
    });
  });
}
