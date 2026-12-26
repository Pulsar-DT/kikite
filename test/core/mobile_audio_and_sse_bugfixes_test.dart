import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart' as asvc;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart' as ja;
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/mobile_audio_player_service.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/mobile/android_auto_service.dart';
import 'package:kikite/core/sessions/session_sse_client_io.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

class _FakeAudioPlayer implements ja.AudioPlayer {
  final StreamController<bool> playingCtrl = StreamController<bool>.broadcast();
  final StreamController<Duration> positionCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> durationCtrl =
      StreamController<Duration?>.broadcast();
  final StreamController<Duration> bufferedPositionCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<ja.ProcessingState> processingStateCtrl =
      StreamController<ja.ProcessingState>.broadcast();
  final StreamController<ja.PlaybackEvent> playbackEventCtrl =
      StreamController<ja.PlaybackEvent>.broadcast();
  final StreamController<int?> currentIndexCtrl =
      StreamController<int?>.broadcast();
  final StreamController<ja.PlayerState> playerStateCtrl =
      StreamController<ja.PlayerState>.broadcast();
  final StreamController<ja.IcyMetadata?> icyMetadataCtrl =
      StreamController<ja.IcyMetadata?>.broadcast();
  final StreamController<int?> androidAudioSessionIdCtrl =
      StreamController<int?>.broadcast();

  bool _playing = false;
  ja.ProcessingState _processingState = ja.ProcessingState.ready;
  Duration _position = Duration.zero;
  final Duration _bufferedPosition = Duration.zero;
  double _speed = 1.0;
  double _volume = 1.0;
  int? _currentIndex = 0;
  int? _androidAudioSessionId;
  ja.LoopMode _loopMode = ja.LoopMode.off;
  List<ja.IndexedAudioSource> _sequence = const [];
  ja.PlaybackEvent _playbackEvent = ja.PlaybackEvent(currentIndex: 0);

  void setAndroidAudioSessionId(int? sid) {
    _androidAudioSessionId = sid;
    androidAudioSessionIdCtrl.add(sid);
  }

  void setSequence(
    List<ja.IndexedAudioSource> sources, {
    int? currentIndex = 0,
  }) {
    _sequence = sources;
    _currentIndex = currentIndex;
    _playbackEvent = ja.PlaybackEvent(currentIndex: currentIndex);
  }

  void emitPlaying(bool value) {
    _playing = value;
    playingCtrl.add(value);
  }

  void emitPlaybackEvent(ja.PlaybackEvent event) {
    _playbackEvent = event;
    _currentIndex = event.currentIndex;
    playbackEventCtrl.add(event);
  }

  void emitCurrentIndex(int? index) {
    _currentIndex = index;
    _playbackEvent = ja.PlaybackEvent(currentIndex: index);
    currentIndexCtrl.add(index);
  }

  @override
  bool get playing => _playing;

  @override
  ja.ProcessingState get processingState => _processingState;

  @override
  Duration get position => _position;

  @override
  Duration get bufferedPosition => _bufferedPosition;

  @override
  double get speed => _speed;

  @override
  double get volume => _volume;

  @override
  int? get currentIndex => _currentIndex;

  @override
  int? get androidAudioSessionId => _androidAudioSessionId;

  @override
  Stream<int?> get androidAudioSessionIdStream =>
      androidAudioSessionIdCtrl.stream;

  @override
  ja.LoopMode get loopMode => _loopMode;

  @override
  List<ja.IndexedAudioSource> get sequence => _sequence;

  @override
  List<ja.AudioSource> get audioSources => _sequence;

  @override
  ja.SequenceState get sequenceState => ja.SequenceState(
    sequence: _sequence,
    currentIndex: _currentIndex,
    shuffleIndices: List<int>.generate(_sequence.length, (i) => i),
    shuffleModeEnabled: false,
    loopMode: ja.LoopMode.off,
  );

  @override
  ja.PlaybackEvent get playbackEvent => _playbackEvent;

  @override
  Stream<bool> get playingStream => playingCtrl.stream;

  @override
  Stream<Duration> get positionStream => positionCtrl.stream;

  @override
  Stream<Duration?> get durationStream => durationCtrl.stream;

  @override
  Stream<Duration> get bufferedPositionStream => bufferedPositionCtrl.stream;

  @override
  Stream<ja.ProcessingState> get processingStateStream =>
      processingStateCtrl.stream;

  @override
  Stream<ja.PlaybackEvent> get playbackEventStream => playbackEventCtrl.stream;

  @override
  Stream<int?> get currentIndexStream => currentIndexCtrl.stream;

  @override
  Stream<ja.PlayerState> get playerStateStream => playerStateCtrl.stream;

