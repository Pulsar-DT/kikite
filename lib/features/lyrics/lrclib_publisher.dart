import 'dart:convert';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/l10n/l10n.dart';

import '../../app/providers.dart';
import '../../core/version.dart';
import 'lyrics_export.dart';

AppLocalizations _resolveLrclibL10n(String? appLocaleCode) {
  final locale =
      parseAppLocaleCode(appLocaleCode) ??
      resolveKikiteLocale(
        PlatformDispatcher.instance.locales,
        AppLocalizations.supportedLocales,
      );
  return lookupAppLocalizations(locale);
}

/// LRCLIB publishing client: solves the API proof-of-work challenge in a
/// background isolate and submits [LyricsExportPayload] records to
/// `POST /api/publish`.
///
/// See https://lrclib.net/docs for the challenge and publish contract.
class LrclibPublisher {
  LrclibPublisher({http.Client? client, AppLocalizations? l10n})
    : _client = client ?? http.Client(),
      _l10n = l10n ?? lookupAppLocalizations(const Locale('en'));

  static const String baseUrl = 'https://lrclib.net';
  static const String _userAgent =
      'Kikite/$kAppVersion (https://github.com/Pulsar-DT/kikite)';

  final http.Client _client;
  final AppLocalizations _l10n;

  /// Solves the challenge and publishes [payload]; returns a status message
  /// shown in the editor snackbar, or throws with a user-facing message.
  Future<String> publish(LyricsExportPayload payload) async {
    if (payload.trackTitle.isEmpty || payload.artistName.isEmpty) {
      throw Exception(_l10n.plrLrclibTitleArtistRequired);
    }
    final challenge = await _requestChallenge();
    final nonce = await compute(_solvePowIsolate, (
      prefix: challenge.prefix,
      target: challenge.target,
      invalidTargetMessage: _l10n.plrLrclibChallengeInvalidTarget,
      maxIterations: defaultMaxPowIterations,
      maxDurationMs: defaultMaxPowDuration.inMilliseconds,
    ));
    final token = '${challenge.prefix}:$nonce';
    final body = <String, dynamic>{
      'trackName': payload.trackTitle,
      'artistName': payload.artistName,
      'albumName': payload.albumName,
      'duration': payload.durationSeconds,
    };
    if (payload.hasWordSync && payload.lyricsfileYaml.isNotEmpty) {
      body['lyricsfile'] = payload.lyricsfileYaml;
    } else if (payload.syncedLyrics.isNotEmpty) {
      body['syncedLyrics'] = payload.syncedLyrics;
      if (payload.plainLyrics.isNotEmpty) {
        body['plainLyrics'] = payload.plainLyrics;
      }
    } else if (payload.plainLyrics.isNotEmpty) {
      body['plainLyrics'] = payload.plainLyrics;
    } else {
      throw Exception(_l10n.plrLrclibEmptyLyrics);
    }

    final res = await _client
        .post(
          Uri.parse('$baseUrl/api/publish'),
          headers: _headers(token: token),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 201) {
      throw Exception(_publishError(res));
    }
    return _l10n.plrLrclibPublished;
  }

  Map<String, String> _headers({String? token}) => {
    'User-Agent': _userAgent,
    'Content-Type': 'application/json',
    'X-Publish-Token': ?token,
  };

  Future<_LrclibChallenge> _requestChallenge() async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/api/request-challenge'),
          headers: _headers(),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception(
        _publishError(res, endpoint: _l10n.plrLrclibEndpointChallenge),
      );
    }
    final json = jsonDecode(res.body);
    if (json is! Map<String, dynamic>) {
      throw Exception(_l10n.plrLrclibChallengeNotJson);
    }
    final prefix = json['prefix'] as String?;
    final target = json['target'] as String?;
    if (prefix == null || prefix.isEmpty || target == null || target.isEmpty) {
      throw Exception(_l10n.plrLrclibChallengeMissingFields);
    }
    return _LrclibChallenge(prefix: prefix, target: target);
  }

  String _publishError(http.Response res, {String? endpoint}) {
    final resolvedEndpoint = endpoint ?? _l10n.plrLrclibEndpointPublish;
    final name = _jsonField(res.body, 'name');
    final message = _jsonField(res.body, 'message');
    final detail = [
      ?name,
      ?message,
    ].join(': ');
    if (detail.isEmpty) {
      return _l10n.plrLrclibRequestFailed(resolvedEndpoint, res.statusCode);
    }
    return _l10n.plrLrclibRequestFailedDetail(
      resolvedEndpoint,
      res.statusCode,
      detail,
    );
  }

  String? _jsonField(String body, String key) {
    try {
      final json = jsonDecode(body);
      if (json is Map<String, dynamic>) return json[key] as String?;
    } catch (_) {}
    return null;
  }
}

