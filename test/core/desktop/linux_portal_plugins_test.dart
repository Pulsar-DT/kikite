import 'dart:convert';

import 'package:dbus/dbus.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/desktop/linux_portal_plugins.dart';

void main() {
  group('LinuxPortalFileSelector helpers', () {
    test('portalSenderSegment strips leading colon and replaces dots', () {
      expect(portalSenderSegment(':1.42'), '1_42');
      expect(portalSenderSegment(':1.234.5'), '1_234_5');
      expect(portalSenderSegment('plain.name'), 'plain_name');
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
  });
}
