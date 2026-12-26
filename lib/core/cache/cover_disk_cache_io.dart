import 'dart:async';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'cover_disk_cache.dart';

CoverDiskCache createCoverDiskCache({
  int maxBytes = CoverDiskCache.defaultMaxBytes,
  Future<String> Function()? resolveCacheDir,
  http.Client? httpClient,
  DateTime Function()? now,
  Duration touchThrottle = const Duration(minutes: 1),
  bool enabled = true,
}) {
  if (!enabled) {
    return _DisabledCoverDiskCache(maxBytes: maxBytes);
  }
  return _IoCoverDiskCache(
    maxBytes: maxBytes < 0 ? 0 : maxBytes,
    resolveCacheDir: resolveCacheDir,
    httpClient: httpClient,
    now: now ?? DateTime.now,
    touchThrottle: touchThrottle,
  );
}

class _DisabledCoverDiskCache implements CoverDiskCache {
  _DisabledCoverDiskCache({required int maxBytes})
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

class _DiskEntry {
  _DiskEntry({
    required this.key,
    required this.path,
    required this.sizeBytes,
    required this.mtime,
  });

  final String key;
  final String path;
  int sizeBytes;
  DateTime mtime;
}

class _IoCoverDiskCache implements CoverDiskCache {
  _IoCoverDiskCache({
    required int maxBytes,
    this._resolveCacheDir,
    http.Client? httpClient,
    required this._now,
    required this._touchThrottle,
  }) : _maxBytes = maxBytes < 0 ? 0 : maxBytes,
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null {
    unawaited(warmUp());
  }

  static const _fileExt = '.img';
  static const _fetchTimeout = Duration(seconds: 15);
  static const int maxCoverBytes = 20 * 1024 * 1024;
  static const List<int> sizeBuckets = CoverDiskCache.sizeBuckets;

  static bool _isDisallowedContentType(String contentType) {
    if (contentType.isEmpty) return false;
    if (contentType.startsWith('text/')) return true;
    return contentType == 'application/json' ||
        contentType == 'application/xml' ||
        contentType == 'application/xhtml+xml' ||
        contentType.endsWith('+json') ||
        contentType.endsWith('+xml');
  }

  int _maxBytes;

  @override
  int get maxBytes => _maxBytes;

  final Future<String> Function()? _resolveCacheDir;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final DateTime Function() _now;
  final Duration _touchThrottle;

  String? _cacheDirPath;
  Future<String?>? _dirFuture;
  Future<void>? _scanFuture;
  bool _disposed = false;
  bool _evicting = false;
  bool _evictAgain = false;
  int _tmpCounter = 0;

  final Map<String, _DiskEntry> _entries = {};
  final Map<String, Future<String?>> _inFlight = {};
  int _totalBytes = 0;

  @override
  bool get isSupported => !_disposed;

  @override
  Future<void> warmUp() async {
    await _ensureScanned();
  }

  @override
  void setMaxBytes(int bytes) {
    final clamped = bytes < 0 ? 0 : bytes;
    if (_maxBytes == clamped) return;
    _maxBytes = clamped;
    if (!_disposed && _maxBytes > 0 && _totalBytes > _maxBytes) {
      unawaited(_evictIfNeeded());
    }
  }

  Future<String?> _ensureDirReady() {
    if (_disposed) return Future.value(null);
    if (_cacheDirPath != null) return Future.value(_cacheDirPath);
    return _dirFuture ??= _initDirOnly();
  }

  Future<String?> _ensureScanned() async {
    final dirPath = await _ensureDirReady();
    if (dirPath == null || _disposed) return null;
    await (_scanFuture ??= _scanExistingFiles(dirPath));
    return dirPath;
  }

  Future<String?> _initDirOnly() async {
    try {
      final String dirPath;
      if (_resolveCacheDir != null) {
        dirPath = await _resolveCacheDir();
      } else {
        Directory baseDir;
        try {
          baseDir = await getApplicationCacheDirectory();
        } catch (_) {
          baseDir = await getTemporaryDirectory();
        }
        dirPath = p.join(baseDir.path, CoverDiskCache.cacheFolderName);
      }
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDirPath = dirPath;
      // Scan existing files asynchronously in the background so cold-start
      // cover lookups never block behind sequential stat() calls.
      unawaited(_scanFuture ??= _scanExistingFiles(dirPath));
      return dirPath;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[cover-cache] Failed to initialize disk cache: $e');
      }
      _dirFuture = null;
      return null;
    }
  }

