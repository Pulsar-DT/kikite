import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'cover_disk_cache_web.dart'
    if (dart.library.io) 'cover_disk_cache_io.dart' as impl;

/// Size-capped, LRU-evicted disk cache for fetched cover art bytes.
///
/// On IO platforms, bytes are stored under
/// `getApplicationCacheDirectory()/kikite_cover_cache/` (falling back to
/// `getTemporaryDirectory()`) keyed by a stable SHA-256 hash of
/// `(canonicalUrl, sizeBucket)`. On Web (or when disabled), this is a clean
/// no-op so callers fall back to standard network image loading.
abstract class CoverDiskCache {
  static const int defaultMaxBytes = 500 * 1024 * 1024;
  static const String cacheFolderName = 'kikite_cover_cache';
  static const List<int> sizeBuckets = [128, 256, 384, 640];

  static const Set<String> _volatileAuthParams = {
    's',
    't',
    'p',
    'u',
    'v',
    'c',
    'f',
    'apiKey',
    'size',
  };

  factory CoverDiskCache({
    int maxBytes = defaultMaxBytes,
    Future<String> Function()? resolveCacheDir,
    http.Client? httpClient,
    DateTime Function()? now,
    Duration touchThrottle = const Duration(minutes: 1),
    bool enabled = true,
  }) => impl.createCoverDiskCache(
    maxBytes: maxBytes,
    resolveCacheDir: resolveCacheDir,
    httpClient: httpClient,
    now: now,
    touchThrottle: touchThrottle,
    enabled: enabled,
  );

  factory CoverDiskCache.disabled() => impl.createCoverDiskCache(
    enabled: false,
  );

  /// Whether disk caching is active on the current platform/configuration.
  bool get isSupported;

  /// Maximum total bytes retained on disk before LRU eviction runs.
  int get maxBytes;

  /// Eagerly resolves the cache directory and scans existing entries so
  /// synchronous lookups hit on the first frame without cold-start flicker.
  Future<void> warmUp();

  /// Updates [maxBytes] at runtime and schedules LRU eviction if over budget.
  void setMaxBytes(int bytes);

  /// Returns the cached local file path synchronously if already indexed and
  /// present on disk, or `null` on a miss (never blocks on network or async I/O).
  String? getCachedPathSync(String url, int sizeBucket);

  /// Returns the local file path for `(uri, sizeBucket)`, fetching from [uri]
  /// and persisting to disk on a miss. Concurrent calls for the same key share
  /// a single in-flight HTTP request.
  Future<String?> getOrFetch(Uri uri, int sizeBucket);

  /// Best-effort, fire-and-forget cache warm for `(uri, sizeBucket)`.
  Future<void> prefetch(Uri uri, int sizeBucket);

  /// Updates the cached entry's mtime (throttled) to reflect recent access.
  Future<void> touch(String url, int sizeBucket);

  /// Returns the current total size in bytes of cached cover files on disk.
  Future<int> currentSizeBytes();

  /// Deletes all cached cover art files from disk.
  Future<void> clear();

  /// Releases any owned HTTP client resources.
  void dispose();

  /// Strips volatile Subsonic auth query params (`s`, `t`, `p`, `u`, `v`, `c`,
  /// `f`, `apiKey`) and sorts remaining query parameters so cache keys remain
  /// stable across app restarts and session salt rotations.
  static String canonicalizeCoverUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return trimmed;
    }
    final filtered = <String, List<String>>{};
    uri.queryParametersAll.forEach((key, values) {
      if (!_volatileAuthParams.contains(key)) {
        filtered[key] = List<String>.of(values)..sort();
      }
    });
    final sortedKeys = filtered.keys.toList()..sort();
    final canonicalQuery = <String>[];
    for (final k in sortedKeys) {
      for (final v in filtered[k]!) {
        canonicalQuery.add(
          '${Uri.encodeQueryComponent(k)}=${Uri.encodeQueryComponent(v)}',
        );
      }
    }
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    final queryPart =
        canonicalQuery.isEmpty ? '' : '?${canonicalQuery.join('&')}';
    return '${uri.scheme.toLowerCase()}://${uri.host.toLowerCase()}$portPart${uri.path}$queryPart';
  }

  /// Stable SHA-256 hex digest of `(canonicalUrl, sizeBucket)`.
  static String computeCacheKey(String url, int sizeBucket) {
    final canonical = canonicalizeCoverUrl(url);
    return sha256.convert(utf8.encode('$canonical|$sizeBucket')).toString();
  }
}
