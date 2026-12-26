import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'secure_credential_store.dart';

SecureCredentialStore createDefaultSecureCredentialStore({
  Directory? overrideDir,
  List<Directory>? legacyFallbackDirs,
}) => _EncryptedFileCredentialStore(overrideDir, legacyFallbackDirs);

/// Encrypted, authenticated local vault storing server credentials outside
/// SQLite using Encrypt-then-MAC (`SHA-256` CTR + `HMAC-SHA256`) with a
/// per-installation 256-bit key protected by `0700`/`0600` file permissions.
class _EncryptedFileCredentialStore implements SecureCredentialStore {
  _EncryptedFileCredentialStore([this._overrideDir, this._legacyFallbackDirs]);

  static const String _dirName = 'kikite_secure';
  static const String _keyFileName = '.vault.key';
  static const String _vaultFileName = 'credentials.vault';
  static const int _version = 1;
  static const int _ivLength = 16;
  static const int _macLength = 32;

  final Directory? _overrideDir;
  final List<Directory>? _legacyFallbackDirs;
  final Random _random = Random.secure();

  Future<void> _opTail = Future<void>.value();
  Directory? _resolvedDir;
  Uint8List? _masterKey;
  Map<String, String>? _cache;

  Future<T> _serialized<T>(Future<T> Function() fn) {
    final next = _opTail.then((_) => fn());
    _opTail = next.then((_) {}, onError: (_) {});
    return next;
  }

  @override
  Future<String?> read(String serverId) {
    if (serverId.isEmpty) return Future<String?>.value(null);
    return _serialized(() async {
      final map = await _loadMap();
      return map[serverId];
    });
  }

  @override
  Future<void> write(String serverId, String credential) {
    if (serverId.isEmpty) return Future<void>.value();
    return _serialized(() async {
      final map = await _loadMap();
      if (credential.isEmpty) {
        if (!map.containsKey(serverId)) return;
        map.remove(serverId);
      } else {
        if (map[serverId] == credential) return;
        map[serverId] = credential;
      }
      await _persistMap(map);
    });
  }

  @override
  Future<void> delete(String serverId) {
    if (serverId.isEmpty) return Future<void>.value();
    return _serialized(() async {
      final map = await _loadMap();
      if (!map.containsKey(serverId)) return;
      map.remove(serverId);
      await _persistMap(map);
    });
  }

  @override
  Future<void> clearAll() {
    return _serialized(() async {
      _cache = <String, String>{};
      final dir = await _ensureDir();
      final vaultFile = File(p.join(dir.path, _vaultFileName));
      if (await vaultFile.exists()) {
        await vaultFile.delete();
      }
    });
  }

  Future<Directory> _ensureDir() async {
    final cached = _resolvedDir;
    if (cached != null && await cached.exists()) return cached;

    Directory base;
    if (_overrideDir != null) {
      base = _overrideDir;
    } else {
      try {
        final support = await getApplicationSupportDirectory();
        base = Directory(p.join(support.path, _dirName));
      } catch (_) {
        base = Directory(p.join(Directory.systemTemp.path, _dirName));
      }
    }
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    await _chmodPosix(base.path, '0700');
    _resolvedDir = base;
    return base;
  }

  Future<Uint8List> _loadOrCreateMasterKey(Directory dir) async {
    final existing = _masterKey;
    if (existing != null) return existing;

    final keyFile = File(p.join(dir.path, _keyFileName));
    if (await keyFile.exists()) {
      try {
        final raw = await keyFile.readAsString();
        final decoded = base64Url.decode(raw.trim());
        if (decoded.length == 32) {
          final key = Uint8List.fromList(decoded);
          _masterKey = key;
          return key;
        }
      } catch (_) {
        // Corrupt key file; regenerate below.
      }
    }

    final generated = Uint8List.fromList(
      List<int>.generate(32, (_) => _random.nextInt(256)),
    );
    await _atomicWriteString(
      keyFile,
      base64UrlEncode(generated),
    );
    _masterKey = generated;
    return generated;
  }