  Future<void> _scanExistingFiles(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;
      await for (final entity in dir.list(followLinks: false)) {
        if (_disposed) return;
        if (entity is! File) continue;
        final base = p.basename(entity.path);
        if (base.endsWith('.tmp') || base.contains('.tmp.')) {
          // Clean up orphaned partial writes from a prior crash without
          // racing against active in-flight writes.
          final stem = base.split('.img').first;
          if (!_inFlight.containsKey(stem)) {
            try {
              final stat = await entity.stat();
              if (_now().difference(stat.modified) >
                  const Duration(seconds: 30)) {
                await entity.delete();
              }
            } catch (_) {}
          }
          continue;
        }
        if (!base.endsWith(_fileExt)) continue;
        final key = base.substring(0, base.length - _fileExt.length);
        if (_entries.containsKey(key)) continue;
        try {
          final stat = await entity.stat();
          if (stat.size <= 0) {
            await entity.delete();
            continue;
          }
          if (!_entries.containsKey(key)) {
            _entries[key] = _DiskEntry(
              key: key,
              path: entity.path,
              sizeBytes: stat.size,
              mtime: stat.modified,
            );
            _totalBytes += stat.size;
          }
        } catch (_) {}
      }
      if (!_disposed && maxBytes > 0 && _totalBytes > maxBytes) {
        await _evictIfNeeded();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[cover-cache] Background scan failed: $e');
      }
    }
  }

  String _filePathForKey(String dirPath, String key) =>
      p.join(dirPath, '$key$_fileExt');

  String? _lookupCachedPathSync(String url, int sizeBucket) {
    final key = CoverDiskCache.computeCacheKey(url, sizeBucket);
    final entry = _entries[key];
    if (entry != null) {
      if (!File(entry.path).existsSync()) {
        _entries.remove(key);
        _totalBytes = (_totalBytes - entry.sizeBytes).clamp(0, _totalBytes);
        return null;
      }
      return entry.path;
    }
    final dirPath = _cacheDirPath;
    if (dirPath != null) {
      final directPath = _filePathForKey(dirPath, key);
      if (File(directPath).existsSync()) {
        return directPath;
      }
    }
    return null;
  }

  @override
  String? getCachedPathSync(String url, int sizeBucket) {
    if (_disposed || url.isEmpty) return null;
    final exact = _lookupCachedPathSync(url, sizeBucket);
    if (exact != null) return exact;
    for (final b in sizeBuckets) {
      if (b > sizeBucket) {
        final larger = _lookupCachedPathSync(url, b);
        if (larger != null) return larger;
      }
    }
    return null;
  }

  @override
  Future<void> touch(String url, int sizeBucket) async {
    if (_disposed || url.isEmpty) return;
    final key = CoverDiskCache.computeCacheKey(url, sizeBucket);
    if (_entries.containsKey(key)) {
      await _touchEntry(key);
      return;
    }
    for (final b in sizeBuckets) {
      if (b > sizeBucket) {
        final largerKey = CoverDiskCache.computeCacheKey(url, b);
        if (_entries.containsKey(largerKey)) {
          await _touchEntry(largerKey);
          return;
        }
      }
    }
  }

  Future<void> _touchEntry(String key, {bool force = false}) async {
    final entry = _entries[key];
    if (entry == null) return;
    final now = _now();
    if (!force &&
        _touchThrottle > Duration.zero &&
        now.difference(entry.mtime) < _touchThrottle) {
      return;
    }
    entry.mtime = now;
    try {
      await File(entry.path).setLastModified(now);
    } catch (_) {}
  }

  Future<String?> _findExistingEntryAsync(String key, String? dirPath) async {
    final cached = _entries[key];
    if (cached != null) {
      final f = File(cached.path);
      if (await f.exists()) {
        await _touchEntry(key);
        return cached.path;
      }
      _entries.remove(key);
      _totalBytes = (_totalBytes - cached.sizeBytes).clamp(0, _totalBytes);
    }
    if (dirPath != null) {
      final directPath = _filePathForKey(dirPath, key);
      final directFile = File(directPath);
      if (await directFile.exists()) {
        try {
          final stat = await directFile.stat();
          if (stat.size > 0) {
            if (!_entries.containsKey(key)) {
              _entries[key] = _DiskEntry(
                key: key,
                path: directPath,
                sizeBytes: stat.size,
                mtime: stat.modified,
              );
              _totalBytes += stat.size;
            }
            await _touchEntry(key);
            return directPath;
          }
        } catch (_) {}
      }
    }
    return null;
  }

  @override
  Future<String?> getOrFetch(Uri uri, int sizeBucket) async {
    if (_disposed) return null;
    final url = uri.toString();
    if (url.isEmpty) return null;
    final key = CoverDiskCache.computeCacheKey(url, sizeBucket);

    // Fast path if already indexed (exact bucket, then larger buckets).
    final exactHit = await _findExistingEntryAsync(key, _cacheDirPath);
    if (exactHit != null) return exactHit;
    for (final b in sizeBuckets) {
      if (b > sizeBucket) {
        final largerKey = CoverDiskCache.computeCacheKey(url, b);
        final largerHit = await _findExistingEntryAsync(largerKey, _cacheDirPath);
        if (largerHit != null) return largerHit;
      }
    }

    // Deduplicate concurrent fetches for the same canonical URL at this or any
    // equal/larger size bucket so a smaller bucket reuses an in-flight larger
    // download instead of launching a duplicate HTTP request.
    final existingExact = _inFlight[key];
    if (existingExact != null) return existingExact;
    for (final b in CoverDiskCache.sizeBuckets) {
      if (b >= sizeBucket) {
        final bucketKey = b == sizeBucket
            ? key
            : CoverDiskCache.computeCacheKey(url, b);
        final existing = _inFlight[bucketKey];
        if (existing != null) return existing;
      }
    }

    final future = _fetchAndStore(key, uri, sizeBucket);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[key], future)) {
        unawaited(_inFlight.remove(key));
      }
    }
  }

  Future<String?> _fetchAndStore(String key, Uri uri, int sizeBucket) async {
    final dirPath = await _ensureDirReady();
    if (dirPath == null || _disposed) return null;

    // Fast-path check on disk directly (handles cold-start hits without waiting
    // for the background directory scan to complete), including larger buckets.
    final exactHit = await _findExistingEntryAsync(key, dirPath);
    if (exactHit != null) return exactHit;
    final url = uri.toString();
    for (final b in sizeBuckets) {
      if (b > sizeBucket) {
        final largerKey = CoverDiskCache.computeCacheKey(url, b);
        final largerHit = await _findExistingEntryAsync(largerKey, dirPath);
        if (largerHit != null) return largerHit;
      }
    }

    File? tmpFile;
    try {
      final req = http.Request('GET', uri);
      final streamed = await _httpClient.send(req).timeout(_fetchTimeout);
      if (_disposed || streamed.statusCode != 200) {
        unawaited(
          streamed.stream.listen((_) {}, onError: (_) {}).cancel(),
        );
        return null;
      }
      final contentType = (streamed.headers['content-type'] ?? '')
          .split(';')
          .first
          .trim()
          .toLowerCase();
      if (_isDisallowedContentType(contentType)) {
        unawaited(
          streamed.stream.listen((_) {}, onError: (_) {}).cancel(),
        );
        return null;
      }
      final contentLength = streamed.contentLength;
      if (contentLength != null && contentLength > maxCoverBytes) {
        unawaited(
          streamed.stream.listen((_) {}, onError: (_) {}).cancel(),
        );
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in streamed.stream.timeout(_fetchTimeout)) {
        if (_disposed) return null;
        if (builder.length + chunk.length > maxCoverBytes) {
          return null;
        }
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      if (_disposed || bytes.isEmpty) {
        return null;
      }
      final targetPath = _filePathForKey(dirPath, key);
      final tmpPath = '$targetPath.tmp.${++_tmpCounter}';
      tmpFile = File(tmpPath);
      await tmpFile.writeAsBytes(bytes, flush: true);

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetPath);
      tmpFile = null;

      final now = _now();
      try {
        await targetFile.setLastModified(now);
      } catch (_) {}

      final prev = _entries[key];
      if (prev != null) {
        _totalBytes = (_totalBytes - prev.sizeBytes).clamp(0, _totalBytes);
      }
      _entries[key] = _DiskEntry(
        key: key,
        path: targetPath,
        sizeBytes: bytes.length,
        mtime: now,
      );
      _totalBytes += bytes.length;

      if (maxBytes > 0 && _totalBytes > maxBytes) {
        await _evictIfNeeded(protectKey: key);
      }
      return targetPath;
    } catch (_) {
      if (tmpFile != null) {
        try {
          if (await tmpFile.exists()) {
            await tmpFile.delete();
          }
        } catch (_) {}
      }
      return null;
    }
  }

  Future<void> _evictIfNeeded({String? protectKey}) async {
    if (maxBytes <= 0 || _totalBytes <= maxBytes) return;
    if (_evicting) {
      _evictAgain = true;
      return;
    }
    _evicting = true;
    try {
      do {
        _evictAgain = false;
        if (_totalBytes <= maxBytes) break;
        final candidates = _entries.values.toList()
          ..sort((a, b) => a.mtime.compareTo(b.mtime));
        for (final entry in candidates) {
          if (_totalBytes <= maxBytes) break;
          if (protectKey != null &&
              entry.key == protectKey &&
              candidates.length > 1) {
            continue;
          }
          try {
            final f = File(entry.path);
            if (await f.exists()) {
              await f.delete();
            }
          } catch (_) {}
          _entries.remove(entry.key);
          _totalBytes = (_totalBytes - entry.sizeBytes).clamp(0, _totalBytes);
        }
      } while (_evictAgain && _totalBytes > maxBytes && !_disposed);
    } finally {
      _evicting = false;
    }
  }

  @override
  Future<void> prefetch(Uri uri, int sizeBucket) async {
    try {
      await getOrFetch(uri, sizeBucket);
    } catch (_) {}
  }

  @override
  Future<int> currentSizeBytes() async {
    await _ensureScanned();
    return _totalBytes;
  }

  @override
  Future<void> clear() async {
    final dirPath = await _ensureScanned();
    if (dirPath == null) return;
    final entries = List<_DiskEntry>.of(_entries.values);
    _entries.clear();
    _totalBytes = 0;
    for (final entry in entries) {
      try {
        final f = File(entry.path);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}
