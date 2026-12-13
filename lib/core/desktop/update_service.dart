import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../web/web_platform.dart';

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

  /// Picks the best matching desktop artifact for the active OS.
  DesktopReleaseAsset? pickAssetForCurrentPlatform({
    bool? isLinuxOverride,
    bool? isWindowsOverride,
    bool? isMacOsOverride,
  }) {
    if (assets.isEmpty) return null;
    final isLinux = isLinuxOverride ?? (!kIsWeb && Platform.isLinux);
    final isWindows = isWindowsOverride ?? (!kIsWeb && Platform.isWindows);
    final isMacOs = isMacOsOverride ?? (!kIsWeb && Platform.isMacOS);

    final extensions = isLinux
        ? const ['.appimage', '.tar.gz', '.deb']
        : isWindows
        ? const ['.exe', '.msi', '.zip']
        : isMacOs
        ? const ['.dmg', '.zip']
        : const <String>[];

    for (final ext in extensions) {
      for (final asset in assets) {
        if (asset.name.toLowerCase().endsWith(ext)) return asset;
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

/// Compares semantic versions (`1.2.3` vs `v1.2.4+5`).
int compareSemver(String a, String b) {
  List<int> parseCore(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final withoutBuild = cleaned.split('+').first;
    final core = withoutBuild.split('-').first;
    return core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  final pa = parseCore(a);
  final pb = parseCore(b);
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final va = i < pa.length ? pa[i] : 0;
    final vb = i < pb.length ? pb[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  final aPre = a.split('+').first.contains('-');
  final bPre = b.split('+').first.contains('-');
  if (aPre != bPre) return aPre ? -1 : 1;
  return 0;
}

/// GitHub Releases-only desktop auto-updater.
class DesktopUpdateService {
  DesktopUpdateService({
    http.Client? httpClient,
    this.repo = defaultRepo,
    this.currentVersion = defaultAppVersion,
  }) : _client = httpClient ?? http.Client();

  static const String defaultRepo = 'rapidfuge/kikite';
  static const String defaultAppVersion = '1.0.0';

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

  Future<File> downloadAsset(
    DesktopReleaseAsset asset, {
    required void Function(double progress) onProgress,
    Directory? destinationDir,
  }) async {
    final targetDir = destinationDir ?? Directory.systemTemp;
    if (!targetDir.existsSync()) {
      targetDir.createSync(recursive: true);
    }
    final sanitizedName = asset.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${targetDir.path}/$sanitizedName');

    final req = http.Request('GET', Uri.parse(asset.downloadUrl))
      ..headers['User-Agent'] = 'Kikite-Updater/$defaultAppVersion';
    final streamed = await _client.send(req);
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw HttpException(
        'Release download failed with HTTP ${streamed.statusCode}',
        uri: Uri.parse(asset.downloadUrl),
      );
    }

    final total = streamed.contentLength ?? asset.sizeBytes;
    var received = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in streamed.stream) {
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
  }

  /// Opens a verified HTTPS GitHub release URL in the desktop system browser.
  static Future<bool> openReleasePage(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return Future<bool>.value(false);
    }
    return openExternalUrl(uri.toString());
  }

  /// Opens an `http` or `https` URL in the active browser or OS default browser.
  static Future<bool> openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return false;
    }
    if (kIsWeb) {
      return openWebUrl(uri.toString());
    }
    try {
      if (Platform.isLinux) {
        await Process.start('xdg-open', [uri.toString()]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [uri.toString()]);
        return true;
      }
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', uri.toString()]);
        return true;
      }
    } catch (_) {}
    return false;
  }

  void dispose() => _client.close();
}
