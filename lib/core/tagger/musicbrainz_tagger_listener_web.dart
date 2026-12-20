import 'dart:async';

import 'musicbrainz_tagger_listener.dart';

bool get isMusicBrainzTaggerListenerSupported => false;

MusicBrainzTaggerListener createPlatformMusicBrainzTaggerListener() =>
    _WebMusicBrainzTaggerListener();

class _WebMusicBrainzTaggerListener implements MusicBrainzTaggerListener {
  final StreamController<MusicBrainzTaggerEvent> _eventsController =
      StreamController<MusicBrainzTaggerEvent>.broadcast();

  @override
  bool get isRunning => false;

  @override
  int? get boundPort => null;

  @override
  Stream<MusicBrainzTaggerEvent> get events => _eventsController.stream;

  @override
  Future<int> start({int port = MusicBrainzTaggerListener.defaultPort}) async {
    throw UnsupportedError(
      'MusicBrainz localhost Tagger listener is not supported on Web',
    );
  }

  @override
  Uri? registerOneShotSeedPost(Map<String, String> fields) => null;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    if (!_eventsController.isClosed) {
      await _eventsController.close();
    }
  }
}