  Future<Uint8List?> _readExistingMasterKey(Directory dir) async {
    final keyFile = File(p.join(dir.path, _keyFileName));
    if (!await keyFile.exists()) return null;
    try {
      final raw = await keyFile.readAsString();
      final decoded = base64Url.decode(raw.trim());
      if (decoded.length == 32) {
        return Uint8List.fromList(decoded);
      }
    } catch (_) {
      // Unreadable or corrupt key file.
    }
    return null;
  }

  List<Directory> _resolveLegacyFallbackDirs(Directory primaryDir) {
    final explicit = _legacyFallbackDirs;
    if (explicit != null) {
      return explicit
          .where((d) => p.normalize(d.path) != p.normalize(primaryDir.path))
          .toList();
    }
    if (_overrideDir != null || !Platform.isLinux) {
      return const <Directory>[];
    }
    final env = Platform.environment;
    final xdgData = env['XDG_DATA_HOME'];
    final home = env['HOME'];
    final dataRoot = (xdgData != null && xdgData.isNotEmpty)
        ? xdgData
        : (home != null && home.isNotEmpty ? p.join(home, '.local', 'share') : '');
    if (dataRoot.isEmpty) return const <Directory>[];

    // v0.0.85 wrote credentials to $XDG_DATA_HOME/kikite/kikite_secure before
    // LinuxKikitePathProvider restored com.pulsar.kikite as the support dir.
    final legacyDir = Directory(p.join(dataRoot, 'kikite', _dirName));
    if (p.normalize(legacyDir.path) == p.normalize(primaryDir.path)) {
      return const <Directory>[];
    }
    return <Directory>[legacyDir];
  }

