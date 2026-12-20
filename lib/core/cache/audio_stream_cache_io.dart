import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'audio_stream_cache.dart';

AudioStreamCache createAudioStreamCache({
  int maxBytes = AudioStreamCache.defaultMaxBytes,
  Directory? overrideDir,
  http.Client? client,
  DateTime Function()? now,
  Duration touchThrottle = const Duration(minutes: 1),
  Duration chunkTimeout = const Duration(seconds: 30),
  bool enabled = true,
}) {
  if (!enabled) {
    return _DisabledAudioStreamCache(maxBytes: maxBytes);
  }
  return _IoAudioStreamCache(
    maxBytes: maxBytes < 0 ? 0 : maxBytes,
    overrideDir: overrideDir,
    client: client,
    now: now ?? DateTime.now,
    touchThrottle: touchThrottle,
    chunkTimeout: chunkTimeout,
  );
}

class _DisabledAudioStreamCache implements AudioStreamCache {
  _DisabledAudioStreamCache({required int maxBytes})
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

class _AudioCacheEntry {
  _AudioCacheEntry({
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

class _IoAudioStreamCache implements AudioStreamCache {
  _IoAudioStreamCache({
    required int maxBytes,
    this._overrideDir,
    http.Client? client,
    required this._now,
    required this._touchThrottle,
    required this._chunkTimeout,
  }) : _maxBytes = maxBytes < 0 ? 0 : maxBytes,
       _httpClient = client ?? http.Client(),
       _ownsHttpClient = client == null {
    unawaited(warmUp());
  }

  static const _connectTimeout = Duration(seconds: 20);

  int _maxBytes;

  @override
  int get maxBytes => _maxBytes;

  final Directory? _overrideDir;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final DateTime Function() _now;
  final Duration _touchThrottle;
  final Duration _chunkTimeout;

  String? _cacheDirPath;
  Future<String?>? _dirFuture;
  Future<void>? _scanFuture;
  Future<void>? _evictFuture;
  bool _disposed = false;
  bool _evicting = false;
  bool _evictAgain = false;

  final Map<String, _AudioCacheEntry> _entries = {};
  final Map<String, String> _cachedPathByKey = {};
  final Map<String, Future<String?>> _inFlight = {};
  Set<String> _protectedKeys = const <String>{};
  int _totalBytes = 0;

  @override
  bool get isSupported => !_disposed;

  @override
  bool get hasCachedEntries => !_disposed && _cachedPathByKey.isNotEmpty;

  @override
  Future<void> warmUp() async {
    await _ensureScanned();
  }

  @override
  void setMaxBytes(int bytes) {
    final clamped = bytes < 0 ? 0 : bytes;
    if (_maxBytes == clamped) return;
    _maxBytes = clamped;
    if (!_disposed && _totalBytes > _maxBytes) {
      unawaited(_evictIfNeeded());
    }
  }

  @override
  void setProtectedKeys(Set<String> keys) {
    final next = keys.where((k) => k.isNotEmpty).toSet();
    if (setEquals(_protectedKeys, next)) return;
    final removedAny = _protectedKeys.any((k) => !next.contains(k));
    _protectedKeys = next;
    if (removedAny && !_disposed && _totalBytes > _maxBytes) {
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
      if (_overrideDir != null) {
        dirPath = _overrideDir.path;
      } else {
        Directory baseDir;
        try {
          baseDir = await getApplicationCacheDirectory();
        } catch (_) {
          baseDir = await getTemporaryDirectory();
        }
        dirPath = p.join(baseDir.path, AudioStreamCache.cacheFolderName);
      }
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDirPath = dirPath;
      unawaited(_scanFuture ??= _scanExistingFiles(dirPath));
      return dirPath;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[audio-cache] Failed to initialize disk cache: $e');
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
        final dotIdx = base.indexOf('.');
        final key = dotIdx > 0 ? base.substring(0, dotIdx) : '';
        if (base.endsWith('.part') || base.contains('.part.')) {
          if (key.isEmpty || !_inFlight.containsKey(key)) {
            try {
              await entity.delete();
            } catch (_) {}
          }
          continue;
        }
        if (key.isEmpty || _entries.containsKey(key)) continue;
        try {
          final stat = await entity.stat();
          if (stat.size <= 0) {
            await entity.delete();
            continue;
          }
          if (!_entries.containsKey(key)) {
            _entries[key] = _AudioCacheEntry(
              key: key,
              path: entity.path,
              sizeBytes: stat.size,
              mtime: stat.modified,
            );
            _cachedPathByKey[key] = entity.path;
            _totalBytes += stat.size;
          }
        } catch (_) {}
      }
      if (!_disposed && _totalBytes > _maxBytes) {
        await _evictIfNeeded();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[audio-cache] Background scan failed: $e');
      }
    }
  }

  @override
  String? getCachedPathSync(String cacheKey) {
    if (_disposed || cacheKey.isEmpty) return null;
    final path = _cachedPathByKey[cacheKey];
    if (path == null) return null;
    if (!File(path).existsSync()) {
      _removeEntryFromIndex(cacheKey);
      return null;
    }
    unawaited(_touchEntry(cacheKey));
    return path;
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

  static String _sanitizeExtension(String raw) {
    var trimmed = raw.trim().toLowerCase();
    while (trimmed.startsWith('.')) {
      trimmed = trimmed.substring(1);
    }
    final sanitized = trimmed.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return sanitized.isEmpty ? 'audio' : sanitized;
  }

  static bool _isErrorContentType(String? contentType) {
    if (contentType == null || contentType.trim().isEmpty) return false;
    final mime = contentType.split(';').first.trim().toLowerCase();
    return mime.startsWith('text/') ||
        mime == 'application/json' ||
        mime == 'application/xml' ||
        mime.endsWith('+json') ||
        mime.endsWith('+xml');
  }

  @override
  Future<String?> prefetch(
    String cacheKey,
    Uri uri, {
    String fileExtension = 'audio',
    Map<String, String> headers = const {},
  }) async {
    if (_disposed || cacheKey.isEmpty || _maxBytes <= 0) return null;

    final existingPath = _cachedPathByKey[cacheKey];
    if (existingPath != null) {
      if (await File(existingPath).exists()) {
        await _touchEntry(cacheKey);
        return existingPath;
      }
      _removeEntryFromIndex(cacheKey);
    }

    final inFlight = _inFlight[cacheKey];
    if (inFlight != null) return inFlight;

    final future = _fetchAndStore(
      cacheKey,
      uri,
      fileExtension: fileExtension,
      headers: headers,
    );
    _inFlight[cacheKey] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[cacheKey], future)) {
        unawaited(_inFlight.remove(cacheKey));
      }
    }
  }

