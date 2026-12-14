import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/updates/update_checker.dart';

void main() {
  group('compareSemver', () {
    test('compares major, minor, and patch versions numerically', () {
      expect(compareSemver('0.0.9', '0.1.0'), lessThan(0));
      expect(compareSemver('0.1.0', '0.0.9'), greaterThan(0));
      expect(compareSemver('1.2.3', '1.2.3'), 0);
      expect(compareSemver('1.9.0', '1.10.0'), lessThan(0));
      expect(compareSemver('2.0.0', '1.99.99'), greaterThan(0));
    });

    test('handles v prefix and +build metadata', () {
      expect(compareSemver('v1.2.3', '1.2.3'), 0);
      expect(compareSemver('V1.2.3', 'v1.2.3'), 0);
      expect(compareSemver('1.0.0+1', '1.0.0+42'), 0);
      expect(compareSemver('v1.0.0+1', '1.0.1'), lessThan(0));
    });

    test('handles pre-release precedence per SemVer 2.0.0', () {
      expect(compareSemver('1.0.0-beta.1', '1.0.0'), lessThan(0));
      expect(compareSemver('1.0.0', '1.0.0-beta.1'), greaterThan(0));
      expect(compareSemver('1.0.0-alpha', '1.0.0-alpha.1'), lessThan(0));
      expect(compareSemver('1.0.0-beta.2', '1.0.0-beta.10'), lessThan(0));
      expect(compareSemver('1.0.0-beta.10', '1.0.0-rc.1'), lessThan(0));
      expect(compareSemver('1.0.0-1', '1.0.0-alpha'), lessThan(0));
    });
  });

  group('UpdateChecker', () {
    final baseTime = DateTime.utc(2026, 6, 1, 12, 0, 0);

    Map<String, dynamic> releasePayload({
      String tagName = 'v1.2.0',
      String htmlUrl = 'https://github.com/Pulsar-DT/kikite/releases/tag/v1.2.0',
      String body = 'Bug fixes and offline improvements.',
      String publishedAt = '2026-06-01T10:00:00Z',
    }) => {
      'tag_name': tagName,
      'html_url': htmlUrl,
      'body': body,
      'published_at': publishedAt,
    };

    test('detects newer release and sends GitHub headers', () async {
      late http.Request captured;
      final client = MockClient((req) async {
        captured = req;
        return http.Response(jsonEncode(releasePayload()), 200);
      });

      final checker = UpdateChecker(
        httpClient: client,
        currentVersionProvider: () async => '1.0.0',
        now: () => baseTime,
      );

      final result = await checker.checkForUpdate();
      expect(result.updateAvailable, isTrue);
      expect(result.skipped, isFalse);
      expect(result.error, isNull);
      expect(result.currentVersion, '1.0.0');
      expect(result.latestRelease, isNotNull);
      expect(result.latestRelease!.tagName, 'v1.2.0');
      expect(result.latestRelease!.version, '1.2.0');
      expect(
        result.latestRelease!.htmlUrl,
        'https://github.com/Pulsar-DT/kikite/releases/tag/v1.2.0',
      );
      expect(
        result.latestRelease!.releaseNotes,
        'Bug fixes and offline improvements.',
      );
      expect(
        result.latestRelease!.publishedAt,
        DateTime.utc(2026, 6, 1, 10, 0, 0),
      );

      expect(
        captured.url.toString(),
        'https://api.github.com/repos/Pulsar-DT/kikite/releases/latest',
      );
      expect(captured.headers['Accept'], 'application/vnd.github+json');
      expect(captured.headers['User-Agent'], 'Kikite');
    });

    test('returns updateAvailable=false for same or older release', () async {
      final sameClient = MockClient(
        (_) async => http.Response(jsonEncode(releasePayload(tagName: 'v1.0.0')), 200),
      );
      final sameChecker = UpdateChecker(
        httpClient: sameClient,
        currentVersionProvider: () async => '1.0.0',
        now: () => baseTime,
      );
      final sameRes = await sameChecker.checkForUpdate();
      expect(sameRes.updateAvailable, isFalse);
      expect(sameRes.skipped, isFalse);
      expect(sameRes.error, isNull);
      expect(sameRes.latestRelease?.version, '1.0.0');

      final olderClient = MockClient(
        (_) async => http.Response(jsonEncode(releasePayload(tagName: 'v0.9.5')), 200),
      );
      final olderChecker = UpdateChecker(
        httpClient: olderClient,
        currentVersionProvider: () async => '1.0.0',
        now: () => baseTime,
      );
      final olderRes = await olderChecker.checkForUpdate();
      expect(olderRes.updateAvailable, isFalse);
      expect(olderRes.skipped, isFalse);
      expect(olderRes.latestRelease?.version, '0.9.5');
    });

    test('respects dismissedVersion unless force=true or newer release arrives', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode(releasePayload(tagName: 'v1.2.0')), 200),
      );
      final checker = UpdateChecker(
        httpClient: client,
        currentVersionProvider: () async => '1.0.0',
        now: () => baseTime,
      );

      final dismissed = await checker.checkForUpdate(dismissedVersion: 'v1.2.0');
      expect(dismissed.updateAvailable, isFalse);
      expect(dismissed.skipped, isTrue);
      expect(dismissed.latestRelease?.version, '1.2.0');

      final forced = await checker.checkForUpdate(
        force: true,
        dismissedVersion: '1.2.0',
      );
      expect(forced.updateAvailable, isTrue);
      expect(forced.skipped, isFalse);

      final newerThanDismissed = await checker.checkForUpdate(
        dismissedVersion: '1.1.0',
      );
      expect(newerThanDismissed.updateAvailable, isTrue);
      expect(newerThanDismissed.skipped, isFalse);
    });

    test('throttles checks within 12h window unless force=true', () async {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return http.Response(jsonEncode(releasePayload(tagName: 'v1.2.0')), 200);
      });
      final checker = UpdateChecker(
        httpClient: client,
        currentVersionProvider: () async => '1.0.0',
        now: () => baseTime,
      );

      final throttled = await checker.checkForUpdate(
        lastCheckedAt: baseTime.subtract(const Duration(hours: 6)),
      );
      expect(throttled.skipped, isTrue);
      expect(throttled.updateAvailable, isFalse);
      expect(requests, 0);

      final forced = await checker.checkForUpdate(
        force: true,
        lastCheckedAt: baseTime.subtract(const Duration(hours: 1)),
      );
      expect(forced.skipped, isFalse);
      expect(forced.updateAvailable, isTrue);
      expect(requests, 1);

      final expired = await checker.checkForUpdate(
        lastCheckedAt: baseTime.subtract(const Duration(hours: 13)),
      );
      expect(expired.skipped, isFalse);
      expect(expired.updateAvailable, isTrue);
      expect(requests, 2);
    });

    test('handles 404, rate limits, malformed JSON, and network errors without throwing', () async {
      Future<UpdateCheckResult> runWith(MockClientHandler handler) {
        final checker = UpdateChecker(
          httpClient: MockClient(handler),
          currentVersionProvider: () async => '1.0.0',
          now: () => baseTime,
        );
        return checker.checkForUpdate();
      }

      final notFound = await runWith((_) async => http.Response('Not Found', 404));
      expect(notFound.updateAvailable, isFalse);
      expect(notFound.error, contains('404'));

      final rateLimited = await runWith(
        (_) async => http.Response('API rate limit exceeded', 403),
      );
      expect(rateLimited.updateAvailable, isFalse);
      expect(rateLimited.error, contains('rate limit'));

      final tooMany = await runWith(
        (_) async => http.Response('Too many requests', 429),
      );
      expect(tooMany.updateAvailable, isFalse);
      expect(tooMany.error, contains('rate limit'));

      final badJson = await runWith((_) async => http.Response('{not-json', 200));
      expect(badJson.updateAvailable, isFalse);
      expect(badJson.error, isNotNull);

      final netErr = await runWith(
        (_) async => throw const SocketException('No internet connection'),
      );
      expect(netErr.updateAvailable, isFalse);
      expect(netErr.error, contains('SocketException'));
    });
  });
}
