import 'dart:convert';
import 'dart:io' show Directory;

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'audio_stream_cache_io.dart'
    if (dart.library.js_interop) 'audio_stream_cache_web.dart' as impl;

/// Size-capped, LRU-evicted disk cache for prefetched audio streams.
///
/// On IO platforms, audio files are stored under
/// `getApplicationCacheDirectory()/kikite_audio_cache/` (falling back to
/// `getTemporaryDirectory()`) keyed by a stable SHA-256 hex digest of
/// `(serverId, trackId, format, maxBitRate)`. On Web (or when disabled), this
/// is a clean no-op.
abstract class AudioStreamCache {
  static const int defaultMaxBytes = 500 * 1024 * 1024; // 500 MiB
  static const String cacheFolderName = 'kikite_audio_cache';

  factory AudioStreamCache({
    int maxBytes = defaultMaxBytes,
    Directory? overrideDir,
    http.Client? client,
    DateTime Function()? now,
    Duration touchThrottle = const Duration(minutes: 1),
    Duration chunkTimeout = const Duration(seconds: 30),
    bool enabled = true,
  }) => impl.createAudioStreamCache(
    maxBytes: maxBytes,
    overrideDir: overrideDir,
    client: client,
    now: now,
    touchThrottle: touchThrottle,
    chunkTimeout: chunkTimeout,
    enabled: enabled,
  );

  factory AudioStreamCache.disabled() =>
      impl.createAudioStreamCache(enabled: false);

  /// Stable SHA-256 hex key for a stream variant.
  static String computeCacheKey({
    required String serverId,
    required String trackId,
    required String format,
    required int maxBitRate,
  }) {
    return sha256
        .convert(utf8.encode('$serverId|$trackId|$format|$maxBitRate'))
        .toString();
  }

  /// Whether disk caching is active on the current platform/configuration.
  bool get isSupported;

  /// Whether at least one cached audio entry is currently indexed in memory.
  /// Allows callers to skip SHA-256 key computation when the cache is empty.
  bool get hasCachedEntries;

  /// Maximum total bytes retained on disk before LRU eviction runs.
  int get maxBytes;

  /// Updates [maxBytes] at runtime and schedules LRU eviction if over budget.
  void setMaxBytes(int bytes);

  /// Sets the cache keys that must never be deleted by LRU eviction (for
  /// example, the currently playing track and active preloading next track).
  void setProtectedKeys(Set<String> keys);

  /// Eagerly resolves the cache directory, cleans stale `.part` files, and
  /// populates the in-memory path index for O(1) synchronous lookups.
  Future<void> warmUp();

  /// Returns the cached local file path synchronously if indexed on disk,
  /// touching mtime asynchronously for LRU tracking.
  String? getCachedPathSync(String cacheKey);

  /// Downloads [uri] atomically to `<cacheKey>.<ext>.part` and renames to
  /// `<cacheKey>.<ext>`, deduplicating concurrent requests for the same key
  /// and enforcing [maxBytes] via LRU eviction.
  ///
  /// Returns the local cached file path on success, or `null` on failure or
  /// when disabled.
  Future<String?> prefetch(
    String cacheKey,
    Uri uri, {
    String fileExtension = 'audio',
    Map<String, String> headers = const {},
  });

  /// Returns the current total size in bytes of cached audio files on disk.
  Future<int> currentSizeBytes();

  /// Returns the number of cached audio entries currently stored on disk.
  Future<int> entryCount();

  /// Deletes all cached audio files from disk.
  Future<void> clear();

  /// Releases any owned HTTP client resources.
  void dispose();
}
