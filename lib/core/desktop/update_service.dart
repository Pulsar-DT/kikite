import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/core/logging/app_logger.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../l10n/l10n.dart';
import '../version.dart';
import '../web/web_platform.dart';

void _logUpdateWarn(String message) {
  debugPrint(AppLogger.redactText('[update-service] WARN $message'));
}

/// How Kikite was installed on the current device, which determines whether
/// in-app self-update is supported and which release artifact to pick.
enum KikiteInstallMethod {
  linuxAppImage,
  linuxPackageManager,
  linuxStandalone,
  windowsInstaller,
  windowsPortable,
  macOsAppBundle,
  macOsManaged,
  androidSideload,
  iosManaged,
  web;

  /// Whether this installation method supports 1-click in-app self-update
  /// (atomic replace + relaunch, silent installer launch, DMG open, or
  /// Android Shizuku / PackageInstaller install).
  bool get supportsInAppSelfUpdate => switch (this) {
    KikiteInstallMethod.linuxAppImage ||
    KikiteInstallMethod.windowsInstaller ||
    KikiteInstallMethod.macOsAppBundle ||
    KikiteInstallMethod.androidSideload => true,
    KikiteInstallMethod.linuxPackageManager ||
    KikiteInstallMethod.linuxStandalone ||
    KikiteInstallMethod.windowsPortable ||
    KikiteInstallMethod.macOsManaged ||
    KikiteInstallMethod.iosManaged ||
    KikiteInstallMethod.web => false,
  };

  /// Whether this installation method can download a release artifact directly.
  bool get supportsDownload => switch (this) {
    KikiteInstallMethod.linuxAppImage ||
    KikiteInstallMethod.linuxStandalone ||
    KikiteInstallMethod.windowsInstaller ||
    KikiteInstallMethod.windowsPortable ||
    KikiteInstallMethod.macOsAppBundle ||
    KikiteInstallMethod.androidSideload => true,
    KikiteInstallMethod.linuxPackageManager ||
    KikiteInstallMethod.macOsManaged ||
    KikiteInstallMethod.iosManaged ||
    KikiteInstallMethod.web => false,
  };

  /// Primary action button label shown in update banners and settings.
  String get updateActionLabel => switch (this) {
    KikiteInstallMethod.linuxAppImage => 'Download & Restart',
    KikiteInstallMethod.windowsInstaller ||
    KikiteInstallMethod.androidSideload => 'Download & Install',
    KikiteInstallMethod.macOsAppBundle => 'Download & Open DMG',
    KikiteInstallMethod.linuxStandalone ||
    KikiteInstallMethod.windowsPortable => 'Download',
    KikiteInstallMethod.linuxPackageManager ||
    KikiteInstallMethod.macOsManaged ||
    KikiteInstallMethod.iosManaged => 'View Release',
    KikiteInstallMethod.web => 'Reload',
  };

  /// Localized primary action button label shown in update banners and settings.
  String localizedUpdateActionLabel(AppLocalizations l10n) => switch (this) {
    KikiteInstallMethod.linuxAppImage => l10n.coreAUpdateDownloadAndRestart,
    KikiteInstallMethod.windowsInstaller ||
    KikiteInstallMethod.androidSideload => l10n.coreAUpdateDownloadAndInstall,
    KikiteInstallMethod.macOsAppBundle => l10n.coreAUpdateDownloadAndOpenDmg,
    KikiteInstallMethod.linuxStandalone ||
    KikiteInstallMethod.windowsPortable => l10n.commonDownload,
    KikiteInstallMethod.linuxPackageManager ||
    KikiteInstallMethod.macOsManaged ||
    KikiteInstallMethod.iosManaged => l10n.coreAUpdateViewRelease,
    KikiteInstallMethod.web => l10n.coreAUpdateReload,
  };
}

