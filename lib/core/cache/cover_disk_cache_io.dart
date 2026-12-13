import 'dart:async';
import 'dart:io';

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
  const _DisabledCoverDiskCache({required this.maxBytes});

  @override
  final int maxBytes;

  @override
  bool get isSupported => false;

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
    required this.maxBytes,
    this._resolveCacheDir,
    http.Client? httpClient,
    required this._now,
    required this._touchThrottle,
  }) : _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null;

  static const _fileExt = '.img';
  static const _fetchTimeout = Duration(seconds: 15);

  @override
  final int maxBytes;

  final Future<String> Function()? _resolveCacheDir;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final DateTime Function() _now;
  final Duration _touchThrottle;

  String? _cacheDirPath;
  Future<String?>? _initFuture;
  bool _disposed = false;
  bool _evicting = false;
  bool _evictAgain = false;
  int _tmpCounter = 0;

  final Map<String, _DiskEntry> _entries = {};
  final Map<String, Future<String?>> _inFlight = {};
  int _totalBytes = 0;

  @override
  bool get isSupported => !_disposed;

  Future<String?> _ensureInitialized() {
    if (_disposed) return Future.value(null);
    if (_cacheDirPath != null) return Future.value(_cacheDirPath);
    return _initFuture ??= _initInternal();
  }

  Future<String?> _initInternal() async {
    try {
      final String dirPath;
      if (_resolveCacheDir != null) {
        dirPath = await _resolveCacheDir();
      } else {
        final tmp = await getTemporaryDirectory();
        dirPath = p.join(tmp.path, CoverDiskCache.cacheFolderName);
      }
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      var total = 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final base = p.basename(entity.path);
        if (base.endsWith('.tmp') || base.contains('.tmp.')) {
          // Clean up any orphaned partial write from a prior crash.
          try {
            await entity.delete();
          } catch (_) {}
          continue;
        }
        if (!base.endsWith(_fileExt)) continue;
        final key = base.substring(0, base.length - _fileExt.length);
        try {
          final stat = await entity.stat();
          if (stat.size <= 0) {
            await entity.delete();
            continue;
          }
          _entries[key] = _DiskEntry(
            key: key,
            path: entity.path,
            sizeBytes: stat.size,
            mtime: stat.modified,
          );
          total += stat.size;
        } catch (_) {}
      }
      _totalBytes = total;
      _cacheDirPath = dirPath;
      if (maxBytes > 0 && _totalBytes > maxBytes) {
        await _evictIfNeeded();
      }
      return dirPath;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[cover-cache] Failed to initialize disk cache: $e');
      }
      _initFuture = null;
      return null;
    }
  }

  String _filePathForKey(String dirPath, String key) =>
      p.join(dirPath, '$key$_fileExt');

  @override
  String? getCachedPathSync(String url, int sizeBucket) {
    if (_disposed || url.isEmpty) return null;
    final key = CoverDiskCache.computeCacheKey(url, sizeBucket);
    final entry = _entries[key];
    if (entry == null) return null;
    if (!File(entry.path).existsSync()) {
      _entries.remove(key);
      _totalBytes = (_totalBytes - entry.sizeBytes).clamp(0, _totalBytes);
      return null;
    }
    return entry.path;
  }

  @override
  Future<void> touch(String url, int sizeBucket) async {
    if (_disposed || url.isEmpty) return;
    final key = CoverDiskCache.computeCacheKey(url, sizeBucket);
    await _touchEntry(key);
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

  @override
  Future<String?> getOrFetch(Uri uri, int sizeBucket) async {
    if (_disposed) return null;
    final url = uri.toString();
    if (url.isEmpty) return null;
    final key = CoverDiskCache.computeCacheKey(url, sizeBucket);

    // Fast path if already indexed.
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

    // Deduplicate concurrent fetches for the same (url, sizeBucket).
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _fetchAndStore(key, uri);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[key], future)) {
        unawaited(_inFlight.remove(key));
      }
    }
  }

  Future<String?> _fetchAndStore(String key, Uri uri) async {
    final dirPath = await _ensureInitialized();
    if (dirPath == null || _disposed) return null;

    // Re-check disk after initialization completes (handles cold-start hits).
    final indexed = _entries[key];
    if (indexed != null && await File(indexed.path).exists()) {
      await _touchEntry(key);
      return indexed.path;
    }

    try {
      final resp = await _httpClient.get(uri).timeout(_fetchTimeout);
      if (_disposed || resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
        return null;
      }
      final bytes = resp.bodyBytes;
      final targetPath = _filePathForKey(dirPath, key);
      final tmpPath = '$targetPath.tmp.${++_tmpCounter}';
      final tmpFile = File(tmpPath);
      await tmpFile.writeAsBytes(bytes, flush: true);

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetPath);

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
    await _ensureInitialized();
    return _totalBytes;
  }

  @override
  Future<void> clear() async {
    final dirPath = await _ensureInitialized();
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
