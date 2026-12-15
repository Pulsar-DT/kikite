import 'package:http/http.dart' as http;

import 'cover_disk_cache.dart';

CoverDiskCache createCoverDiskCache({
  int maxBytes = CoverDiskCache.defaultMaxBytes,
  Future<String> Function()? resolveCacheDir,
  http.Client? httpClient,
  DateTime Function()? now,
  Duration touchThrottle = const Duration(minutes: 1),
  bool enabled = true,
}) => _WebNoopCoverDiskCache(maxBytes: maxBytes);

class _WebNoopCoverDiskCache implements CoverDiskCache {
  _WebNoopCoverDiskCache({required int maxBytes})
    : _maxBytes = maxBytes < 0 ? 0 : maxBytes;

  int _maxBytes;

  @override
  int get maxBytes => _maxBytes;

  @override
  bool get isSupported => false;

  @override
  Future<void> warmUp() async {}

  @override
  void setMaxBytes(int bytes) {
    _maxBytes = bytes < 0 ? 0 : bytes;
  }

  @override
  String? getCachedPathSync(String url, int sizeBucket) => null;

  @override
  Future<String?> getOrFetch(Uri uri, int sizeBucket) async => null;

  @override
  Future<void> prefetch(Uri uri, int sizeBucket) async {}

  @override
  Future<void> touch(String url, int sizeBucket) async {}

  @override
  Future<int> currentSizeBytes() async => 0;

  @override
  Future<void> clear() async {}

  @override
  void dispose() {}
}