bool _isParentDirWritable(String filePath) {
  try {
    final parent = File(filePath).parent;
    if (!parent.existsSync()) return false;
    final probe = File(
      p.join(
        parent.path,
        '.kikite_write_probe_${pid}_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    probe.writeAsBytesSync(const []);
    probe.deleteSync();
    return true;
  } catch (_) {
    return false;
  }
}

/// Detects how Kikite is installed on the current platform.
KikiteInstallMethod detectInstallMethod({
  Map<String, String>? envOverride,
  String? executablePathOverride,
  bool? isWebOverride,
  bool? isLinuxOverride,
  bool? isWindowsOverride,
  bool? isMacOsOverride,
  bool? isAndroidOverride,
  bool? isIosOverride,
  bool? hasWindowsUninstallerOverride,
  bool? isAppImageDirWritableOverride,
}) {
  final anyPlatformOverride =
      isWebOverride != null ||
      isLinuxOverride != null ||
      isWindowsOverride != null ||
      isMacOsOverride != null ||
      isAndroidOverride != null ||
      isIosOverride != null;

  final isWeb = isWebOverride ?? (anyPlatformOverride ? false : kIsWeb);
  if (isWeb) return KikiteInstallMethod.web;

  final isLinux =
      isLinuxOverride ?? (anyPlatformOverride ? false : Platform.isLinux);
  final isWindows =
      isWindowsOverride ?? (anyPlatformOverride ? false : Platform.isWindows);
  final isMacOs =
      isMacOsOverride ?? (anyPlatformOverride ? false : Platform.isMacOS);
  final isAndroid =
      isAndroidOverride ?? (anyPlatformOverride ? false : Platform.isAndroid);
  final isIos =
      isIosOverride ?? (anyPlatformOverride ? false : Platform.isIOS);

  final env = envOverride ?? Platform.environment;
  final execPath = (executablePathOverride ?? Platform.resolvedExecutable)
      .trim();

  if (isLinux) {
    final flatpakId = (env['FLATPAK_ID'] ?? '').trim();
    final snap = (env['SNAP'] ?? '').trim();
    if (flatpakId.isNotEmpty || snap.isNotEmpty) {
      return KikiteInstallMethod.linuxPackageManager;
    }

    final appImage = (env['APPIMAGE'] ?? '').trim();
    if (appImage.isNotEmpty) {
      final writable =
          isAppImageDirWritableOverride ?? _isParentDirWritable(appImage);
      return writable
          ? KikiteInstallMethod.linuxAppImage
          : KikiteInstallMethod.linuxStandalone;
    }

    if (execPath.startsWith('/usr/') ||
        execPath.startsWith('/opt/') ||
        execPath.startsWith('/nix/store/')) {
      return KikiteInstallMethod.linuxPackageManager;
    }
    return KikiteInstallMethod.linuxStandalone;
  }

  if (isWindows) {
    if (hasWindowsUninstallerOverride != null) {
      return hasWindowsUninstallerOverride
          ? KikiteInstallMethod.windowsInstaller
          : KikiteInstallMethod.windowsPortable;
    }
    if (execPath.isNotEmpty) {
      final parentDir = File(execPath).parent.path;
      if (File(p.join(parentDir, '.portable')).existsSync()) {
        return KikiteInstallMethod.windowsPortable;
      }
      if (File(p.join(parentDir, 'unins000.exe')).existsSync()) {
        return KikiteInstallMethod.windowsInstaller;
      }
    }
    return KikiteInstallMethod.windowsPortable;
  }

  if (isMacOs) {
    if (execPath.startsWith('/opt/homebrew/') ||
        execPath.startsWith('/usr/local/Caskroom/')) {
      return KikiteInstallMethod.macOsManaged;
    }
    return KikiteInstallMethod.macOsAppBundle;
  }

  if (isAndroid) return KikiteInstallMethod.androidSideload;
  if (isIos) return KikiteInstallMethod.iosManaged;
  return KikiteInstallMethod.linuxStandalone;
}

/// Normalizes an architecture string (or `Platform.version`) to `'arm64'`,
/// `'armv7'`, `'x64'`, or `''`.
String _normalizeArch(String raw) {
  final lower = raw.trim().toLowerCase();
  if (lower.isEmpty) return '';
  if (lower.contains('arm64') || lower.contains('aarch64')) return 'arm64';
  if (lower.contains('armv7') ||
      lower.contains('armeabi') ||
      lower.contains('android_arm"') ||
      lower.contains('linux_arm"')) {
    return 'armv7';
  }
  if (lower.contains('x64') ||
      lower.contains('x86_64') ||
      lower.contains('amd64')) {
    return 'x64';
  }
  return lower;
}

/// Detects the current CPU architecture from [Platform.version].
String detectCurrentArch({String? versionOverride}) {
  if (versionOverride != null) return _normalizeArch(versionOverride);
  if (kIsWeb) return '';
  return _normalizeArch(Platform.version);
}

bool _assetMatchesArch(String lowerName, String arch) {
  if (arch == 'arm64') {
    return lowerName.contains('arm64') || lowerName.contains('aarch64');
  }
  if (arch == 'armv7') {
    return lowerName.contains('armv7') || lowerName.contains('armeabi');
  }
  if (arch == 'x64') {
    return lowerName.contains('x64') ||
        lowerName.contains('x86_64') ||
        lowerName.contains('amd64');
  }
  return false;
}

bool _assetHasConflictingArch(String lowerName, String arch) {
  if (arch == 'arm64') {
    return lowerName.contains('x64') ||
        lowerName.contains('x86_64') ||
        lowerName.contains('amd64') ||
        lowerName.contains('armv7') ||
        lowerName.contains('armeabi');
  }
  if (arch == 'armv7') {
    return lowerName.contains('arm64') ||
        lowerName.contains('aarch64') ||
        lowerName.contains('x64') ||
        lowerName.contains('x86_64') ||
        lowerName.contains('amd64');
  }
  if (arch == 'x64') {
    return lowerName.contains('arm64') ||
        lowerName.contains('aarch64') ||
        lowerName.contains('armv7') ||
        lowerName.contains('armeabi');
  }
  return false;
}

final RegExp _sha256HexPattern = RegExp(r'^[a-fA-F0-9]{64}$');

/// Parses a `SHA256SUMS.txt` file into a map of `filename -> lowercase hex`.
Map<String, String> parseSha256Sums(String text) {
  final result = <String, String>{};
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final match = RegExp(r'^([a-fA-F0-9]{64})\s+[*]?(.+)$').firstMatch(line);
    if (match == null) continue;
    final hash = match.group(1)!.toLowerCase();
    var filename = match.group(2)!.trim();
    if (filename.startsWith('./')) {
      filename = filename.substring(2);
    }
    if (filename.isEmpty) continue;
    result[filename] = hash;
  }
  return result;
}

/// Computes the streaming SHA-256 digest of [file] and compares it against
/// [expectedHex] (case-insensitive).
Future<bool> verifyFileSha256(File file, String expectedHex) async {
  final normalized = expectedHex.trim().toLowerCase();
  if (!_sha256HexPattern.hasMatch(normalized)) return false;
  if (!await file.exists()) return false;
  final digest = await sha256.bind(file.openRead()).first;
  return digest.toString().toLowerCase() == normalized;
}

/// Single downloadable artifact attached to a GitHub release.
@immutable
class DesktopReleaseAsset {
  const DesktopReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

/// Metadata parsed from a GitHub Releases API response.
@immutable
class DesktopReleaseInfo {
  const DesktopReleaseInfo({
    required this.tagName,
    required this.version,
    required this.htmlUrl,
    required this.releaseNotes,
    required this.assets,
  });

  final String tagName;
  final String version;
  final String htmlUrl;
  final String releaseNotes;
  final List<DesktopReleaseAsset> assets;

  /// Returns the `SHA256SUMS.txt` release asset if published with this release.
  DesktopReleaseAsset? get checksumsAsset {
    for (final asset in assets) {
      if (asset.name.toLowerCase() == 'sha256sums.txt') {
        return asset;
      }
    }
    return null;
  }

  /// Picks the best matching release artifact for the active OS, install
  /// method, and CPU architecture.
  DesktopReleaseAsset? pickAssetForCurrentPlatform({
    bool? isLinuxOverride,
    bool? isWindowsOverride,
    bool? isMacOsOverride,
    bool? isAndroidOverride,
    KikiteInstallMethod? installMethod,
    String? archOverride,
  }) {
    if (assets.isEmpty) return null;

    final List<String> extensions;
    String targetArch;

    if (installMethod != null) {
      switch (installMethod) {
        case KikiteInstallMethod.linuxAppImage:
          extensions = const ['.appimage', '.tar.gz', '.deb'];
          targetArch = archOverride != null
              ? _normalizeArch(archOverride)
              : detectCurrentArch();
        case KikiteInstallMethod.linuxStandalone:
          extensions = const ['.tar.gz', '.appimage', '.deb'];
          targetArch = archOverride != null
              ? _normalizeArch(archOverride)
              : detectCurrentArch();
        case KikiteInstallMethod.windowsInstaller:
          extensions = const ['-setup.exe', '.exe', '.msi', '.zip'];
          targetArch = archOverride != null
              ? _normalizeArch(archOverride)
              : detectCurrentArch();
        case KikiteInstallMethod.windowsPortable:
          extensions = const ['.zip', '-setup.exe', '.exe'];
          targetArch = archOverride != null
              ? _normalizeArch(archOverride)
              : detectCurrentArch();
        case KikiteInstallMethod.macOsAppBundle:
          extensions = const ['.dmg', '.zip'];
          targetArch = archOverride != null
              ? _normalizeArch(archOverride)
              : detectCurrentArch();
        case KikiteInstallMethod.androidSideload:
          extensions = const ['.apk'];
          targetArch = archOverride != null
              ? _normalizeArch(archOverride)
              : (detectCurrentArch().isEmpty ? 'arm64' : detectCurrentArch());
        case KikiteInstallMethod.linuxPackageManager:
        case KikiteInstallMethod.macOsManaged:
        case KikiteInstallMethod.iosManaged:
        case KikiteInstallMethod.web:
          return null;
      }
    } else {
      final anyOverride =
          isLinuxOverride != null ||
          isWindowsOverride != null ||
          isMacOsOverride != null ||
          isAndroidOverride != null;
      final isLinux =
          isLinuxOverride ?? (anyOverride ? false : (!kIsWeb && Platform.isLinux));
      final isWindows =
          isWindowsOverride ??
          (anyOverride ? false : (!kIsWeb && Platform.isWindows));
      final isMacOs =
          isMacOsOverride ?? (anyOverride ? false : (!kIsWeb && Platform.isMacOS));
      final isAndroid =
          isAndroidOverride ??
          (anyOverride ? false : (!kIsWeb && Platform.isAndroid));

      extensions = isLinux
          ? const ['.appimage', '.tar.gz', '.deb']
          : isWindows
          ? const ['-setup.exe', '.exe', '.msi', '.zip']
          : isMacOs
          ? const ['.dmg', '.zip']
          : isAndroid
          ? const ['.apk']
          : const <String>[];
      targetArch = archOverride != null
          ? _normalizeArch(archOverride)
          : (isAndroid && detectCurrentArch().isEmpty
                ? 'arm64'
                : detectCurrentArch());
    }

    if (extensions.isEmpty) return null;

    // Pass 1: exact extension + matching CPU architecture.
    if (targetArch.isNotEmpty) {
      for (final ext in extensions) {
        for (final asset in assets) {
          final lower = asset.name.toLowerCase();
          if (lower.endsWith(ext) && _assetMatchesArch(lower, targetArch)) {
            return asset;
          }
        }
      }
    }

    // Pass 2: exact extension + arch-neutral (no conflicting arch in name).
    for (final ext in extensions) {
      for (final asset in assets) {
        final lower = asset.name.toLowerCase();
        if (lower.endsWith(ext) &&
            (targetArch.isEmpty ||
                !_assetHasConflictingArch(lower, targetArch))) {
          return asset;
        }
      }
    }

    // Pass 3: fallback when arch was not explicitly constrained.
    if (archOverride == null) {
      for (final ext in extensions) {
        for (final asset in assets) {
          if (asset.name.toLowerCase().endsWith(ext)) return asset;
        }
      }
    }
    return null;
  }
}

enum DesktopUpdateStatus {
  idle,
  checking,
  upToDate,
  updateAvailable,
  noReleases,
  error,
}

@immutable
class DesktopUpdateCheckResult {
  const DesktopUpdateCheckResult({
    required this.status,
    required this.currentVersion,
    this.release,
    this.errorMessage,
  });

  final DesktopUpdateStatus status;
  final String currentVersion;
  final DesktopReleaseInfo? release;
  final String? errorMessage;
}

/// Compares semantic versions (`1.2.3` vs `v1.2.4+5`) using SemVer 2.0.0
/// precedence rules including dot-separated pre-release identifiers.
int compareSemver(String a, String b) {
  final pa = _ParsedSemver.parse(a);
  final pb = _ParsedSemver.parse(b);

  if (pa.major != pb.major) return pa.major.compareTo(pb.major);
  if (pa.minor != pb.minor) return pa.minor.compareTo(pb.minor);
  if (pa.patch != pb.patch) return pa.patch.compareTo(pb.patch);

  final aPre = pa.preRelease;
  final bPre = pb.preRelease;
  if (aPre.isEmpty && bPre.isEmpty) return 0;
  // A normal version has higher precedence than a pre-release version.
  if (aPre.isEmpty) return 1;
  if (bPre.isEmpty) return -1;

  final len = aPre.length < bPre.length ? aPre.length : bPre.length;
  for (var i = 0; i < len; i++) {
    final ai = aPre[i];
    final bi = bPre[i];
    if (ai == bi) continue;

    final aNum = int.tryParse(ai);
    final bNum = int.tryParse(bi);
    if (aNum != null && bNum != null) {
      return aNum.compareTo(bNum);
    }
    // Numeric identifiers always have lower precedence than non-numeric.
    if (aNum != null) return -1;
    if (bNum != null) return 1;
    return ai.compareTo(bi);
  }
  return aPre.length.compareTo(bPre.length);
}

class _ParsedSemver {
  const _ParsedSemver({
    required this.major,
    required this.minor,
    required this.patch,
    required this.preRelease,
  });

  final int major;
  final int minor;
  final int patch;
  final List<String> preRelease;

  factory _ParsedSemver.parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final withoutBuild = cleaned.split('+').first;
    final dashIdx = withoutBuild.indexOf('-');
    final corePart = dashIdx == -1
        ? withoutBuild
        : withoutBuild.substring(0, dashIdx);
    final prePart = dashIdx == -1 ? '' : withoutBuild.substring(dashIdx + 1);

    final segments = corePart.split('.');
    int partAt(int index) =>
        index < segments.length ? (int.tryParse(segments[index]) ?? 0) : 0;

    return _ParsedSemver(
      major: partAt(0),
      minor: partAt(1),
      patch: partAt(2),
      preRelease: prePart.isEmpty
          ? const []
          : prePart.split('.').where((s) => s.isNotEmpty).toList(),
    );
  }
}

/// GitHub Releases-only desktop auto-updater.
class DesktopUpdateService {
  DesktopUpdateService({
    http.Client? httpClient,
    this.repo = defaultRepo,
    this.currentVersion = defaultAppVersion,
  }) : _client = httpClient ?? http.Client();

  static const String defaultRepo = 'Pulsar-DT/kikite';
  static const String defaultAppVersion = kAppVersion;

  final http.Client _client;
  final String repo;
  final String currentVersion;

  Uri get latestReleaseUri =>
      Uri.https('api.github.com', '/repos/$repo/releases/latest');

  /// Checks GitHub Releases for a version newer than [currentVersion].
  Future<DesktopUpdateCheckResult> checkForUpdates() async {
    try {
      final resp = await _client
          .get(
            latestReleaseUri,
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Kikite-Updater/$defaultAppVersion',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (resp.statusCode == 404) {
        return DesktopUpdateCheckResult(
          status: DesktopUpdateStatus.noReleases,
          currentVersion: currentVersion,
        );
      }
      if (resp.statusCode != 200) {
        return DesktopUpdateCheckResult(
          status: DesktopUpdateStatus.error,
          currentVersion: currentVersion,
          errorMessage: 'GitHub Releases returned HTTP ${resp.statusCode}',
        );
      }

      final data = jsonDecode(resp.body);
      if (data is! Map<String, dynamic>) {
        return DesktopUpdateCheckResult(
          status: DesktopUpdateStatus.error,
          currentVersion: currentVersion,
          errorMessage: 'Unexpected GitHub Releases response format',
        );
      }

      final tag = (data['tag_name'] ?? '').toString().trim();
      final version = tag.replaceFirst(RegExp(r'^[vV]'), '');
      final rawAssets = (data['assets'] as List?) ?? const [];
      final assets = <DesktopReleaseAsset>[
        for (final item in rawAssets)
          if (item is Map<String, dynamic> &&
              (item['browser_download_url'] ?? '').toString().isNotEmpty)
            DesktopReleaseAsset(
              name: (item['name'] ?? 'asset').toString(),
              downloadUrl: item['browser_download_url'].toString(),
              sizeBytes: (item['size'] as num?)?.toInt() ?? 0,
            ),
      ];

      final info = DesktopReleaseInfo(
        tagName: tag.isEmpty ? currentVersion : tag,
        version: version.isEmpty ? currentVersion : version,
        htmlUrl: (data['html_url'] ?? '').toString(),
        releaseNotes: (data['body'] ?? '').toString(),
        assets: assets,
      );

      final newer =
          version.isNotEmpty && compareSemver(version, currentVersion) > 0;
      return DesktopUpdateCheckResult(
        status: newer
            ? DesktopUpdateStatus.updateAvailable
            : DesktopUpdateStatus.upToDate,
        currentVersion: currentVersion,
        release: info,
      );
    } catch (e) {
      return DesktopUpdateCheckResult(
        status: DesktopUpdateStatus.error,
        currentVersion: currentVersion,
        errorMessage: e.toString(),
      );
    }
  }

  static final RegExp _controlCharsPattern = RegExp(r'[\x00-\x1F\x7F]');

  static const Set<String> _allowedGitHubHosts = {
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'codeload.github.com',
  };

  static bool _hasControlChars(String value) =>
      _controlCharsPattern.hasMatch(value);

  static bool _isAllowedGitHubUri(Uri? uri) {
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return false;
    }
    if (uri.userInfo.isNotEmpty) return false;
    return _allowedGitHubHosts.contains(uri.host.toLowerCase());
  }

  Future<File> downloadAsset(
    DesktopReleaseAsset asset, {
    required void Function(double progress) onProgress,
    Directory? destinationDir,
  }) async {
    final rawUrl = asset.downloadUrl.trim();
    final downloadUri = Uri.tryParse(rawUrl);
    if (downloadUri == null ||
        !_isAllowedGitHubUri(downloadUri) ||
        _hasControlChars(rawUrl)) {
      throw ArgumentError.value(
        asset.downloadUrl,
        'asset.downloadUrl',
        'Release asset download URL must be a valid https:// GitHub URL',
      );
    }

    final createdTempDir = destinationDir == null;
    final Directory targetDir;
    if (destinationDir != null) {
      targetDir = destinationDir;
      if (!targetDir.existsSync()) {
        targetDir.createSync(recursive: true);
      }
    } else {
      Directory baseTempDir = Directory.systemTemp;
      if (!kIsWeb && Platform.isAndroid) {
        try {
          baseTempDir = await getTemporaryDirectory();
        } catch (_) {
          baseTempDir = Directory.systemTemp;
        }
      }
      targetDir = await baseTempDir.createTemp('kikite_update_');
      if (!kIsWeb && !Platform.isWindows && !Platform.isAndroid) {
        try {
          final chmod = await Process.run('chmod', ['0700', targetDir.path]);
          if (chmod.exitCode != 0) {
            _logUpdateWarn(
              'chmod 0700 on ${targetDir.path} exited with code '
              '${chmod.exitCode}: ${chmod.stderr}',
            );
          }
        } catch (e) {
          _logUpdateWarn('Failed to chmod 0700 on ${targetDir.path}: $e');
        }
      }
    }

    try {
      final rawSanitized = asset.name.replaceAll(
        RegExp(r'[^A-Za-z0-9._-]'),
        '_',
      );
      final sanitizedName =
          (rawSanitized.isEmpty || rawSanitized == '.' || rawSanitized == '..')
          ? 'release_asset'
          : rawSanitized;
      final file = File('${targetDir.path}/$sanitizedName');

      final req = http.Request('GET', downloadUri)
        ..headers['User-Agent'] = 'Kikite-Updater/$defaultAppVersion';
      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 30));
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        try {
          await streamed.stream
              .drain<void>()
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
        throw HttpException(
          'Release download failed with HTTP ${streamed.statusCode}',
          uri: downloadUri,
        );
      }

      final total = streamed.contentLength ?? asset.sizeBytes;
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in streamed.stream.timeout(
          const Duration(seconds: 30),
        )) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            onProgress((received / total).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
        onProgress(1.0);
      } finally {
        await sink.close();
      }
      return file;
    } catch (_) {
      if (createdTempDir) {
        try {
          if (await targetDir.exists()) {
            await targetDir.delete(recursive: true);
          }
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<String> _downloadTextAsset(DesktopReleaseAsset asset) async {
    final rawUrl = asset.downloadUrl.trim();
    final downloadUri = Uri.tryParse(rawUrl);
    if (downloadUri == null ||
        !_isAllowedGitHubUri(downloadUri) ||
        _hasControlChars(rawUrl)) {
      throw ArgumentError.value(
        asset.downloadUrl,
        'asset.downloadUrl',
        'Release checksums URL must be a valid https:// GitHub URL',
      );
    }
    final resp = await _client
        .get(
          downloadUri,
          headers: const {'User-Agent': 'Kikite-Updater/$defaultAppVersion'},
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException(
        'Checksums download failed with HTTP ${resp.statusCode}',
        uri: downloadUri,
      );
    }
    return resp.body;
  }

  /// Downloads [asset] and, when [release] includes `SHA256SUMS.txt`, verifies
  /// its SHA-256 digest before returning the downloaded file.
  ///
  /// Deletes the downloaded file and throws [StateError] on checksum mismatch.
  Future<File> downloadAndVerifyAsset(
    DesktopReleaseInfo release,
    DesktopReleaseAsset asset, {
    required void Function(double progress) onProgress,
    Directory? destinationDir,
  }) async {
    final file = await downloadAsset(
      asset,
      onProgress: onProgress,
      destinationDir: destinationDir,
    );

    final checksumsAsset = release.checksumsAsset;
    if (checksumsAsset == null) {
      return file;
    }

    try {
      final sumsText = await _downloadTextAsset(checksumsAsset);
      final sums = parseSha256Sums(sumsText);
      final expected = sums[asset.name] ?? sums[p.basename(asset.name)];
      if (expected == null) {
        throw StateError(
          'SHA-256 checksum mismatch: ${asset.name} not found in ${checksumsAsset.name}',
        );
      }
      final valid = await verifyFileSha256(file, expected);
      if (!valid) {
        throw StateError(
          'SHA-256 checksum mismatch for ${asset.name}',
        );
      }
      return file;
    } catch (_) {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
      rethrow;
    }
  }

  static Future<Process> _defaultProcessStarter(
    String executable,
    List<String> arguments, {
    ProcessStartMode mode = ProcessStartMode.normal,
  }) => Process.start(executable, arguments, mode: mode);

  /// Applies a downloaded update artifact according to [installMethod].
  ///
  /// - `linuxAppImage`: atomically replaces `$APPIMAGE` and launches the
  ///   updated AppImage detached; returns `true` so the caller can exit.
  /// - `windowsInstaller`: launches the Inno Setup installer silently with
  ///   `/SILENT /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS`; returns `true`.
  /// - `macOsAppBundle`: opens the `.dmg`; returns `true`.
  /// - Other downloadable methods: opens the downloaded file with the OS handler.
  Future<bool> applyDownloadedUpdate(
    File downloadedFile, {
    KikiteInstallMethod? installMethod,
    String? appImagePathOverride,
    @visibleForTesting
    Future<Process> Function(
      String executable,
      List<String> arguments, {
      ProcessStartMode mode,
    })?
    processStarterOverride,
    @visibleForTesting Future<bool> Function(String path)? openFileOverride,
  }) async {
    if (kIsWeb || !await downloadedFile.exists()) {
      return false;
    }
    final method = installMethod ?? detectInstallMethod();
    final starter = processStarterOverride ?? _defaultProcessStarter;
    final openFile = openFileOverride ?? openDownloadedFile;

    switch (method) {
      case KikiteInstallMethod.linuxAppImage:
        if (!downloadedFile.path.toLowerCase().endsWith('.appimage')) {
          await openFile(downloadedFile.path);
          return false;
        }
        final appImagePath =
            (appImagePathOverride ?? Platform.environment['APPIMAGE'] ?? '')
                .trim();
        if (appImagePath.isEmpty || _hasControlChars(appImagePath)) {
          await openFile(downloadedFile.path);
          return false;
        }
        final stagedPath = '$appImagePath.new';
        final stagedFile = File(stagedPath);
        try {
          await downloadedFile.copy(stagedPath);
          final chmod = await Process.run('chmod', ['+x', stagedPath]);
          if (chmod.exitCode != 0) {
            _logUpdateWarn(
              'chmod +x on $stagedPath exited with code '
              '${chmod.exitCode}: ${chmod.stderr}',
            );
            if (await stagedFile.exists()) {
              await stagedFile.delete();
            }
            return false;
          }
          await stagedFile.rename(appImagePath);
        } catch (e) {
          _logUpdateWarn('Failed to replace AppImage at $appImagePath: $e');
          try {
            if (await stagedFile.exists()) {
              await stagedFile.delete();
            }
          } catch (_) {}
          return false;
        }
        if (downloadedFile.path != appImagePath) {
          try {
            await downloadedFile.delete();
          } catch (_) {}
        }
        try {
          await starter(
            '/bin/sh',
            [
              '-c',
              'i=0; while kill -0 "\$1" 2>/dev/null && [ \$i -lt 100 ]; do sleep 0.1; i=\$((i+1)); done; exec "\$2"',
              '_',
              '$pid',
              appImagePath,
            ],
            mode: ProcessStartMode.detached,
          );
          return true;
        } catch (e) {
          _logUpdateWarn(
            'Failed to relaunch updated AppImage $appImagePath: $e',
          );
          return false;
        }

      case KikiteInstallMethod.windowsInstaller:
        if (!downloadedFile.path.toLowerCase().endsWith('.exe')) {
          await openFile(downloadedFile.path);
          return false;
        }
        try {
          await starter(
            downloadedFile.path,
            const ['/SILENT', '/CLOSEAPPLICATIONS', '/RESTARTAPPLICATIONS'],
            mode: ProcessStartMode.detached,
          );
          return true;
        } catch (e) {
          _logUpdateWarn(
            'Failed to launch Windows installer ${downloadedFile.path}: $e',
          );
          return false;
        }

      case KikiteInstallMethod.androidSideload:
        final res = await AndroidUpdaterBridge.installApk(downloadedFile.path);
        if (!res.ok) {
          throw StateError(res.message);
        }
        return true;

      case KikiteInstallMethod.macOsAppBundle:
      case KikiteInstallMethod.linuxStandalone:
      case KikiteInstallMethod.windowsPortable:
        return openDownloadedFile(downloadedFile.path);

      case KikiteInstallMethod.linuxPackageManager:
      case KikiteInstallMethod.macOsManaged:
      case KikiteInstallMethod.iosManaged:
      case KikiteInstallMethod.web:
        return false;
    }
  }

  /// Opens a verified HTTPS GitHub release URL in the desktop system browser.
  static Future<bool> openReleasePage(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || _hasControlChars(trimmed)) {
      return Future<bool>.value(false);
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !_isAllowedGitHubUri(uri)) {
      return Future<bool>.value(false);
    }
    return openExternalUrl(uri.toString());
  }

  /// Opens an `http` or `https` URL in the active browser or OS default browser.
  static Future<bool> openExternalUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || _hasControlChars(trimmed)) {
      return false;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return false;
    }
    final safeUrl = uri.toString();
    if (_hasControlChars(safeUrl)) {
      return false;
    }
    if (kIsWeb) {
      return openWebUrl(safeUrl);
    }
    try {
      if (Platform.isLinux) {
        await Process.start('xdg-open', [safeUrl]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [safeUrl]);
        return true;
      }
      if (Platform.isWindows) {
        await Process.start('rundll32.exe', [
          'url.dll,FileProtocolHandler',
          safeUrl,
        ]);
        return true;
      }
      if (Platform.isAndroid) {
        return await AndroidUpdaterBridge.openExternalUrl(safeUrl);
      }
      if (Platform.isIOS) {
        return await const MethodChannel('kikite/platform').invokeMethod<bool>(
              'openExternalUrl',
              <String, dynamic>{'url': safeUrl},
            ) ??
            false;
      }
    } catch (e) {
      _logUpdateWarn('Failed to launch external URL $safeUrl: $e');
    }
    return false;
  }

  /// Opens a downloaded local file with the OS default handler on desktop.
  static Future<bool> openDownloadedFile(String rawPath) async {
    if (kIsWeb) return false;
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || _hasControlChars(trimmed)) {
      return false;
    }
    final file = File(trimmed);
    if (!await file.exists()) {
      return false;
    }
    try {
      if (Platform.isLinux) {
        await Process.start('xdg-open', [file.path]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [file.path]);
        return true;
      }
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [file.path]);
        return true;
      }
    } catch (e) {
      _logUpdateWarn('Failed to open downloaded file $trimmed: $e');
    }
    return false;
  }

  /// Reveals a downloaded local file in the OS file manager on desktop.
  static Future<bool> revealInFolder(String rawPath) async {
    if (kIsWeb) return false;
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || _hasControlChars(trimmed)) {
      return false;
    }
    final file = File(trimmed);
    final dirPath = file.parent.path;
    try {
      if (Platform.isLinux) {
        await Process.start('xdg-open', [dirPath]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', ['-R', file.path]);
        return true;
      }
      if (Platform.isWindows) {
        await Process.start('explorer.exe', ['/select,${file.path}']);
        return true;
      }
    } catch (e) {
      _logUpdateWarn('Failed to reveal downloaded file $trimmed: $e');
    }
    return false;
  }

  void dispose() => _client.close();
}

