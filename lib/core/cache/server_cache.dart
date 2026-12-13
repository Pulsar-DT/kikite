import 'dart:collection';

/// Pure-Dart server-namespaced TTL + LRU memory cache.
class ServerCache {
  ServerCache({
    this.defaultTtl = const Duration(minutes: 5),
    this.maxEntries = 400,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration defaultTtl;
  final int maxEntries;
  final DateTime Function() _clock;
  final LinkedHashMap<String, _CacheEntry> _entries =
      LinkedHashMap<String, _CacheEntry>();

  static String _scopedKey(String serverId, String key) => '$serverId::$key';

  int get length => _entries.length;

  /// Returns a typed cached value if present and unexpired; otherwise null.
  T? get<T>(String serverId, String key) {
    final fullKey = _scopedKey(serverId, key);
    final entry = _entries.remove(fullKey);
    if (entry == null) return null;
    if (_clock().isAfter(entry.expiresAt)) {
      return null;
    }
    _entries[fullKey] = entry;
    final val = entry.value;
    if (val is T) return val;
    return null;
  }

  /// Stores a value under `(serverId, key)` with optional custom TTL.
  void set<T>(String serverId, String key, T value, {Duration? ttl}) {
    final fullKey = _scopedKey(serverId, key);
    _entries.remove(fullKey);
    _entries[fullKey] = _CacheEntry(
      serverId: serverId,
      value: value,
      expiresAt: _clock().add(ttl ?? defaultTtl),
    );
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  /// Removes a single entry for a server.
  void invalidate(String serverId, String key) {
    _entries.remove(_scopedKey(serverId, key));
  }

  /// Drops every entry matching `keyPrefix` for the given server.
  void invalidatePrefix(String serverId, String keyPrefix) {
    final scopedPrefix = _scopedKey(serverId, keyPrefix);
    _entries.removeWhere((k, _) => k.startsWith(scopedPrefix));
  }

  /// Drops all cached data for one server.
  void invalidateServer(String serverId) {
    _entries.removeWhere((_, v) => v.serverId == serverId);
  }

  void clear() => _entries.clear();
}

class _CacheEntry {
  const _CacheEntry({
    required this.serverId,
    required this.value,
    required this.expiresAt,
  });

  final String serverId;
  final Object? value;
  final DateTime expiresAt;
}
