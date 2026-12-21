import 'dart:async';
import 'dart:io' show Directory;

import 'secure_credential_store_io.dart'
    if (dart.library.js_interop) 'secure_credential_store_web.dart' as impl;

/// Platform-backed store for server authentication credentials (passwords and
/// API keys), keeping secrets out of the plaintext SQLite database.
abstract class SecureCredentialStore {
  /// Creates the default platform-appropriate persistent credential store.
  factory SecureCredentialStore({
    Directory? overrideDir,
    List<Directory>? legacyFallbackDirs,
  }) => impl.createDefaultSecureCredentialStore(
    overrideDir: overrideDir,
    legacyFallbackDirs: legacyFallbackDirs,
  );

  /// Creates a volatile in-memory credential store (intended for headless tests
  /// and in-memory databases).
  factory SecureCredentialStore.inMemory([Map<String, String>? initial]) =>
      InMemorySecureCredentialStore(initial);

  /// Reads the stored credential for [serverId], or `null` if absent.
  Future<String?> read(String serverId);

  /// Persists [credential] for [serverId]. Passing an empty string removes it.
  Future<void> write(String serverId, String credential);

  /// Deletes any stored credential for [serverId].
  Future<void> delete(String serverId);

  /// Removes all stored credentials.
  Future<void> clearAll();
}

/// Returns the default persistent [SecureCredentialStore] for the current
/// platform.
SecureCredentialStore createDefaultSecureCredentialStore({
  Directory? overrideDir,
  List<Directory>? legacyFallbackDirs,
}) => impl.createDefaultSecureCredentialStore(
  overrideDir: overrideDir,
  legacyFallbackDirs: legacyFallbackDirs,
);

/// Simple in-memory implementation of [SecureCredentialStore] for tests.
class InMemorySecureCredentialStore implements SecureCredentialStore {
  InMemorySecureCredentialStore([Map<String, String>? initial])
    : _entries = <String, String>{...?initial};

  final Map<String, String> _entries;

  @override
  Future<String?> read(String serverId) async {
    if (serverId.isEmpty) return null;
    return _entries[serverId];
  }

  @override
  Future<void> write(String serverId, String credential) async {
    if (serverId.isEmpty) return;
    if (credential.isEmpty) {
      _entries.remove(serverId);
    } else {
      _entries[serverId] = credential;
    }
  }

  @override
  Future<void> delete(String serverId) async {
    _entries.remove(serverId);
  }

  @override
  Future<void> clearAll() async {
    _entries.clear();
  }
}