final lrclibPublisherProvider = Provider<LrclibPublisher>((ref) {
  final appLocale = ref.watch(settingsProvider.select((s) => s.appLocale));
  final client = LrclibPublisher(l10n: _resolveLrclibL10n(appLocale));
  ref.onDispose(client._client.close);
  return client;
});

/// Default [externalLyricsPublisherProvider] override wiring LRCLIB publishing
/// into the Lyrics Editor export menu.
final externalLyricsPublisherOverride =
    externalLyricsPublisherProvider.overrideWith((ref) {
      final appLocale = ref.watch(settingsProvider.select((s) => s.appLocale));
      final l10n = _resolveLrclibL10n(appLocale);
      final publisher = ref.watch(lrclibPublisherProvider);
      return ExternalLyricsPublisherConfig(
        label: l10n.plrPublishToLrclib,
        subtitle: l10n.plrPublishToLrclibSubtitle,
        publish: publisher.publish,
      );
    });

class _LrclibChallenge {
  const _LrclibChallenge({required this.prefix, required this.target});

  final String prefix;
  final String target;
}

/// Default hard iteration cap for LRCLIB proof-of-work solving.
const int defaultMaxPowIterations = 50000000;

/// Default hard elapsed-time cap for LRCLIB proof-of-work solving.
const Duration defaultMaxPowDuration = Duration(seconds: 60);

/// Solves the LRCLIB proof-of-work challenge synchronously with strict target
/// validation and bounded iteration/time limits. Exposed for unit testing.
@visibleForTesting
String solveLrclibPow({
  required String prefix,
  required String target,
  required String invalidTargetMessage,
  int maxIterations = defaultMaxPowIterations,
  Duration maxDuration = defaultMaxPowDuration,
}) {
  final targetBytes = _hexDecode(target, invalidTargetMessage);
  final sw = Stopwatch()..start();
  final maxMs = maxDuration.inMilliseconds;
  for (var nonce = 0; nonce < maxIterations; nonce++) {
    if ((nonce & 0xFFF) == 0 && sw.elapsedMilliseconds >= maxMs) {
      throw Exception(
        'LRCLIB proof-of-work challenge timed out after ${maxDuration.inSeconds}s.',
      );
    }
    final digest = sha256.convert(utf8.encode('$prefix$nonce')).bytes;
    if (_meetsTarget(digest, targetBytes)) return '$nonce';
  }
  throw Exception(
    'LRCLIB proof-of-work challenge exceeded $maxIterations iterations.',
  );
}

/// Runs in a [compute] isolate: brute-forces the smallest nonce whose
/// uppercase hex SHA-256 of `prefix+nonce` is ≤ the challenge target.
String _solvePowIsolate(
  ({
    String prefix,
    String target,
    String invalidTargetMessage,
    int maxIterations,
    int maxDurationMs,
  })
  args,
) => solveLrclibPow(
  prefix: args.prefix,
  target: args.target,
  invalidTargetMessage: args.invalidTargetMessage,
  maxIterations: args.maxIterations,
  maxDuration: Duration(milliseconds: args.maxDurationMs),
);

List<int> _hexDecode(String hex, String invalidTargetMessage) {
  if (hex.length != 64) {
    throw Exception(invalidTargetMessage);
  }
  final out = List<int>.filled(32, 0);
  var allZero = true;
  for (var i = 0; i < 32; i++) {
    final byte = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    if (byte == null) {
      throw Exception(invalidTargetMessage);
    }
    if (byte != 0) allZero = false;
    out[i] = byte;
  }
  if (allZero) {
    throw Exception(invalidTargetMessage);
  }
  return out;
}

bool _meetsTarget(List<int> digest, List<int> target) {
  if (digest.length != target.length) return false;
  for (var i = 0; i < digest.length; i++) {
    if (digest[i] > target[i]) return false;
    if (digest[i] < target[i]) return true;
  }
  return true;
}