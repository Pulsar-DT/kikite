import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart' show Track;
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:media_kit/media_kit.dart' hide Track;

PlaybackTrackSource _src(String id) => PlaybackTrackSource(
  uid: 'uid-$id',
  track: Track(
    id: id,
    title: 'Track $id',
    artist: 'Artist',
    album: 'Album',
    duration: 180,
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

class _FakePlayer implements Player {
  static const Duration _stepDelay = Duration(milliseconds: 2);
  final _FakePlayerStream _stream = _FakePlayerStream();

  final List<Media> _medias = [];
  int _index = -1;
  bool _playing = false;

  int activeOps = 0;
  int maxConcurrentOps = 0;
  final List<String> opsLog = [];
  bool removedActiveTrack = false;
  bool outOfBoundsOp = false;

  /// Optional hook invoked right after `remove` updates `_medias` to simulate
  /// external live playlist shifts between consecutive libmpv commands.
  void Function(List<Media> medias, int activeIndex)? onAfterRemove;

  List<String> get mediaUids =>
      _medias.map((m) => (m.extras?['uid'] as String?) ?? m.uri).toList();

  Future<void> _enterOp(String label) async {
    activeOps++;
    if (activeOps > maxConcurrentOps) {
      maxConcurrentOps = activeOps;
    }
    opsLog.add(label);
    await Future<void>.delayed(_stepDelay);
  }

  void _exitOp() {
    activeOps--;
  }

  @override
  PlatformPlayer? get platform => null;

  @override
  PlayerStream get stream => _stream;

  @override
  PlayerState get state => PlayerState(
    playlist: Playlist(List<Media>.unmodifiable(_medias), index: _index),
    playing: _playing,
  );

  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    await _enterOp('open');
    try {
      _medias.clear();
      if (playable is Playlist) {
        _medias.addAll(playable.medias);
        _index = playable.medias.isEmpty ? -1 : playable.index;
      } else if (playable is Media) {
        _medias.add(playable);
        _index = 0;
      }
      _playing = play;
      _stream.playlistCtrl.add(state.playlist);
    } finally {
      _exitOp();
    }
  }

  @override
  Future<void> add(Media media) async {
    await _enterOp('add:${media.extras?['uid']}');
    try {
      _medias.add(media);
      if (_index < 0 && _medias.isNotEmpty) {
        _index = 0;
      }
      _stream.playlistCtrl.add(state.playlist);
    } finally {
      _exitOp();
    }
  }

  @override
  Future<void> remove(int index) async {
    await _enterOp('remove:$index');
    try {
      if (index < 0 || index >= _medias.length) {
        outOfBoundsOp = true;
        throw RangeError.index(index, _medias, 'index');
      }
      if (index == _index) {
        removedActiveTrack = true;
      }
      _medias.removeAt(index);
      if (_medias.isEmpty) {
        _index = -1;
      } else if (index < _index) {
        _index--;
      } else if (_index >= _medias.length) {
        _index = _medias.length - 1;
      }
      onAfterRemove?.call(_medias, _index);
      _stream.playlistCtrl.add(state.playlist);
    } finally {
      _exitOp();
    }
  }

  @override
  Future<void> move(int from, int to) async {
    await _enterOp('move:$from->$to');
    try {
      if (from < 0 || from >= _medias.length || to < 0 || to > _medias.length) {
        outOfBoundsOp = true;
        throw RangeError('Invalid move($from, $to) for len=${_medias.length}');
      }
      final activeMedia =
          (_index >= 0 && _index < _medias.length) ? _medias[_index] : null;
      final item = _medias.removeAt(from);
      final insertAt = to > from ? to - 1 : to;
      _medias.insert(insertAt.clamp(0, _medias.length), item);
      if (activeMedia != null) {
        _index = _medias.indexOf(activeMedia);
      }
      _stream.playlistCtrl.add(state.playlist);
    } finally {
      _exitOp();
    }
  }

  @override
  Future<void> stop() async {
    await _enterOp('stop');
    try {
      _medias.clear();
      _index = -1;
      _playing = false;
      _stream.playlistCtrl.add(state.playlist);
    } finally {
      _exitOp();
    }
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

void main() {
  group('Desktop prefetch-playlist and network properties policy', () {
    test('follows gaplessEnabled on Linux and non-Linux desktop platforms', () {
      expect(
        MediaKitPlayerService.resolvePrefetchPlaylistValue(
          gaplessEnabled: true,
          isLinux: true,
        ),
        'yes',
      );
      expect(
        MediaKitPlayerService.resolvePrefetchPlaylistValue(
          gaplessEnabled: false,
          isLinux: true,
        ),
        'no',
      );
      expect(
        MediaKitPlayerService.resolvePrefetchPlaylistValue(
          gaplessEnabled: true,
          isLinux: false,
        ),
        'yes',
      );
      expect(
        MediaKitPlayerService.resolvePrefetchPlaylistValue(
          gaplessEnabled: false,
          isLinux: false,
        ),
        'no',
      );
    });

    test('buildNetworkProperties includes gapless-audio and bumped stream buffers', () {
      final enabledProps = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: true,
      );
      expect(enabledProps['gapless-audio'], 'yes');
      expect(enabledProps['prefetch-playlist'], 'yes');
      expect(enabledProps['demuxer-readahead-secs'], '120');
      expect(enabledProps['demuxer-max-bytes'], '128MiB');
      expect(enabledProps['demuxer-max-back-bytes'], '64MiB');

      final disabledProps = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: false,
        isLinux: true,
      );
      expect(disabledProps['gapless-audio'], 'no');
      expect(disabledProps['prefetch-playlist'], 'no');
    });
  });

  group('Safe bounds and clamping helpers', () {
    test('isValidPlaylistIndex validates inclusive lower and exclusive upper', () {
      expect(MediaKitPlayerService.isValidPlaylistIndex(-1, 5), isFalse);
      expect(MediaKitPlayerService.isValidPlaylistIndex(0, 0), isFalse);
      expect(MediaKitPlayerService.isValidPlaylistIndex(0, 5), isTrue);
      expect(MediaKitPlayerService.isValidPlaylistIndex(4, 5), isTrue);
      expect(MediaKitPlayerService.isValidPlaylistIndex(5, 5), isFalse);
    });

    test('clampInsertIndex clamps negative and oversized indices', () {
      expect(MediaKitPlayerService.clampInsertIndex(-3, 4), 0);
      expect(MediaKitPlayerService.clampInsertIndex(0, 4), 0);
      expect(MediaKitPlayerService.clampInsertIndex(2, 4), 2);
      expect(MediaKitPlayerService.clampInsertIndex(4, 4), 4);
      expect(MediaKitPlayerService.clampInsertIndex(99, 4), 4);
      expect(MediaKitPlayerService.clampInsertIndex(5, 0), 0);
      expect(MediaKitPlayerService.clampInsertIndex(-1, 0), 0);
    });

    test('computeSafeMoveIndices rejects invalid or no-op moves', () {
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: 0,
          targetIndex: 0,
          playlistLength: 3,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: 0,
          targetIndex: 1,
          playlistLength: 1,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: -1,
          targetIndex: 1,
          playlistLength: 3,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: 1,
          targetIndex: 3,
          playlistLength: 3,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: 3,
          targetIndex: 1,
          playlistLength: 3,
        ),
        isNull,
      );
    });

    test('computeSafeMoveIndices computes mpv forward and backward targets', () {
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: 1,
          targetIndex: 3,
          playlistLength: 5,
        ),
        (from: 1, to: 4),
      );
      expect(
        MediaKitPlayerService.computeSafeMoveIndices(
          oldIndex: 3,
          targetIndex: 1,
          playlistLength: 5,
        ),
        (from: 3, to: 1),
      );
    });

    test('safeInsertMoveTarget validates backwards insert moves', () {
      expect(
        MediaKitPlayerService.safeInsertMoveTarget(
          fromIndex: 0,
          desiredIndex: 0,
          playlistLength: 1,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.safeInsertMoveTarget(
          fromIndex: 3,
          desiredIndex: 3,
          playlistLength: 4,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.safeInsertMoveTarget(
          fromIndex: 3,
          desiredIndex: -1,
          playlistLength: 4,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.safeInsertMoveTarget(
          fromIndex: 3,
          desiredIndex: 1,
          playlistLength: 4,
        ),
        1,
      );
    });

    test('nextTrailingRemoveIndex and nextLeadingRemoveIndex never target active', () {
      expect(
        MediaKitPlayerService.nextTrailingRemoveIndex(
          playlistLength: 5,
          activeIndex: 2,
        ),
        4,
      );
      expect(
        MediaKitPlayerService.nextTrailingRemoveIndex(
          playlistLength: 3,
          activeIndex: 2,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.nextTrailingRemoveIndex(
          playlistLength: 1,
          activeIndex: 0,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.nextTrailingRemoveIndex(
          playlistLength: 4,
          activeIndex: -1,
        ),
        isNull,
      );

      expect(
        MediaKitPlayerService.nextLeadingRemoveIndex(
          playlistLength: 5,
          activeIndex: 2,
        ),
        1,
      );
      expect(
        MediaKitPlayerService.nextLeadingRemoveIndex(
          playlistLength: 3,
          activeIndex: 0,
        ),
        isNull,
      );
      expect(
        MediaKitPlayerService.nextLeadingRemoveIndex(
          playlistLength: 3,
          activeIndex: 3,
        ),
        isNull,
      );
    });
  });

  group('MediaKitPlayerService serialized playlist mutations', () {
    late _FakePlayer fakePlayer;
    late MediaKitPlayerService service;

    setUp(() {
      fakePlayer = _FakePlayer();
      service = MediaKitPlayerService(player: fakePlayer);
    });

    tearDown(() async {
      await service.dispose();
    });

    test('serializes concurrent shuffle reconciliations without interleaving', () async {
      final initial = [_src('1'), _src('2'), _src('3'), _src('4'), _src('5')];
      await service.openPlaylist(initial, initialIndex: 2, play: true);

      final shuffle1 = [_src('5'), _src('3'), _src('1'), _src('4'), _src('2')];
      final shuffle2 = [_src('4'), _src('2'), _src('3'), _src('5'), _src('1')];

      // Fire two overlapping shuffles + a move + a remove concurrently.
      await Future.wait([
        service.reconcileQueueKeepingCurrent(shuffle1, 1),
        service.reconcileQueueKeepingCurrent(shuffle2, 2),
        service.moveSource(0, 4),
        service.removeSourceAt(99), // out-of-bounds; must be safely ignored
      ]);

      expect(fakePlayer.maxConcurrentOps, 1);
      expect(fakePlayer.removedActiveTrack, isFalse);
      expect(fakePlayer.outOfBoundsOp, isFalse);
      // After shuffle2 kept 'uid-3' at index 2, moveSource(0, 4) moved 'uid-4'
      // from index 0 to index 4 -> [2, 3, 5, 1, 4], active still 'uid-3' at 1.
      expect(
        fakePlayer.mediaUids,
        ['uid-2', 'uid-3', 'uid-5', 'uid-1', 'uid-4'],
      );
      expect(service.currentIndex, 1);
    });

    test('reconcileQueueKeepingCurrent survives live playlist shrink mid-loop', () async {
      final initial = [_src('1'), _src('2'), _src('3'), _src('4'), _src('5')];
      await service.openPlaylist(initial, initialIndex: 2, play: true);

      var shrankOnce = false;
      fakePlayer.onAfterRemove = (medias, activeIndex) {
        // Simulate libmpv dropping another trailing track externally between
        // consecutive remove() calls; stale loop counters would go out-of-bounds.
        if (!shrankOnce && medias.length > activeIndex + 1) {
          shrankOnce = true;
          medias.removeLast();
        }
      };

      final shuffled = [_src('3'), _src('5'), _src('1'), _src('4'), _src('2')];
      await service.reconcileQueueKeepingCurrent(shuffled, 0);

      expect(shrankOnce, isTrue);
      expect(fakePlayer.removedActiveTrack, isFalse);
      expect(fakePlayer.outOfBoundsOp, isFalse);
      expect(
        fakePlayer.mediaUids,
        ['uid-3', 'uid-5', 'uid-1', 'uid-4', 'uid-2'],
      );
      expect(service.currentIndex, 0);
    });

    test('reconcileQueueKeepingCurrent on empty playlist opens without deadlocking', () async {
      final next = [_src('a'), _src('b'), _src('c')];
      await service.reconcileQueueKeepingCurrent(next, 1);

      expect(fakePlayer.mediaUids, ['uid-a', 'uid-b', 'uid-c']);
      expect(service.currentIndex, 1);
    });

    test('appendSources does not deadlock the mutation lock', () async {
      await service.openPlaylist([_src('1')], initialIndex: 0, play: false);
      await service.appendSources([_src('2'), _src('3')]);

      expect(fakePlayer.mediaUids, ['uid-1', 'uid-2', 'uid-3']);
      expect(fakePlayer.maxConcurrentOps, 1);
    });

    test('insertSource and insertSources clamp negative and oversized indices', () async {
      await service.openPlaylist([_src('b'), _src('c')], initialIndex: 0);
      await service.insertSource(-5, _src('a'));
      await service.insertSource(99, _src('z'));
      await service.insertSources(2, [_src('x'), _src('y')]);

      expect(
        fakePlayer.mediaUids,
        ['uid-a', 'uid-b', 'uid-x', 'uid-y', 'uid-c', 'uid-z'],
      );
      expect(fakePlayer.outOfBoundsOp, isFalse);
    });

    test('moveSource ignores out-of-bounds indices against live playlist', () async {
      await service.openPlaylist([_src('1'), _src('2')], initialIndex: 0);
      await service.moveSource(-1, 1);
      await service.moveSource(0, 5);
      await service.moveSource(5, 0);
      await service.moveSource(1, 1);

      expect(fakePlayer.mediaUids, ['uid-1', 'uid-2']);
      expect(fakePlayer.outOfBoundsOp, isFalse);
    });
  });
}
