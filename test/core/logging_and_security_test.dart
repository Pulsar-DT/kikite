import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/logging/app_logger.dart';

void main() {
  group('AppLogger.redactUri', () {
    test('redacts sensitive query parameters while preserving safe params', () {
      const sensitiveKeys = [
        'p',
        't',
        's',
        'apiKey',
        'password',
        'pass',
        'token',
        'secret',
        'auth',
        'key',
      ];

      for (final sensitiveKey in sensitiveKeys) {
        final secretValue = 'super_${sensitiveKey}_value_123';
        final uri = Uri.https('music.example.com', '/rest/stream.view', {
          'id': 'tr-42',
          'v': '1.16.1',
          'c': 'kikite',
          'f': 'json',
          sensitiveKey: secretValue,
        });

        final redacted = AppLogger.redactUri(uri);
        final parsed = Uri.parse(redacted);

        expect(
          redacted,
          isNot(contains(secretValue)),
          reason: 'Expected "$sensitiveKey" value to be redacted',
        );
        expect(parsed.queryParameters[sensitiveKey], 'REDACTED');
        expect(parsed.queryParameters['id'], 'tr-42');
        expect(parsed.queryParameters['v'], '1.16.1');
        expect(parsed.queryParameters['c'], 'kikite');
        expect(parsed.queryParameters['f'], 'json');
      }
    });

    test('redacts userInfo with and without query parameters', () {
      final withParams = Uri.parse(
        'https://alice:hunter2@music.example.com/rest/ping.view?v=1.16.1&c=kikite&f=json&t=tok99&s=salt99',
      );
      final redactedWithParams = AppLogger.redactUri(withParams);
      expect(redactedWithParams, isNot(contains('alice')));
      expect(redactedWithParams, isNot(contains('hunter2')));
      expect(redactedWithParams, isNot(contains('tok99')));
      expect(redactedWithParams, isNot(contains('salt99')));
      expect(redactedWithParams, contains('REDACTED@music.example.com'));
      final parsed = Uri.parse(redactedWithParams);
      expect(parsed.queryParameters['t'], 'REDACTED');
      expect(parsed.queryParameters['s'], 'REDACTED');
      expect(parsed.queryParameters['v'], '1.16.1');
      expect(parsed.queryParameters['c'], 'kikite');
      expect(parsed.queryParameters['f'], 'json');

      final withoutParams = Uri.parse(
        'https://bob:topsecret@music.example.com/rest/ping.view',
      );
      final redactedNoParams = AppLogger.redactUri(withoutParams);
      expect(redactedNoParams, isNot(contains('bob')));
      expect(redactedNoParams, isNot(contains('topsecret')));
      expect(redactedNoParams, contains('REDACTED@music.example.com'));
    });

    test('leaves URIs with only safe query parameters untouched', () {
      final safeUri = Uri.https('music.example.com', '/rest/getAlbum.view', {
        'id': 'al-7',
        'v': '1.16.1',
        'c': 'kikite',
        'f': 'json',
      });
      expect(AppLogger.redactUri(safeUri), safeUri.toString());
    });
  });

  group('AppLogger.redactText', () {
    test('redacts embedded https:// and kikite:// URLs in log messages', () {
      const msg =
          'Stream error on https://user:pw@music.example.com/rest/stream.view?id=t1&t=tok123&s=salt456&v=1.16.1. '
          'Deep link kikite://share/sh-9?server=https%3A%2F%2Fmusic.example.com&pass=sharepw99 failed.';

      final redacted = AppLogger.redactText(msg);

      expect(redacted, isNot(contains('user:pw')));
      expect(redacted, isNot(contains('tok123')));
      expect(redacted, isNot(contains('salt456')));
      expect(redacted, isNot(contains('sharepw99')));
      expect(redacted, contains('REDACTED'));
      expect(redacted, contains('id=t1'));
      expect(redacted, contains('v=1.16.1'));
      expect(redacted, contains('kikite://share/sh-9'));
      expect(redacted, endsWith('failed.'));
    });

    test('returns plain messages without URLs unchanged', () {
      expect(AppLogger.redactText(''), '');
      const plain = 'Playback stalled: buffer underrun after 12s';
      expect(AppLogger.redactText(plain), plain);
    });
  });

  group('SettingsState Wave-2 defaults & copyWith', () {
    test('exposes expected Wave-2 default values', () {
      const state = SettingsState();

      expect(state.showDesktopTopSearchBar, isTrue);
      expect(state.libraryTableView, isFalse);
      expect(state.rightPanelOpen, isFalse);
      expect(state.rightPanelWidth, 340.0);
      expect(state.expandedPlayerLayout, 'immersive');
      expect(state.expandedShowAudioSpecs, isTrue);
      expect(state.expandedShowBottomBar, isFalse);
      expect(state.expandedShowSidePanel, isTrue);
      expect(state.expandedDefaultPanelTab, 'lyrics');
      expect(state.expandedShowVisualizer, isFalse);
    });

    test('copyWith updates Wave-2 fields cleanly and preserves others', () {
      const base = SettingsState();

      final updated = base.copyWith(
        showDesktopTopSearchBar: false,
        libraryTableView: true,
        rightPanelOpen: true,
        rightPanelWidth: 420.0,
        expandedPlayerLayout: 'compact',
        expandedShowAudioSpecs: false,
        expandedShowBottomBar: true,
        expandedShowSidePanel: false,
        expandedDefaultPanelTab: 'queue',
        expandedShowVisualizer: true,
      );

      expect(updated.showDesktopTopSearchBar, isFalse);
      expect(updated.libraryTableView, isTrue);
      expect(updated.rightPanelOpen, isTrue);
      expect(updated.rightPanelWidth, 420.0);
      expect(updated.expandedPlayerLayout, 'compact');
      expect(updated.expandedShowAudioSpecs, isFalse);
      expect(updated.expandedShowBottomBar, isTrue);
      expect(updated.expandedShowSidePanel, isFalse);
      expect(updated.expandedDefaultPanelTab, 'queue');
      expect(updated.expandedShowVisualizer, isTrue);

      // Partial copyWith preserves previously updated values.
      final partial = updated.copyWith(rightPanelWidth: 360.0);
      expect(partial.rightPanelWidth, 360.0);
      expect(partial.showDesktopTopSearchBar, isFalse);
      expect(partial.libraryTableView, isTrue);
      expect(partial.rightPanelOpen, isTrue);
      expect(partial.expandedPlayerLayout, 'compact');
      expect(partial.expandedShowAudioSpecs, isFalse);
      expect(partial.expandedShowBottomBar, isTrue);
      expect(partial.expandedShowSidePanel, isFalse);
      expect(partial.expandedDefaultPanelTab, 'queue');
      expect(partial.expandedShowVisualizer, isTrue);
    });
  });
}
