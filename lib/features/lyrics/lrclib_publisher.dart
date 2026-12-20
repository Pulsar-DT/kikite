import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/version.dart';
import 'lyrics_export.dart';

/// LRCLIB publishing client: solves the API proof-of-work challenge in a
/// background isolate and submits [LyricsExportPayload] records to
/// `POST /api/publish`.
///
/// See https://lrclib.net/docs for the challenge and publish contract.
class LrclibPublisher {
  LrclibPublisher({http.Client? client}) : _client = client ?? http.Client();

  static const String baseUrl = 'https://lrclib.net';
  static const String _userAgent =
      'Kikite/$kAppVersion (https://github.com/Pulsar-DT/kikite)';

  final http.Client _client;

  /// Solves the challenge and publishes [payload]; returns a status message
  /// shown in the editor snackbar, or throws with a user-facing message.
  Future<String> publish(LyricsExportPayload payload) async {
    if (payload.trackTitle.isEmpty || payload.artistName.isEmpty) {
      throw Exception('Track title and artist are required to publish.');
    }
    final challenge = await _requestChallenge();
    final nonce = await compute(_solvePowIsolate, (
      prefix: challenge.prefix,
      target: challenge.target,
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
      throw Exception('Nothing to publish: lyrics are empty.');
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
    return 'Published to LRCLIB.';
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
      throw Exception(_publishError(res, endpoint: 'challenge request'));
    }
    final json = jsonDecode(res.body);
    if (json is! Map<String, dynamic>) {
      throw Exception('LRCLIB challenge response was not JSON.');
    }
    final prefix = json['prefix'] as String?;
    final target = json['target'] as String?;
    if (prefix == null || prefix.isEmpty || target == null || target.isEmpty) {
      throw Exception('LRCLIB challenge response missing prefix/target.');
    }
    return _LrclibChallenge(prefix: prefix, target: target);
  }

  String _publishError(http.Response res, {String endpoint = 'publish'}) {
    final name = _jsonField(res.body, 'name');
    final message = _jsonField(res.body, 'message');
    final detail = [
      ?name,
      ?message,
    ].join(': ');
    return 'LRCLIB $endpoint failed (${res.statusCode})'
        '${detail.isEmpty ? '' : ': $detail'}';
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
  final client = LrclibPublisher();
  ref.onDispose(client._client.close);
  return client;
});

/// Default [externalLyricsPublisherProvider] override wiring LRCLIB publishing
/// into the Lyrics Editor export menu.
final externalLyricsPublisherOverride =
    externalLyricsPublisherProvider.overrideWith((ref) {
      final publisher = ref.watch(lrclibPublisherProvider);
      return ExternalLyricsPublisherConfig(
        label: 'Publish to LRCLIB',
        subtitle: 'Solves a proof-of-work challenge, then submits lyrics.',
        publish: publisher.publish,
      );
    });

class _LrclibChallenge {
  const _LrclibChallenge({required this.prefix, required this.target});

  final String prefix;
  final String target;
}

/// Runs in a [compute] isolate: brute-forces the smallest nonce whose
/// uppercase hex SHA-256 of `prefix+nonce` is ≤ the challenge target.
String _solvePowIsolate(({String prefix, String target}) args) {
  final targetBytes = _hexDecode(args.target);
  var nonce = 0;
  while (true) {
    final digest = sha256.convert(utf8.encode('${args.prefix}$nonce')).bytes;
    if (_meetsTarget(digest, targetBytes)) return '$nonce';
    nonce++;
  }
}

List<int> _hexDecode(String hex) {
  if (hex.length.isOdd || hex.length > 128) {
    throw Exception('LRCLIB challenge target has invalid length.');
  }
  final out = List<int>.filled(hex.length ~/ 2, 0);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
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