/// Snapshot of Shizuku availability and permission on Android.
@immutable
class AndroidShizukuStatus {
  const AndroidShizukuStatus({
    required this.available,
    required this.authorized,
    this.shouldShowRationale = false,
    this.version = -1,
  });

  final bool available;
  final bool authorized;
  final bool shouldShowRationale;
  final int version;

  factory AndroidShizukuStatus.fromMap(Map<Object?, Object?>? raw) {
    if (raw == null) {
      return const AndroidShizukuStatus(available: false, authorized: false);
    }
    final rawVersion = raw['version'];
    final version = rawVersion is num ? rawVersion.toInt() : -1;
    return AndroidShizukuStatus(
      available: raw['available'] == true,
      authorized: raw['authorized'] == true,
      shouldShowRationale: raw['shouldShowRationale'] == true,
      version: version,
    );
  }
}

/// Outcome of requesting Shizuku permission on Android.
@immutable
class ShizukuPermissionRequestResult {
  const ShizukuPermissionRequestResult({
    required this.granted,
    required this.status,
    this.message = '',
  });

  final bool granted;
  final String status;
  final String message;

  bool get isRationaleRequired => status == 'rationale_required';
  bool get isTimeout => status == 'timeout';
  bool get isDenied => status == 'denied';
  bool get isUnavailable => status == 'unavailable';
  bool get isError => status == 'error';

