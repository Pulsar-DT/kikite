import 'package:http/http.dart' as http;

import 'audio_stream_cache.dart';

AudioStreamCache createAudioStreamCache({
  int maxBytes = AudioStreamCache.defaultMaxBytes,
  Object? overrideDir,
  http.Client? client,
  DateTime Function()? now,
  Duration touchThrottle = const Duration(minutes: 1),
  Duration chunkTimeout = const Duration(seconds: 30),
  bool enabled = true,
}) => _WebNoopAudioStreamCache(maxBytes: maxBytes);

class _WebNoopAudioStreamCache implements AudioStreamCache {
  _WebNoopAudioStreamCache({required int maxBytes})
    : _maxBytes = maxBytes < 0 ? 0 : maxBytes;

  int _maxBytes;

  @override
  bool get isSupported => false;

  @override
  bool get hasCachedEntries => false;

  @override
  int get maxBytes => _maxBytes;

  @override
  void setMaxBytes(int bytes) {
    _maxBytes = bytes < 0 ? 0 : bytes;
  }

  @override
  void setProtectedKeys(Set<String> keys) {}

  @override
  Future<void> warmUp() async {}

  @override
  String? getCachedPathSync(String cacheKey) => null;

  @override
  Future<String?> prefetch(
    String cacheKey,
    Uri uri, {
    String fileExtension = 'audio',
    Map<String, String> headers = const {},
  }) async => null;

  @override
  Future<int> currentSizeBytes() async => 0;

  @override
  Future<int> entryCount() async => 0;

  @override
  Future<void> clear() async {}

  @override
  void dispose() {}
}