  void _removeEntryFromIndex(String key) {
    _cachedPathByKey.remove(key);
    final prev = _entries.remove(key);
    if (prev != null) {
      _totalBytes = (_totalBytes - prev.sizeBytes).clamp(0, _totalBytes);
    }
  }

  Future<String?> _fetchAndStore(
    String cacheKey,
    Uri uri, {
    required String fileExtension,
    required Map<String, String> headers,
  }) async {
    final dirPath = await _ensureScanned();
    if (dirPath == null || _disposed || _maxBytes <= 0) return null;

    // Re-check after scan completes in case warmUp indexed this key.
    final scannedPath = _cachedPathByKey[cacheKey];
    if (scannedPath != null) {
      if (await File(scannedPath).exists()) {
        await _touchEntry(cacheKey);
        return scannedPath;
      }
      _removeEntryFromIndex(cacheKey);
    }

    final safeExt = _sanitizeExtension(fileExtension);
    final targetPath = p.join(dirPath, '$cacheKey.$safeExt');
    final partPath = '$targetPath.part';
    final partFile = File(partPath);
    IOSink? sink;

    try {
      final request = http.Request('GET', uri);
      if (headers.isNotEmpty) {
        request.headers.addAll(headers);
      }
      final response = await _httpClient.send(request).timeout(_connectTimeout);
      if (_disposed ||
          response.statusCode != 200 ||
          _isErrorContentType(response.headers['content-type'])) {
        unawaited(
          response.stream.listen((_) {}, onError: (_) {}).cancel(),
        );
        return null;
      }

      final declaredLength = response.contentLength;
      if (declaredLength != null &&
          (declaredLength == 0 || declaredLength > _maxBytes)) {
        unawaited(
          response.stream.listen((_) {}, onError: (_) {}).cancel(),
        );
        return null;
      }

      final openSink = partFile.openWrite();
      sink = openSink;
      var bytesWritten = 0;
      await for (final chunk in response.stream.timeout(_chunkTimeout)) {
        if (_disposed || _maxBytes <= 0) {
          await openSink.close();
          sink = null;
          await _safeDelete(partFile);
          return null;
        }
        bytesWritten += chunk.length;
        if (bytesWritten > _maxBytes) {
          await openSink.close();
          sink = null;
          await _safeDelete(partFile);
          return null;
        }
        openSink.add(chunk);
      }

      await openSink.flush();
      await openSink.close();
      sink = null;

      if (_disposed ||
          bytesWritten <= 0 ||
          bytesWritten > _maxBytes ||
          (declaredLength != null &&
              declaredLength > 0 &&
              bytesWritten != declaredLength)) {
        await _safeDelete(partFile);
        return null;
      }

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetPath);

      final now = _now();
      try {
        await targetFile.setLastModified(now);
      } catch (_) {}

      final prev = _entries[cacheKey];
      if (prev != null) {
        if (prev.path != targetPath) {
          await _safeDelete(File(prev.path));
        }
        _totalBytes = (_totalBytes - prev.sizeBytes).clamp(0, _totalBytes);
      }
      _entries[cacheKey] = _AudioCacheEntry(
        key: cacheKey,
        path: targetPath,
        sizeBytes: bytesWritten,
        mtime: now,
      );
      _cachedPathByKey[cacheKey] = targetPath;
      _totalBytes += bytesWritten;

      if (_totalBytes > _maxBytes) {
        await _evictIfNeeded(protectKey: cacheKey);
      }
      return targetPath;
    } catch (_) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      await _safeDelete(partFile);
      return null;
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<void> _evictIfNeeded({String? protectKey}) {
    if (_totalBytes <= _maxBytes) return Future.value();
    if (_evicting) {
      _evictAgain = true;
      return _evictFuture ?? Future.value();
    }
    _evicting = true;
    final future = _runEviction(protectKey: protectKey);
    _evictFuture = future;
    return future;
  }