  factory ShizukuPermissionRequestResult.fromRaw(Object? raw) {
    if (raw is bool) {
      return ShizukuPermissionRequestResult(
        granted: raw,
        status: raw ? 'granted' : 'denied',
      );
    }
    if (raw is Map) {
      final granted = raw['granted'] == true;
      final rawStatus = raw['status']?.toString().trim() ?? '';
      final status = rawStatus.isNotEmpty
          ? rawStatus
          : (granted ? 'granted' : 'denied');
      final message = raw['message']?.toString().trim() ?? '';
      return ShizukuPermissionRequestResult(
        granted: granted,
        status: status,
        message: message,
      );
    }
    return const ShizukuPermissionRequestResult(
      granted: false,
      status: 'error',
      message: 'Unexpected Shizuku permission response.',
    );
  }
}

/// Result returned by Android's two-tier APK installer.
@immutable
class AndroidApkInstallResult {
  const AndroidApkInstallResult({
    required this.ok,
    required this.method,
    required this.message,
  });

  final bool ok;
  final String method;
  final String message;
}

/// Platform channel bridge for Android's Shizuku + PackageInstaller updater.
class AndroidUpdaterBridge {
  static const MethodChannel _channel = MethodChannel('kikite/android_updater');
  static final StreamController<AndroidShizukuStatus> _shizukuController =
      StreamController<AndroidShizukuStatus>.broadcast();
  static bool _handlerInstalled = false;