  @override
  Stream<ja.IcyMetadata?> get icyMetadataStream => icyMetadataCtrl.stream;

  @override
  Future<void> pause() async {
    emitPlaying(false);
    emitPlaybackEvent(ja.PlaybackEvent(currentIndex: _currentIndex));
    emitCurrentIndex(_currentIndex);
  }

  final List<String> callLog = [];
  bool? lastPreload;
  Completer<void>? setAudioSourcesGate;

  @override
  Future<void> play() async {
    callLog.add('play');
    emitPlaying(true);
    emitPlaybackEvent(ja.PlaybackEvent(currentIndex: _currentIndex));
  }

  @override
  Future<void> stop() async {
    callLog.add('stop');
    _playing = false;
    _processingState = ja.ProcessingState.idle;
  }

  @override
  Future<void> setVolume(double volume) async {
    callLog.add('setVolume:${volume.toStringAsFixed(2)}');
    _volume = volume;
  }

  @override
  Future<void> setSpeed(double speed) async {
    callLog.add('setSpeed:${speed.toStringAsFixed(2)}');
    _speed = speed;
  }

  @override
  Future<void> setLoopMode(ja.LoopMode mode) async {
    _loopMode = mode;
    callLog.add('setLoopMode:${mode.name}');
  }

  @override
  Future<Duration?> setAudioSources(
    List<ja.AudioSource> audioSources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ja.ShuffleOrder? shuffleOrder,
  }) async {
    final gate = setAudioSourcesGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    lastPreload = preload;
    callLog.add('setAudioSources:preload=$preload');
    setSequence(
      audioSources.whereType<ja.IndexedAudioSource>().toList(growable: false),
      currentIndex: initialIndex ?? 0,
    );
    _position = initialPosition ?? Duration.zero;
    emitCurrentIndex(_currentIndex);
    return const Duration(seconds: 180);
  }

  @override
  Future<void> addAudioSource(ja.AudioSource child) async {
    await addAudioSources([child]);
  }

  @override
  Future<void> insertAudioSource(int index, ja.AudioSource child) async {
    await insertAudioSources(index, [child]);
  }

  @override
  Future<void> removeAudioSourceAt(int index) async {
    await removeAudioSourceRange(index, index + 1);
  }

  @override
  Future<void> moveAudioSource(int currentIndex, int newIndex) async {
    final next = List<ja.IndexedAudioSource>.of(_sequence);
    final moved = next.removeAt(currentIndex);
    next.insert(newIndex, moved);
    _sequence = next;
  }

  @override
  Future<void> addAudioSources(List<ja.AudioSource> children) async {
    _sequence = [
      ..._sequence,
      ...children.whereType<ja.IndexedAudioSource>(),
    ];
  }

  @override
  Future<void> insertAudioSources(int index, List<ja.AudioSource> children) async {
    final next = List<ja.IndexedAudioSource>.of(_sequence);
    final inserted = children.whereType<ja.IndexedAudioSource>().toList();
    next.insertAll(index.clamp(0, next.length), inserted);
    _sequence = next;
    if (_currentIndex != null && _currentIndex! >= index) {
      _currentIndex = _currentIndex! + inserted.length;
      emitCurrentIndex(_currentIndex);
    }
  }

  @override
  Future<void> removeAudioSourceRange(int start, int end) async {
    final next = List<ja.IndexedAudioSource>.of(_sequence);
    next.removeRange(start, end);
    _sequence = next;
    if (_currentIndex != null) {
      if (_currentIndex! >= end) {
        _currentIndex = _currentIndex! - (end - start);
      } else if (_currentIndex! >= start) {
        _currentIndex = next.isEmpty ? null : start.clamp(0, next.length - 1);
      }
      emitCurrentIndex(_currentIndex);
    }
  }

  @override
  Future<void> clearAudioSources() async {
    setSequence(const [], currentIndex: null);
  }

  @override
  Future<void> dispose() async {
    await playingCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await bufferedPositionCtrl.close();
    await processingStateCtrl.close();
    await playbackEventCtrl.close();
    await currentIndexCtrl.close();
    await playerStateCtrl.close();
    await icyMetadataCtrl.close();
    await androidAudioSessionIdCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DummyBrowseDelegate implements AndroidAutoBrowseDelegate {
  @override
  Future<List<asvc.MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async => const [];

  @override
  Future<asvc.MediaItem?> getMediaItem(String mediaId) async => null;

  @override
  Future<void> handleCustomAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {}

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {}

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {}

  @override
  Future<List<asvc.MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RealHttpOverrides extends HttpOverrides {}

class _FailingOnCancelHttpClient extends http.BaseClient {
  _FailingOnCancelHttpClient(this.errorOnCancel);

  final Object errorOnCancel;
  late StreamController<List<int>> _bodyCtrl;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    _bodyCtrl = StreamController<List<int>>(
      onCancel: () {
        throw errorOnCancel;
      },
    );
    _bodyCtrl.add(utf8.encode('event: ping\ndata: {"serverNowMs":1000}\n\n'));
    return http.StreamedResponse(_bodyCtrl.stream, 200);
  }

  @override
  void close() {
    closed = true;
    if (!_bodyCtrl.isClosed) {
      if (_bodyCtrl.hasListener) {
        _bodyCtrl.addError(errorOnCancel);
      }
      unawaited(_bodyCtrl.close());
    }
  }
}

asvc.MediaControl? _favoriteControl(asvc.PlaybackState state) {
  for (final c in state.controls) {
    if (c.customAction?.name == AndroidAutoCustomActions.toggleFavorite) {
      return c;
    }
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Android MediaSession Favorite custom action stability', () {
    test(
      'keeps Unfavorite custom action after Pause even when engine emits stale tag',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        addTearDown(() => handler.shutdown());
        handler.setBrowseDelegate(_DummyBrowseDelegate());

        final staleTag0 = const asvc.MediaItem(
          id: 'track-1',
          title: 'Song One',
          artist: 'Artist A',
          extras: {'uid': 'uid-1', 'starred': false},
        );
        final source0 = ja.AudioSource.uri(
          Uri.parse('https://example.com/t1.flac'),
          tag: staleTag0,
        );
        fakePlayer.setSequence([source0], currentIndex: 0);
        handler.setActiveMediaItem(staleTag0);
        fakePlayer.emitPlaying(true);
        fakePlayer.emitCurrentIndex(0);
        await Future<void>.delayed(Duration.zero);

        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Favorite',
        );

        // User taps Heart -> MediaSession switches to Unfavorite.
        handler.setTrackStarredOverride('track-1', true);
        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Unfavorite',
        );

        // User taps Pause -> engine emits playing=false, playbackEvent, and
        // redundant currentIndex=0 referencing the stale AudioSource.tag.
        await fakePlayer.pause();
        await Future<void>.delayed(Duration.zero);

        expect(handler.playbackState.value.playing, isFalse);
        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Unfavorite',
        );

        // Even if setActiveMediaItem is invoked directly from an engine tag
        // for the same item, starred state must not revert.
        handler.setActiveMediaItem(staleTag0, fromEngineTag: true);
        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Unfavorite',
        );
      },
    );

    test(
      'preserves updated starred state when skipping away and back to a track',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        addTearDown(() => handler.shutdown());
        handler.setBrowseDelegate(_DummyBrowseDelegate());

        final tag0 = const asvc.MediaItem(
          id: 'track-1',
          title: 'Song One',
          extras: {'uid': 'uid-1', 'starred': false},
        );
        final tag1 = const asvc.MediaItem(
          id: 'track-2',
          title: 'Song Two',
          extras: {'uid': 'uid-2', 'starred': false},
        );
        fakePlayer.setSequence([
          ja.AudioSource.uri(
            Uri.parse('https://example.com/t1.flac'),
            tag: tag0,
          ),
          ja.AudioSource.uri(
            Uri.parse('https://example.com/t2.flac'),
            tag: tag1,
          ),
        ], currentIndex: 0);

        handler.setActiveMediaItem(tag0);
        fakePlayer.emitCurrentIndex(0);
        await Future<void>.delayed(Duration.zero);

        // Star track-1, skip to track-2, then skip back to track-1.
        handler.setTrackStarredOverride('track-1', true);
        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Unfavorite',
        );

        fakePlayer.emitCurrentIndex(1);
        await Future<void>.delayed(Duration.zero);
        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Favorite',
        );

        fakePlayer.emitCurrentIndex(0);
        await Future<void>.delayed(Duration.zero);
        expect(
          _favoriteControl(handler.playbackState.value)?.label,
          'Unfavorite',
        );
      },
    );
  });

  group('Engine index transition & MediaSession deduplication', () {
    test(
      'deduplicates repeated (index, uid) emissions and resets on stop/openPlaylist',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        final emittedIndexEvents = <EngineIndexEvent>[];
        final emittedMediaItems = <asvc.MediaItem?>[];
        final idxSub = handler.indexStream.listen(emittedIndexEvents.add);
        final mediaSub = handler.mediaItem.listen(emittedMediaItems.add);
        addTearDown(() async {
          await idxSub.cancel();
          await mediaSub.cancel();
        });

        final tag0 = const asvc.MediaItem(
          id: 'track-1',
          title: 'Song One',
          extras: {'uid': 'uid-1', 'starred': false},
        );
        final tag1 = const asvc.MediaItem(
          id: 'track-2',
          title: 'Song Two',
          extras: {'uid': 'uid-2', 'starred': false},
        );
        fakePlayer.setSequence([
          ja.AudioSource.uri(
            Uri.parse('https://example.com/t1.flac'),
            tag: tag0,
          ),
          ja.AudioSource.uri(
            Uri.parse('https://example.com/t2.flac'),
            tag: tag1,
          ),
        ], currentIndex: 0);

        await Future<void>.delayed(Duration.zero);
        emittedMediaItems.clear();
        for (var i = 0; i < 10; i++) {
          fakePlayer.emitCurrentIndex(0);
        }
        await Future<void>.delayed(Duration.zero);

        expect(emittedIndexEvents, hasLength(1));
        expect(emittedIndexEvents.single.index, 0);
        expect(emittedIndexEvents.single.uid, 'uid-1');
        expect(emittedMediaItems.whereType<asvc.MediaItem>(), hasLength(1));

        // Transitioning to a different (index, uid) emits normally.
        fakePlayer.emitCurrentIndex(1);
        fakePlayer.emitCurrentIndex(1);
        await Future<void>.delayed(Duration.zero);

        expect(emittedIndexEvents, hasLength(2));
        expect(emittedIndexEvents.last.index, 1);
        expect(emittedIndexEvents.last.uid, 'uid-2');
        expect(emittedMediaItems.whereType<asvc.MediaItem>(), hasLength(2));

        // stop() resets deduplication so the same (index, uid) can emit again.
        await service.stop();
        fakePlayer.emitCurrentIndex(1);
        await Future<void>.delayed(Duration.zero);

        expect(emittedIndexEvents, hasLength(3));
        expect(emittedIndexEvents.last.index, 1);
        expect(emittedIndexEvents.last.uid, 'uid-2');

        // openPlaylist with empty queue resets tracking, and opening a new
        // playlist emits once without duplicating mediaItem updates.
        await service.openPlaylist(const []);
        const newTrack = Track(id: 'track-new', title: 'New Track');
        await service.openPlaylist([
          PlaybackTrackSource(
            uid: 'uid-new',
            track: newTrack,
            uri: 'https://example.com/new.flac',
            quality: resolveEffectiveQuality(AudioQualityPreset.max, newTrack),
          ),
        ], play: false);
        for (var i = 0; i < 5; i++) {
          fakePlayer.emitCurrentIndex(0);
        }
        await Future<void>.delayed(Duration.zero);

        expect(emittedIndexEvents.last.index, 0);
        expect(emittedIndexEvents.last.uid, 'uid-new');
        expect(
          emittedIndexEvents.where((e) => e.uid == 'uid-new'),
          hasLength(1),
        );
      },
    );
  });

  group('SSE disconnect cleanup error handling', () {
    test(
      'openSessionSseStream closes live HTTP SSE connection without unhandled zone errors',
      () async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          server.listen((req) {
            req.response.statusCode = HttpStatus.ok;
            req.response.bufferOutput = false;
            req.response.headers.set(
              HttpHeaders.contentTypeHeader,
              'text/event-stream',
            );
            req.response.write('event: ping\ndata: {"serverNowMs":12345}\n\n');
            unawaited(req.response.flush());
          });
          addTearDown(() async {
            await server.close(force: true);
          });

          final uncaught = <Object>[];
          final done = Completer<void>();
          unawaited(
            runZonedGuarded(
              () async {
                try {
                  final uri = Uri.parse(
                    'http://${server.address.address}:${server.port}/events',
                  );
                  final gotEvent = Completer<SessionSseEvent>();
                  final sub = openSessionSseStream(uri).listen(
                    (event) {
                      if (!gotEvent.isCompleted) gotEvent.complete(event);
                    },
                    onError: (Object err, StackTrace st) {
                      if (!gotEvent.isCompleted) {
                        gotEvent.completeError(err, st);
                      }
                    },
                  );

                  final first = await gotEvent.future.timeout(
                    const Duration(seconds: 5),
                  );
                  expect(first.type, SessionSseEventType.ping);

                  // Cancel while the server is still holding the chunked SSE stream open.
                  await sub.cancel();
                  await Future<void>.delayed(const Duration(milliseconds: 50));
                  if (!done.isCompleted) done.complete();
                } catch (e, st) {
                  if (!done.isCompleted) done.completeError(e, st);
                }
              },
              (error, stack) {
                uncaught.add(error);
              },
            ),
          );
          await done.future;

          expect(uncaught, isEmpty);
        }, _RealHttpOverrides());
      },
    );

    test(
      'openSessionSseStream swallows ClientException/HttpException/SocketException during cancel',
      () async {
        for (final err in <Object>[
          http.ClientException('Connection closed while receiving data'),
          const HttpException('Connection closed'),
          const SocketException('Broken pipe'),
        ]) {
          final uncaught = <Object>[];
          await runZonedGuarded(
            () async {
              final client = _FailingOnCancelHttpClient(err);
              final gotEvent = Completer<SessionSseEvent>();
              final sub = openSessionSseStream(
                Uri.parse('https://example.com/events'),
                httpClient: client,
              ).listen((event) {
                if (!gotEvent.isCompleted) gotEvent.complete(event);
              });

              await gotEvent.future.timeout(const Duration(seconds: 2));
              await sub.cancel();
              client.close();
              await Future<void>.delayed(const Duration(milliseconds: 20));
            },
            (error, stack) {
              uncaught.add(error);
            },
          );
          expect(uncaught, isEmpty, reason: 'Failed for $err');
        }
      },
    );

    test(
      'SharedSessionController._disconnectSse swallows cancel errors cleanly',
      () async {
        final uncaught = <Object>[];
        await runZonedGuarded(
          () async {
            final sseCtrl = StreamController<SessionSseEvent>(
              onCancel: () {
                throw http.ClientException(
                  'Connection closed while receiving data',
                );
              },
            );
            addTearDown(() => sseCtrl.close());
            final server = const ServerConfig(
              id: 'srv-1',
              name: 'Onzoku',
              baseUrl: 'https://example.com',
              authMode: AuthMode.apiKey,
              username: 'alice',
              credential: 'key',
              isActive: true,
              serverType: 'onzoku',
              extensions: [
                OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
              ],
            );
            final client = SubsonicClient(server);
            final ctrl = SharedSessionController(
              getServer: () => server,
              getClient: () => client,
              isOnline: () => true,
              getAudioOutputs: () => const [],
              getActiveOutputId: () => 'auto',
              deviceId: 'dev-1',
              deviceName: 'Pixel',
              openEvents: (_, _, _) => sseCtrl.stream,
            );

            // Seed a session via handleSseEvent and trigger reconnect/disconnect.
            await ctrl.handleSseEvent(
              SessionSseEvent(
                type: SessionSseEventType.snapshot,
                serverNowMs: 1000,
                session: SharedSession.fromJson({
                  'id': 'sess-1',
                  'name': 'Room',
                  'ownerUsername': 'alice',
                  'joinCode': 'ABC123',
                  'revision': 1,
                  'queue': ['t1'],
                  'currentIndex': 0,
                  'playing': true,
                  'positionMs': 0,
                  'positionUpdatedAtMs': 1000,
                  'devices': const [],
                }),
              ),
            );
            ctrl.ensureConnected(forceReconnect: true);
            await Future<void>.delayed(Duration.zero);

            // Disposing calls _disconnectSse -> _sseSub.cancel() which throws ClientException.
            ctrl.dispose();
            await Future<void>.delayed(const Duration(milliseconds: 20));
          },
          (error, stack) {
            uncaught.add(error);
          },
        );

        expect(uncaught, isEmpty);
      },
    );

    test(
      'openPlaylist passes preload=false, applies volume before setAudioSources, and skips redundant pre-queue IPC',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        // Pre-queue default settings should not incur MethodChannel IPC.
        await service.setRepeatMode(RepeatMode.off);
        await service.setReplayGain(ReplayGainMode.auto);
        await service.setPlaybackSpeed(1.0);
        expect(fakePlayer.callLog, isEmpty);

        final src = PlaybackTrackSource(
          uid: 'uid-fast',
          track: const Track(
            id: 't-fast',
            title: 'Fast Start',
            artist: 'Artist',
            album: 'Album',
            duration: 180,
          ),
          uri: 'https://example.com/stream/t-fast',
          quality: const ResolvedQuality(
            source: PlaybackSource.stream,
            effectiveFormat: 'flac',
            effectiveBitrate: 0,
            requestFormat: 'raw',
            requestMaxBitRate: null,
          ),
        );

        await service.openPlaylist([src], initialIndex: 0, play: true);
        expect(fakePlayer.lastPreload, isFalse);
        final volIdx = fakePlayer.callLog.indexWhere((c) => c.startsWith('setVolume:'));
        final setSrcIdx = fakePlayer.callLog.indexOf('setAudioSources:preload=false');
        final playIdx = fakePlayer.callLog.indexOf('play');
        expect(volIdx, greaterThanOrEqualTo(0));
        expect(setSrcIdx, greaterThan(volIdx));
        expect(playIdx, greaterThan(setSrcIdx));
      },
    );
  });

  group('iOS visualizer pause & Mobile 10-band Equalizer', () {
    test(
      'iOS visualizer pauses on playback pause and skips redundant start on repeated playing=true events',
      () async {
        const vizChannel = MethodChannel('kikite/visualizer_ctrl');
        final calls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(vizChannel, (call) async {
          calls.add(call.method);
          return call.method == 'start' ? true : null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(vizChannel, null);
        });

        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
          isAndroidOverride: false,
          isIosOverride: true,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        await service.setVisualizerEnabled(true);
        await Future<void>.delayed(Duration.zero);
        expect(calls, isEmpty); // Not playing yet -> not started.

        fakePlayer.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        fakePlayer.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        // Must only invoke 'start' once despite repeated playing=true emissions.
        expect(calls, ['start']);

        fakePlayer.emitPlaying(false);
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['start', 'pause']);

        fakePlayer.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['start', 'pause', 'start']);

        await service.setVisualizerEnabled(false);
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['start', 'pause', 'start', 'stop']);
      },
    );

    test(
      'AndroidEqualizer log-frequency interpolation maps 10-band gains smoothly, clamps bounds, and honors enabled state',
      () async {
        final gains = <double>[6.0, 2.0, -2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -4.0];
        expect(
          MobileAudioPlayerService.mapGainDbAtFrequencyHz(16, gains),
          closeTo(6.0, 1e-6),
        );
        expect(
          MobileAudioPlayerService.mapGainDbAtFrequencyHz(32, gains),
          closeTo(6.0, 1e-6),
        );
        expect(
          MobileAudioPlayerService.mapGainDbAtFrequencyHz(
            math.sqrt(64 * 125),
            gains,
          ),
          closeTo(0.0, 1e-6),
        );
        expect(
          MobileAudioPlayerService.mapGainDbAtFrequencyHz(20000, gains),
          closeTo(-4.0, 1e-6),
        );

        final bandLow = _FakeEqBand(centerFrequency: 60);
        final bandMid = _FakeEqBand(centerFrequency: math.sqrt(64 * 125));
        final bandHigh = _FakeEqBand(centerFrequency: 14000);
        final params = _FakeEqParams(
          minDecibels: -3.0,
          maxDecibels: 3.0,
          bands: [bandLow, bandMid, bandHigh],
        );
        final fakeEq = _FakeAndroidEqualizer(params);
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(
          player: fakePlayer,
          androidEqualizer: fakeEq,
        );
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
          isAndroidOverride: true,
          isIosOverride: false,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        await service.setEqualizer(
          EqualizerConfig(
            enabled: true,
            presetName: EqualizerPresets.custom,
            bandGainsDb: gains,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(fakeEq.enabledCalls.last, isTrue);
        expect(bandLow.gainHistory.last, closeTo(2.37, 0.1));
        expect(bandMid.gainHistory.last, closeTo(0.0, 1e-6));
        // Clamped to hardware minDecibels (-3.0) rather than -3.62dB.
        expect(bandHigh.gainHistory.last, closeTo(-3.0, 1e-6));

        // Disabling resets hardware bands to 0 dB.
        await service.setEqualizer(
          EqualizerConfig(
            enabled: false,
            presetName: EqualizerPresets.custom,
            bandGainsDb: gains,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(fakeEq.enabledCalls.last, isFalse);
        expect(bandLow.gainHistory.last, 0.0);
        expect(bandHigh.gainHistory.last, 0.0);
      },
    );
  });

  group('Round 1 Android & Mobile Audio bugfixes', () {
    test(
      'AudioSession becomingNoisy & pause interruption route through hooks and explicit pause clears _playInterrupted',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        final fakeSession = _FakeAudioSession();
        addTearDown(fakeSession.close);
        handler.bindAudioSession(fakeSession);

        var pauseHookCalls = 0;
        var playHookCalls = 0;
        service.bindMediaControls(
          onPause: () async {
            pauseHookCalls++;
            await service.pause();
          },
          onPlay: () async {
            playHookCalls++;
            await service.play();
          },
        );

        // Start playing, then trigger transient pause interruption -> routes via onPauseRequested.
        fakePlayer.emitPlaying(true);
        fakeSession.interruptionCtrl.add(
          AudioInterruptionEvent(true, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        expect(pauseHookCalls, 1);
        expect(fakePlayer.playing, isFalse);

        // Interruption ends -> routes via onPlayRequested and resumes.
        fakeSession.interruptionCtrl.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        expect(playHookCalls, 1);
        expect(fakePlayer.playing, isTrue);

        // Interrupt again, then user explicitly calls pause() -> must NOT auto-resume.
        fakeSession.interruptionCtrl.add(
          AudioInterruptionEvent(true, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        expect(pauseHookCalls, 2);

        await service.pause();
        fakeSession.interruptionCtrl.add(
          AudioInterruptionEvent(false, AudioInterruptionType.pause),
        );
        await Future<void>.delayed(Duration.zero);
        expect(playHookCalls, 1);

        // Becoming noisy while playing routes via onPauseRequested.
        fakePlayer.emitPlaying(true);
        fakeSession.noisyCtrl.add(null);
        await Future<void>.delayed(Duration.zero);
        expect(pauseHookCalls, 3);
        expect(fakePlayer.playing, isFalse);
      },
    );

    test(
      'Android visualizer gates start on playing state and skips redundant pause when never started',
      () async {
        const vizChannel = MethodChannel('kikite/visualizer_ctrl');
        final calls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(vizChannel, (call) async {
          calls.add(call.method);
          if (call.method == 'requestPermission') return true;
          if (call.method == 'start') return 'ok';
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(vizChannel, null);
        });

        final fakePlayer = _FakeAudioPlayer()..setAndroidAudioSessionId(42);
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
          isAndroidOverride: true,
          isIosOverride: false,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        // Enable visualizer while paused -> must NOT invoke native 'start'.
        await service.setVisualizerEnabled(true);
        await Future<void>.delayed(Duration.zero);
        expect(calls, isEmpty);

        // Start playback -> invokes permission + start.
        fakePlayer.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['requestPermission', 'start']);

        // Pause playback -> invokes pause.
        fakePlayer.emitPlaying(false);
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['requestPermission', 'start', 'pause']);

        // Resume playback -> invokes permission + start again.
        fakePlayer.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        expect(
          calls,
          ['requestPermission', 'start', 'pause', 'requestPermission', 'start'],
        );
      },
    );

    test(
      'setRepeatMode updates standby crossfade player and handoffActivePlaylist guards _disposed',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final standbyPlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
          isAndroidOverride: false,
          isIosOverride: false,
          standbyPlayerFactory: () => standbyPlayer,
        );
        addTearDown(() async {
          await handler.shutdown();
        });

        const t1 = Track(id: 't1', title: 'One', duration: 120);
        const t2 = Track(id: 't2', title: 'Two', duration: 120);
        final sources = [
          PlaybackTrackSource(
            uid: 'u1',
            track: t1,
            uri: 'https://example.com/1.flac',
            quality: resolveEffectiveQuality(AudioQualityPreset.max, t1),
          ),
          PlaybackTrackSource(
            uid: 'u2',
            track: t2,
            uri: 'https://example.com/2.flac',
            quality: resolveEffectiveQuality(AudioQualityPreset.max, t2),
          ),
        ];

        await service.openPlaylist(sources, initialIndex: 0, play: true);
        final prepared = await service.prepareCrossfadeDeck(
          sources,
          nextIndex: 1,
        );
        expect(prepared, isTrue);

        await service.setRepeatMode(RepeatMode.all);
        expect(fakePlayer.loopMode, ja.LoopMode.all);
        expect(standbyPlayer.loopMode, ja.LoopMode.all);

        await service.dispose();
        final handedOff = await service.handoffActivePlaylist(
          sources,
          initialIndex: 0,
          streamPosition: Duration.zero,
        );
        expect(handedOff, isFalse);
      },
    );

    test(
      'reconcileQueueKeepingCurrent bumps _playlistGen so stale queued appendSources and insertSources are discarded',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
          isAndroidOverride: false,
          isIosOverride: false,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        PlaybackTrackSource makeSource(String id) {
          final track = Track(id: id, title: 'Track $id', duration: 120);
          return PlaybackTrackSource(
            uid: 'uid-$id',
            track: track,
            uri: 'https://example.com/$id.flac',
            quality: resolveEffectiveQuality(AudioQualityPreset.max, track),
          );
        }

        final s0 = makeSource('0');
        final s1 = makeSource('1');
        final s2 = makeSource('2');
        final staleAppend = makeSource('stale-append');
        final staleInsert = makeSource('stale-insert');
        final staleSingleAppend = makeSource('stale-single-append');
        final staleSingleInsert = makeSource('stale-single-insert');

        // Hold an initial openPlaylist in flight so subsequent mutations queue
        // behind it before reconcileQueueKeepingCurrent bumps _playlistGen.
        final gate = Completer<void>();
        fakePlayer.setAudioSourcesGate = gate;
        final openFuture = service.openPlaylist([s1], initialIndex: 0, play: false);
        final appendFuture = service.appendSources([staleAppend]);
        final insertFuture = service.insertSources(0, [staleInsert]);
        final singleAppendFuture = service.appendSource(staleSingleAppend);
        final singleInsertFuture = service.insertSource(0, staleSingleInsert);
        final reconcileFuture = service.reconcileQueueKeepingCurrent(
          [s0, s1, s2],
          1,
        );

        gate.complete();
        fakePlayer.setAudioSourcesGate = null;

        await Future.wait([
          openFuture,
          appendFuture,
          insertFuture,
          singleAppendFuture,
          singleInsertFuture,
          reconcileFuture,
        ]);

        expect(fakePlayer.audioSources, hasLength(3));
        expect(service.currentIndex, 1);
      },
    );

    test(
      'reconcileQueueKeepingCurrent followed synchronously by openPlaylist does not drop openPlaylist',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        final service = MobileAudioPlayerService(
          getActiveServer: () => null,
          handler: handler,
          isAndroidOverride: false,
          isIosOverride: false,
        );
        addTearDown(() async {
          await service.dispose();
          await handler.shutdown();
        });

        PlaybackTrackSource makeSource(String id) {
          final track = Track(id: id, title: 'Track $id', duration: 120);
          return PlaybackTrackSource(
            uid: 'uid-$id',
            track: track,
            uri: 'https://example.com/$id.flac',
            quality: resolveEffectiveQuality(AudioQualityPreset.max, track),
          );
        }

        final s0 = makeSource('0');
        final s1 = makeSource('1');
        final s2 = makeSource('2');
        final freshA = makeSource('fresh-a');
        final freshB = makeSource('fresh-b');

        // Seed an initial playlist, then gate a mutation so reconcile and the
        // subsequent openPlaylist are both queued synchronously.
        await service.openPlaylist([s1], initialIndex: 0, play: false);
        final gate = Completer<void>();
        fakePlayer.setAudioSourcesGate = gate;
        final inFlightOpen = service.openPlaylist([s1], initialIndex: 0, play: false);

        final reconcileFuture = service.reconcileQueueKeepingCurrent(
          [s0, s1, s2],
          1,
        );
        final newerOpenFuture = service.openPlaylist(
          [freshA, freshB],
          initialIndex: 1,
          play: false,
        );

        gate.complete();
        fakePlayer.setAudioSourcesGate = null;

        await Future.wait([inFlightOpen, reconcileFuture, newerOpenFuture]);

        expect(fakePlayer.audioSources, hasLength(2));
        expect(service.currentIndex, 1);
        final tags = fakePlayer.sequence
            .map((s) => (s.tag as asvc.MediaItem).id)
            .toList();
        expect(tags, ['fresh-a', 'fresh-b']);
      },
    );
  });
}

