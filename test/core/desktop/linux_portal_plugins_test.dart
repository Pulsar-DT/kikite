import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/desktop/linux_portal_plugins.dart';
import 'package:path/path.dart' as p;
import 'package:xdg_directories/xdg_directories.dart' as xdg;

void main() {
  group('LinuxKikitePathProvider', () {
    test('uses com.pulsar.kikite under XDG data/cache dirs without libgio', () async {
      final tmp = await Directory.systemTemp.createTemp('kikite_path_test_');
      final prevOverride = xdg.xdgEnvironmentOverride;
      try {
        final dataHome = p.join(tmp.path, 'data');
        final cacheHome = p.join(tmp.path, 'cache');
        final env = <String, String>{
          'XDG_DATA_HOME': dataHome,
          'XDG_CACHE_HOME': cacheHome,
          'TMPDIR': p.join(tmp.path, 'tmp'),
        };
        xdg.xdgEnvironmentOverride = (key) => env[key];

        final provider = LinuxKikitePathProvider(environment: env);
        final support = await provider.getApplicationSupportPath();
        final cache = await provider.getApplicationCachePath();
        final temp = await provider.getTemporaryPath();

        expect(support, p.join(dataHome, 'com.pulsar.kikite'));
        expect(Directory(support!).existsSync(), isTrue);
        expect(cache, p.join(cacheHome, 'com.pulsar.kikite'));
        expect(Directory(cache!).existsSync(), isTrue);
        expect(temp, p.join(tmp.path, 'tmp'));
      } finally {
        xdg.xdgEnvironmentOverride = prevOverride;
        if (tmp.existsSync()) {
          await tmp.delete(recursive: true);
        }
      }
    });
  });

  group('LinuxPortalFileSelector helpers', () {
    test('portalSenderSegment strips leading colon and replaces dots', () {
      expect(portalSenderSegment(':1.42'), '1_42');
      expect(portalSenderSegment(':1.234.5'), '1_234_5');
      expect(portalSenderSegment('plain.name'), 'plain_name');
    });

    test('buildPortalRequestPath formats valid paths and rejects empty sender/token', () {
      expect(
        buildPortalRequestPath(':1.42', 'kikite_123').value,
        '/org/freedesktop/portal/desktop/request/1_42/kikite_123',
      );
      expect(
        () => buildPortalRequestPath('', 'kikite_123'),
        throwsArgumentError,
      );
      expect(
        () => buildPortalRequestPath(':', 'kikite_123'),
        throwsArgumentError,
      );
      expect(
        () => buildPortalRequestPath(':1.42', ''),
        throwsArgumentError,
      );
    });

    test('decodePortalFileUri decodes percent-encoded file paths', () {
      expect(
        decodePortalFileUri('file:///home/rain/Music/My%20Album/01%20Song.flac'),
        '/home/rain/Music/My Album/01 Song.flac',
      );
      expect(decodePortalFileUri('https://example.com/foo'), isNull);
      expect(decodePortalFileUri(''), isNull);
    });

    test('encodePortalBytePath produces null-terminated UTF-8 byte array', () {
      final arr = encodePortalBytePath('/home/rain/Music');
      final bytes = arr.children.map((e) => (e as DBusByte).value).toList();
      expect(bytes.last, 0);
      expect(utf8.decode(bytes.sublist(0, bytes.length - 1)), '/home/rain/Music');
    });

    test('buildPortalFilters converts extensions, mimeTypes, and allowsAny', () {
      final filters = buildPortalFilters(const [
        XTypeGroup(
          label: 'Audio',
          extensions: ['flac', '.mp3', '*.ogg'],
          mimeTypes: ['audio/flac'],
        ),
        XTypeGroup(label: 'All'),
      ]);
      expect(filters, isNotNull);
      expect(filters!.children, hasLength(2));

      final audioStruct = filters.children[0] as DBusStruct;
      expect((audioStruct.children[0] as DBusString).value, 'Audio');
      final audioRules = (audioStruct.children[1] as DBusArray).children
          .cast<DBusStruct>()
          .map(
            (s) => (
              (s.children[0] as DBusUint32).value,
              (s.children[1] as DBusString).value,
            ),
          )
          .toList();
      expect(audioRules, [
        (0, '*.flac'),
        (0, '*.mp3'),
        (0, '*.ogg'),
        (1, 'audio/flac'),
      ]);

      final allStruct = filters.children[1] as DBusStruct;
      expect((allStruct.children[0] as DBusString).value, 'All');
      final allRules = (allStruct.children[1] as DBusArray).children
          .cast<DBusStruct>()
          .map(
            (s) => (
              (s.children[0] as DBusUint32).value,
              (s.children[1] as DBusString).value,
            ),
          )
          .toList();
      expect(allRules, [(0, '*')]);
    });

    test('parsePortalFileChooserResponse handles valid, cancelled, and malformed payloads', () {
      expect(
        parsePortalFileChooserResponse([
          const DBusUint32(0),
          DBusDict.stringVariant({
            'uris': DBusArray.string(const [
              'file:///home/rain/Music/a%20b.flac',
              'https://example.com/ignored',
            ]),
          }),
        ]),
        ['/home/rain/Music/a b.flac'],
      );

      // Cancelled (non-zero response code)
      expect(
        parsePortalFileChooserResponse([
          const DBusUint32(1),
          DBusDict.stringVariant({
            'uris': DBusArray.string(const ['file:///home/rain/a.flac']),
          }),
        ]),
        isEmpty,
      );

      // Malformed types must not throw TypeError
      expect(parsePortalFileChooserResponse(const []), isEmpty);
      expect(
        parsePortalFileChooserResponse([
          const DBusString('not-a-uint32'),
          DBusDict.stringVariant(const {}),
        ]),
        isEmpty,
      );
      expect(
        parsePortalFileChooserResponse([
          const DBusUint32(0),
          const DBusString('not-a-dict'),
        ]),
        isEmpty,
      );
      expect(
        parsePortalFileChooserResponse([
          const DBusUint32(0),
          DBusDict.stringVariant({'uris': const DBusInt32(42)}),
        ]),
        isEmpty,
      );
      expect(
        parsePortalFileChooserResponse([
          const DBusUint32(0),
          DBusDict.stringVariant({
            'uris': DBusArray(DBusSignature('i'), const [DBusInt32(1)]),
          }),
        ]),
        isEmpty,
      );
    });
  });
}
