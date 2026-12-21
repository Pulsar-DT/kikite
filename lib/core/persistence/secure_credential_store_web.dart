import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'secure_credential_store.dart';

SecureCredentialStore createDefaultSecureCredentialStore({
  Object? overrideDir,
  List<Object>? legacyFallbackDirs,
}) => _WebSecureCredentialStore();

class _WebSecureCredentialStore implements SecureCredentialStore {
  static const String _storageKey = 'kikite.secure.credentials.v1';
  final Map<String, String> _memoryFallback = <String, String>{};

  JSObject? _localStorage() {
    try {
      final storage = globalContext['localStorage'];
      if (storage == null || storage.isUndefinedOrNull) return null;
      return storage as JSObject;
    } catch (_) {
      return null;
    }
  }

  Map<String, String> _readMap() {
    final storage = _localStorage();
    if (storage == null) return Map<String, String>.from(_memoryFallback);
    try {
      final raw = storage.callMethod<JSAny?>('getItem'.toJS, _storageKey.toJS);
      if (raw == null || raw.isUndefinedOrNull) return <String, String>{};
      final text = (raw as JSString).toDart.trim();
      if (text.isEmpty) return <String, String>{};
      final decoded = jsonDecode(utf8.decode(base64Url.decode(text)));
      if (decoded is! Map<String, dynamic>) return <String, String>{};
      return <String, String>{
        for (final entry in decoded.entries)
          if (entry.value is String && (entry.value as String).isNotEmpty)
            entry.key: entry.value as String,
      };
    } catch (_) {
      return <String, String>{};
    }
  }

  void _writeMap(Map<String, String> map) {
    _memoryFallback
      ..clear()
      ..addAll(map);
    final storage = _localStorage();
    if (storage == null) return;
    try {
      final encoded = base64UrlEncode(utf8.encode(jsonEncode(map)));
      storage.callMethod<JSAny?>(
        'setItem'.toJS,
        _storageKey.toJS,
        encoded.toJS,
      );
    } catch (_) {
      // Ignore quota / private-browsing errors.
    }
  }

  @override
  Future<String?> read(String serverId) async {
    if (serverId.isEmpty) return null;
    return _readMap()[serverId];
  }

  @override
  Future<void> write(String serverId, String credential) async {
    if (serverId.isEmpty) return;
    final map = _readMap();
    if (credential.isEmpty) {
      map.remove(serverId);
    } else {
      map[serverId] = credential;
    }
    _writeMap(map);
  }

  @override
  Future<void> delete(String serverId) async {
    if (serverId.isEmpty) return;
    final map = _readMap();
    if (map.remove(serverId) != null) {
      _writeMap(map);
    }
  }

  @override
  Future<void> clearAll() async {
    _memoryFallback.clear();
    final storage = _localStorage();
    if (storage == null) return;
    try {
      storage.callMethod<JSAny?>('removeItem'.toJS, _storageKey.toJS);
    } catch (_) {}
  }
}