class _FakeAudioSession extends Fake implements AudioSession {
  final StreamController<void> noisyCtrl = StreamController<void>.broadcast();
  final StreamController<AudioInterruptionEvent> interruptionCtrl =
      StreamController<AudioInterruptionEvent>.broadcast();

  @override
  Stream<void> get becomingNoisyEventStream => noisyCtrl.stream;

  @override
  Stream<AudioInterruptionEvent> get interruptionEventStream =>
      interruptionCtrl.stream;

  Future<void> close() async {
    await noisyCtrl.close();
    await interruptionCtrl.close();
  }
}

class _FakeEqBand extends Fake implements ja.AndroidEqualizerBand {
  _FakeEqBand({required this.centerFrequency});

  @override
  final double centerFrequency;

  @override
  double get lowerFrequency => centerFrequency * 0.7;

  @override
  double get upperFrequency => centerFrequency * 1.4;

  final List<double> gainHistory = [];

  @override
  Future<void> setGain(double gain) async {
    gainHistory.add(gain);
  }
}

class _FakeEqParams extends Fake implements ja.AndroidEqualizerParameters {
  _FakeEqParams({
    required this.minDecibels,
    required this.maxDecibels,
    required this.bands,
  });

  @override
  final double minDecibels;

  @override
  final double maxDecibels;

  @override
  final List<ja.AndroidEqualizerBand> bands;
}

class _FakeAndroidEqualizer extends Fake implements ja.AndroidEqualizer {
  _FakeAndroidEqualizer(this._params);

  final ja.AndroidEqualizerParameters _params;
  final List<bool> enabledCalls = [];

  @override
  Future<ja.AndroidEqualizerParameters> get parameters =>
      Future<ja.AndroidEqualizerParameters>.value(_params);

  @override
  Future<void> setEnabled(bool enabled) async {
    enabledCalls.add(enabled);
  }
}
