import '../audio/queue_engine.dart';
import 'cast_bridge.dart';

CastBridge createPlatformCastBridge() => UnsupportedCastBridge();

class UnsupportedCastBridge implements CastBridge {
  @override
  bool get isSupported => false;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => const Stream.empty();

  @override
  Stream<CastSessionSnapshot> get sessionStream => const Stream.empty();

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream =>
      const Stream.empty();

  @override
  Stream<Duration> get positionStream => const Stream.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> connect(CastDeviceInfo device) async => false;

  @override
  Future<void> disconnect({bool stopCasting = true}) async {}

  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<void> jumpToItemAt(int index) async {}

  @override
  Future<void> setVolume(double volume01) async {}

  @override
  Future<void> dispose() async {}
}