  Future<void> _runEviction({String? protectKey}) async {
    try {
      do {
        _evictAgain = false;
        if (_totalBytes <= _maxBytes) break;
        final candidates = _entries.values.toList()
          ..sort((a, b) => a.mtime.compareTo(b.mtime));
        for (final entry in candidates) {
          if (_totalBytes <= _maxBytes) break;
          if (_protectedKeys.contains(entry.key)) {
            continue;
          }
          if (_maxBytes > 0 &&
              protectKey != null &&
              entry.key == protectKey &&
              candidates.length > 1) {
            continue;
          }
          await _safeDelete(File(entry.path));
          _entries.remove(entry.key);
          _cachedPathByKey.remove(entry.key);
          _totalBytes = (_totalBytes - entry.sizeBytes).clamp(0, _totalBytes);
        }
      } while (_evictAgain && _totalBytes > _maxBytes && !_disposed);
    } finally {
      _evicting = false;
      _evictFuture = null;
    }
  }

  @override
  Future<int> currentSizeBytes() async {
    await _ensureScanned();
    final pendingEvict = _evictFuture;
    if (pendingEvict != null) await pendingEvict;
    return _totalBytes;
  }

  @override
  Future<int> entryCount() async {
    await _ensureScanned();
    final pendingEvict = _evictFuture;
    if (pendingEvict != null) await pendingEvict;
    return _entries.length;
  }

  @override
  Future<void> clear() async {
    final dirPath = await _ensureScanned();
    if (dirPath == null) return;
    final entries = List<_AudioCacheEntry>.of(_entries.values);
    _entries.clear();
    _cachedPathByKey.clear();
    _totalBytes = 0;
    for (final entry in entries) {
      await _safeDelete(File(entry.path));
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