  Future<(Map<String, String>, DateTime?)> _readVaultFromDir(
    Directory dir, {
    Uint8List? keyOverride,
  }) async {
    final vaultFile = File(p.join(dir.path, _vaultFileName));
    if (!await vaultFile.exists()) {
      return (<String, String>{}, null);
    }
    final key = keyOverride ?? await _readExistingMasterKey(dir);
    if (key == null) {
      return (<String, String>{}, null);
    }
    final result = <String, String>{};
    DateTime? mtime;
    try {
      mtime = (await vaultFile.stat()).modified;
      final blob = await vaultFile.readAsBytes();
      final plain = _decrypt(blob, key);
      if (plain != null) {
        final decoded = jsonDecode(utf8.decode(plain));
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is String && (entry.value as String).isNotEmpty) {
              result[entry.key] = entry.value as String;
            }
          }
        }
      }
    } catch (_) {
      // Treat unreadable/tampered vault as empty rather than crashing boot.
    }
    return (result, mtime);
  }

  Future<Map<String, String>> _loadMap() async {
    final cached = _cache;
    if (cached != null) return cached;

    final dir = await _ensureDir();
    final key = await _loadOrCreateMasterKey(dir);
    final (result, primaryMtime) = await _readVaultFromDir(
      dir,
      keyOverride: key,
    );

    var migrated = false;
    for (final legacyDir in _resolveLegacyFallbackDirs(dir)) {
      if (!await legacyDir.exists()) continue;
      final (legacyEntries, legacyMtime) = await _readVaultFromDir(legacyDir);
      if (legacyEntries.isEmpty) continue;
      final legacyIsNewer =
          legacyMtime != null &&
          (primaryMtime == null || legacyMtime.isAfter(primaryMtime));
      for (final entry in legacyEntries.entries) {
        final existing = result[entry.key];
        if (existing == null || (legacyIsNewer && existing != entry.value)) {
          result[entry.key] = entry.value;
          migrated = true;
        }
      }
    }

    if (migrated) {
      try {
        await _persistMap(result);
      } catch (_) {
        // Keep migrated entries in memory even if disk write fails.
      }
    }

    _cache = result;
    return result;
  }

  Future<void> _persistMap(Map<String, String> map) async {
    final dir = await _ensureDir();
    final key = await _loadOrCreateMasterKey(dir);
    final vaultFile = File(p.join(dir.path, _vaultFileName));
    final payload = utf8.encode(jsonEncode(map));
    final encrypted = _encrypt(Uint8List.fromList(payload), key);
    await _atomicWriteBytes(vaultFile, encrypted);
  }

  Uint8List _encrypt(Uint8List plaintext, Uint8List masterKey) {
    final encKey = _deriveSubkey(masterKey, 'kikite.vault.enc.v1');
    final macKey = _deriveSubkey(masterKey, 'kikite.vault.mac.v1');
    final iv = Uint8List.fromList(
      List<int>.generate(_ivLength, (_) => _random.nextInt(256)),
    );
    final ciphertext = _xorKeystream(plaintext, encKey, iv);

    final body = Uint8List(1 + _ivLength + ciphertext.length);
    body[0] = _version;
    body.setRange(1, 1 + _ivLength, iv);
    body.setRange(1 + _ivLength, body.length, ciphertext);

    final tag = Hmac(sha256, macKey).convert(body).bytes;
    final out = Uint8List(body.length + _macLength);
    out.setRange(0, body.length, body);
    out.setRange(body.length, out.length, tag);
    return out;
  }

  Uint8List? _decrypt(Uint8List blob, Uint8List masterKey) {
    if (blob.length < 1 + _ivLength + _macLength) return null;
    if (blob[0] != _version) return null;

    final macStart = blob.length - _macLength;
    final body = blob.sublist(0, macStart);
    final tag = blob.sublist(macStart);

    final macKey = _deriveSubkey(masterKey, 'kikite.vault.mac.v1');
    final expectedTag = Hmac(sha256, macKey).convert(body).bytes;
    if (!_constantTimeEquals(tag, expectedTag)) return null;

    final encKey = _deriveSubkey(masterKey, 'kikite.vault.enc.v1');
    final iv = body.sublist(1, 1 + _ivLength);
    final ciphertext = body.sublist(1 + _ivLength);
    return _xorKeystream(ciphertext, encKey, iv);
  }

  static List<int> _deriveSubkey(Uint8List masterKey, String label) =>
      Hmac(sha256, masterKey).convert(utf8.encode(label)).bytes;

  static Uint8List _xorKeystream(
    Uint8List input,
    List<int> encKey,
    Uint8List iv,
  ) {
    final out = Uint8List(input.length);
    final blockInput = Uint8List(iv.length + 4)..setRange(0, iv.length, iv);
    var offset = 0;
    var counter = 0;
    while (offset < input.length) {
      blockInput[iv.length] = (counter >> 24) & 0xff;
      blockInput[iv.length + 1] = (counter >> 16) & 0xff;
      blockInput[iv.length + 2] = (counter >> 8) & 0xff;
      blockInput[iv.length + 3] = counter & 0xff;
      final block = Hmac(sha256, encKey).convert(blockInput).bytes;
      final take = min(block.length, input.length - offset);
      for (var i = 0; i < take; i++) {
        out[offset + i] = input[offset + i] ^ block[i];
      }
      offset += take;
      counter++;
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static Future<void> _atomicWriteString(File target, String content) =>
      _atomicWriteBytes(target, Uint8List.fromList(utf8.encode(content)));

  static Future<void> _atomicWriteBytes(File target, Uint8List bytes) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await _chmodPosix(tmp.path, '0600');
    try {
      await tmp.rename(target.path);
    } on FileSystemException {
      if (!Platform.isWindows || !await target.exists()) {
        rethrow;
      }
      await target.delete();
      await tmp.rename(target.path);
    }
  }

  static Future<void> _chmodPosix(String path, String mode) async {
    if (Platform.isWindows) return;
    try {
      await Process.run('chmod', [mode, path]);
    } catch (_) {
      // Best-effort POSIX permission hardening.
    }
  }
}
