import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/server_url_resolver.dart';
import 'package:kikite/core/api/subsonic_models.dart';

void main() {
  const dualServer = ServerConfig(
    id: 'srv-sec',
    name: 'Home',
    baseUrl: 'https://wan.example.com',
    localUrl: 'http://192.168.1.50:4100',
    authMode: AuthMode.token,
    username: 'alice',
    credential: 'super-secret-password',
    customHeaders: {
      'Authorization': 'Bearer top-secret',
      'X-Custom-Secret': 'do-not-leak',
    },
  );

  group('ServerUrlResolver._defaultProbe security & validation', () {
    test(
      'probes /rest/ping.view without auth params or customHeaders and accepts valid subsonic-response',
      () async {
        http.BaseRequest? captured;
        ServerConfig? factoryServer;

        final resolver = ServerUrlResolver(
          httpClientFactory: (server) {
            factoryServer = server;
            return MockClient((req) async {
              captured = req;
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'failed',
                    'version': '1.16.1',
                    'error': {'code': 10, 'message': 'Required parameter missing'},
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            });
          },
        );

        final resolved = await resolver.resolveBaseUrl(dualServer);
        expect(resolved, 'http://192.168.1.50:4100');
        expect(resolver.isUsingLocalUrl(dualServer.id), isTrue);

        expect(captured, isNotNull);
        expect(captured!.url.path, '/rest/ping.view');
        expect(captured!.url.queryParameters['f'], 'json');
        // Must NOT leak any auth parameters
        for (final forbidden in const ['u', 't', 's', 'p', 'apiKey']) {
          expect(
            captured!.url.queryParameters.containsKey(forbidden),
            isFalse,
            reason: 'Probe must not send auth param "$forbidden"',
          );
        }
        // Must NOT leak customHeaders via factoryServer or request headers
        expect(factoryServer?.customHeaders, isEmpty);
        expect(captured!.headers.containsKey('Authorization'), isFalse);
        expect(captured!.headers.containsKey('X-Custom-Secret'), isFalse);
        expect(captured!.followRedirects, isFalse);
      },
    );

    test('rejects 3xx redirects, 4xx errors, HTML captive portals, and non-Subsonic JSON', () async {
      final cases = <String, http.Response>{
        '302 redirect': http.Response(
          '',
          302,
          headers: {'location': 'http://captive.portal/login'},
        ),
        '401 unauthorized': http.Response('Unauthorized', 401),
        '403 forbidden': http.Response('Forbidden', 403),
        '200 HTML captive portal': http.Response(
          '<html><body>Sign in to Wi-Fi</body></html>',
          200,
          headers: {'content-type': 'text/html'},
        ),
        '200 non-Subsonic JSON': http.Response(
          jsonEncode({'status': 'ok'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      };

      for (final entry in cases.entries) {
        final resolver = ServerUrlResolver(
          httpClientFactory: (_) => MockClient((_) async => entry.value),
        );
        final resolved = await resolver.resolveBaseUrl(dualServer);
        expect(
          resolved,
          'https://wan.example.com',
          reason: '${entry.key} must not be accepted as reachable LAN Subsonic host',
        );
        expect(resolver.isUsingLocalUrl(dualServer.id), isFalse);
      }
    });
  });

  group('ServerUrlResolver invalidation epoch', () {
    test('discards in-flight probe result when invalidate(id) is called mid-flight', () async {
      final firstProbeGate = Completer<bool>();
      var calls = 0;
      final resolver = ServerUrlResolver(
        probe: (uri, timeout, {server}) {
          calls++;
          if (calls == 1) return firstProbeGate.future;
          return Future<bool>.value(false);
        },
      );

      final firstFuture = resolver.resolveBaseUrl(dualServer);
      // Invalidate while first probe is still in-flight
      resolver.invalidate(dualServer.id);
      firstProbeGate.complete(true);
      await firstFuture;

      // Stale result must NOT have been cached
      expect(resolver.cachedUrlFor(dualServer.id), isNull);
      expect(resolver.isUsingLocalUrl(dualServer.id), isFalse);

      // Next resolution must re-probe and see the fresh result (WAN)
      final second = await resolver.resolveBaseUrl(dualServer);
      expect(second, 'https://wan.example.com');
      expect(calls, 2);
    });

    test('discards in-flight probe result when invalidateAll() is called mid-flight', () async {
      final firstProbeGate = Completer<bool>();
      var calls = 0;
      final resolver = ServerUrlResolver(
        probe: (uri, timeout, {server}) {
          calls++;
          if (calls == 1) return firstProbeGate.future;
          return Future<bool>.value(false);
        },
      );

      final firstFuture = resolver.resolveBaseUrl(dualServer);
      resolver.invalidateAll();
      firstProbeGate.complete(true);
      await firstFuture;

      expect(resolver.cachedUrlFor(dualServer.id), isNull);
      final second = await resolver.resolveBaseUrl(dualServer);
      expect(second, 'https://wan.example.com');
      expect(calls, 2);
    });
  });
}
