import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../version.dart';

import '../logging/app_logger.dart';

/// Metadata for a GitHub release of Kikite.
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.version,
    required this.htmlUrl,
    required this.releaseNotes,
    this.publishedAt,
  });

  final String tagName;
  final String version;
  final String htmlUrl;
  final String releaseNotes;
  final DateTime? publishedAt;

  factory ReleaseInfo.fromGitHubJson(Map<String, dynamic> json) {
    final rawTag = (json['tag_name'] as String? ?? '').trim();
    final rawHtmlUrl = (json['html_url'] as String? ?? '').trim();
    final rawBody = (json['body'] as String? ?? '').trim();
    final rawPublished = json['published_at'] as String?;

    return ReleaseInfo(
      tagName: rawTag,
      version: normalizeVersion(rawTag),
      htmlUrl: rawHtmlUrl,
      releaseNotes: rawBody,
      publishedAt: rawPublished != null && rawPublished.isNotEmpty
          ? DateTime.tryParse(rawPublished)
          : null,
    );
  }

  @override
  String toString() =>
      'ReleaseInfo(tagName: $tagName, version: $version, htmlUrl: $htmlUrl)';
}

/// Result returned by [UpdateChecker.checkForUpdate].
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.updateAvailable,
    this.latestRelease,
    required this.currentVersion,
    this.skipped = false,
    this.error,
  });

  final bool updateAvailable;
  final ReleaseInfo? latestRelease;
  final String currentVersion;
  final bool skipped;
  final String? error;

  @override
  String toString() =>
      'UpdateCheckResult(updateAvailable: $updateAvailable, '
      'latest: ${latestRelease?.version}, current: $currentVersion, '
      'skipped: $skipped, error: $error)';
}

/// Strips whitespace, an optional leading `v`/`V`, and optional `+build` suffix.
String normalizeVersion(String raw) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
    cleaned = cleaned.substring(1);
  }
  final plusIdx = cleaned.indexOf('+');
  if (plusIdx != -1) {
    cleaned = cleaned.substring(0, plusIdx);
  }
  return cleaned;
}

/// Pure SemVer 2.0.0 comparator supporting an optional `v` prefix, `+build`
/// metadata (ignored for precedence), and `-prerelease` identifiers.
///
/// Returns a negative value if [a] < [b], `0` if equal, or a positive value
/// if [a] > [b].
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
    final normalized = normalizeVersion(raw);
    final dashIdx = normalized.indexOf('-');
    final corePart = dashIdx == -1
        ? normalized
        : normalized.substring(0, dashIdx);
    final prePart = dashIdx == -1 ? '' : normalized.substring(dashIdx + 1);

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

/// Checks GitHub Releases for newer versions of Kikite.
class UpdateChecker {
  UpdateChecker({
    this._httpClient,
    Future<String> Function()? currentVersionProvider,
    DateTime Function()? now,
    Uri? latestReleaseUri,
    this._timeout = const Duration(seconds: 10),
    this._logger,
  }) : _currentVersionProvider =
           currentVersionProvider ?? (() async => defaultAppVersion),
       _now = now ?? DateTime.now,
       _latestReleaseUri = latestReleaseUri ?? defaultLatestReleaseUri;

  static const String defaultAppVersion = kAppVersion;
  static final Uri defaultLatestReleaseUri = Uri.parse(
    'https://api.github.com/repos/Pulsar-DT/kikite/releases/latest',
  );
  static const Map<String, String> requestHeaders = {
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'Kikite',
  };

  final http.Client? _httpClient;
  final Future<String> Function() _currentVersionProvider;
  final DateTime Function() _now;
  final Uri _latestReleaseUri;
  final Duration _timeout;
  final AppLogger? _logger;

  /// Checks GitHub for the latest release. Never throws uncaught exceptions.
  Future<UpdateCheckResult> checkForUpdate({
    bool force = false,
    String? dismissedVersion,
    DateTime? lastCheckedAt,
    Duration throttle = const Duration(hours: 12),
  }) async {
    String currentVersion;
    try {
      currentVersion = normalizeVersion(await _currentVersionProvider());
      if (currentVersion.isEmpty) {
        currentVersion = defaultAppVersion;
      }
    } catch (_) {
      currentVersion = defaultAppVersion;
    }

    if (!force && lastCheckedAt != null) {
      final elapsed = _now().difference(lastCheckedAt);
      if (elapsed < throttle) {
        return UpdateCheckResult(
          updateAvailable: false,
          currentVersion: currentVersion,
          skipped: true,
        );
      }
    }

    final ownsClient = _httpClient == null;
    final client = _httpClient ?? http.Client();
    try {
      final response = await client
          .get(_latestReleaseUri, headers: requestHeaders)
          .timeout(_timeout);

      if (response.statusCode == 404) {
        _logger?.info('[updates] No GitHub releases published yet (HTTP 404)');
        return UpdateCheckResult(
          updateAvailable: false,
          currentVersion: currentVersion,
          error: 'No releases found (HTTP 404)',
        );
      }

      if (response.statusCode == 403 || response.statusCode == 429) {
        _logger?.warn(
          '[updates] GitHub API rate limit exceeded (HTTP ${response.statusCode})',
        );
        return UpdateCheckResult(
          updateAvailable: false,
          currentVersion: currentVersion,
          error: 'GitHub API rate limit exceeded (HTTP ${response.statusCode})',
        );
      }

      if (response.statusCode != 200) {
        _logger?.warn(
          '[updates] Unexpected GitHub API status: HTTP ${response.statusCode}',
        );
        return UpdateCheckResult(
          updateAvailable: false,
          currentVersion: currentVersion,
          error: 'Update check failed (HTTP ${response.statusCode})',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return UpdateCheckResult(
          updateAvailable: false,
          currentVersion: currentVersion,
          error: 'Invalid release payload',
        );
      }

      final release = ReleaseInfo.fromGitHubJson(decoded);
      if (release.version.isEmpty) {
        return UpdateCheckResult(
          updateAvailable: false,
          currentVersion: currentVersion,
          error: 'Release payload missing tag_name',
        );
      }

      final isNewer = compareSemver(release.version, currentVersion) > 0;
      if (!isNewer) {
        return UpdateCheckResult(
          updateAvailable: false,
          latestRelease: release,
          currentVersion: currentVersion,
        );
      }

      if (!force &&
          dismissedVersion != null &&
          dismissedVersion.trim().isNotEmpty &&
          compareSemver(release.version, dismissedVersion) <= 0) {
        return UpdateCheckResult(
          updateAvailable: false,
          latestRelease: release,
          currentVersion: currentVersion,
          skipped: true,
        );
      }

      return UpdateCheckResult(
        updateAvailable: true,
        latestRelease: release,
        currentVersion: currentVersion,
      );
    } catch (e) {
      _logger?.warn('[updates] Update check failed: $e');
      return UpdateCheckResult(
        updateAvailable: false,
        currentVersion: currentVersion,
        error: e.toString(),
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }
}