  @visibleForTesting
  static bool? isAndroidOverride;

  static bool get _isAndroid =>
      isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Broadcast stream of Shizuku binder availability/authorization updates
  /// pushed from Android when the Shizuku binder arrives or disconnects.
  static Stream<AndroidShizukuStatus> get shizukuStatusStream {
    if (_isAndroid && !_handlerInstalled) {
      _handlerInstalled = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onShizukuBinderChanged') {
          final args = call.arguments;
          if (args is Map) {
            _shizukuController.add(AndroidShizukuStatus.fromMap(args));
          }
        }
      });
    }
    return _shizukuController.stream;
  }

  static Future<AndroidShizukuStatus> getShizukuStatus() async {
    if (!_isAndroid) {
      return const AndroidShizukuStatus(available: false, authorized: false);
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getShizukuStatus',
      );
      return AndroidShizukuStatus.fromMap(raw);
    } catch (_) {
      return const AndroidShizukuStatus(available: false, authorized: false);
    }
  }

  static Future<ShizukuPermissionRequestResult>
  requestShizukuPermission() async {
    if (!_isAndroid) {
      return const ShizukuPermissionRequestResult(
        granted: false,
        status: 'unavailable',
        message: 'Shizuku is only supported on Android.',
      );
    }
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'requestShizukuPermission',
      );
      return ShizukuPermissionRequestResult.fromRaw(raw);
    } catch (e) {
      return ShizukuPermissionRequestResult(
        granted: false,
        status: 'error',
        message: e.toString(),
      );
    }
  }

  static Future<bool> openShizukuApp() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openShizukuApp') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<AndroidApkInstallResult> installApk(
    String apkPath, {
    bool preferShizuku = true,
  }) async {
    if (!_isAndroid) {
      return const AndroidApkInstallResult(
        ok: false,
        method: 'error',
        message: 'Android APK installation is only supported on Android.',
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'installApk',
        <String, dynamic>{
          'apkPath': apkPath,
          'preferShizuku': preferShizuku,
        },
      );
      return AndroidApkInstallResult(
        ok: raw?['ok'] == true,
        method: (raw?['method'] as String?) ?? 'error',
        message: (raw?['message'] as String?) ?? 'Failed to install APK.',
      );
    } catch (e) {
      return AndroidApkInstallResult(
        ok: false,
        method: 'error',
        message: e.toString(),
      );
    }
  }

  static Future<bool> openExternalUrl(String url) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'openExternalUrl',
            <String, dynamic>{'url': url},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
