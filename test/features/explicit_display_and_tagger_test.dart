import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/core/theme/widgets.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:kikite/shared/widgets/star_rating.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapApp(Widget child, {AppDatabase? db}) {
  return ProviderScope(
    overrides: [
      if (db != null) appDatabaseProvider.overrideWithValue(db),
      activeServerProvider.overrideWithValue(null),
      subsonicClientProvider.overrideWithValue(null),
    ],
    child: MaterialApp(
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('ExplicitBadge & AlbumCard display', () {
    testWidgets('renders ExplicitBadge with semantics and compact/overlay modes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExplicitBadge(),
              SizedBox(width: 8),
              ExplicitBadge(compact: true, onDarkOverlay: true),
            ],
          ),
        ),
      );
      expect(find.byType(ExplicitBadge), findsNWidgets(2));
      expect(find.text('E'), findsNWidgets(2));
    });

    testWidgets('AlbumCard shows ExplicitBadge only when album.isExplicit', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      const explicitAlbum = Album(
        id: 'al-1',
        name: 'Explicit Record',
        artist: 'Artist A',
        explicitStatus: 'explicit',
      );
      const cleanAlbum = Album(
        id: 'al-2',
        name: 'Clean Record',
        artist: 'Artist B',
        explicitStatus: 'clean',
      );

      await tester.pumpWidget(
        _wrapApp(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 180,
                height: 240,
                child: AlbumCard(album: explicitAlbum, onTap: () {}),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 180,
                height: 240,
                child: AlbumCard(album: cleanAlbum, onTap: () {}),
              ),
            ],
          ),
          db: db,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Explicit Record'), findsOneWidget);
      expect(find.text('Clean Record'), findsOneWidget);
      expect(find.byType(ExplicitBadge), findsOneWidget);
    });
  });

  group('Explicit models & SubsonicClient endpoints', () {
    test('parses explicitStatus in EditableSongTags & EditableAlbumTags', () {
      final song = EditableSongTags.fromJson({
        'song': {
          'id': 's1',
          'title': 'Track One',
          'explicitStatus': 'explicit',
        },
      });
      expect(song.explicitStatus, 'explicit');

      final album = EditableAlbumTags.fromJson({
        'album': {
          'id': 'a1',
          'name': 'Album One',
          'explicitStatus': 'clean',
          'tracks': [
            {'id': 's1', 'title': 'Track One', 'explicitStatus': 'clean'},
          ],
        },
      });
      expect(album.explicitStatus, 'clean');
      expect(album.tracks.single.explicitStatus, 'clean');
    });

    test('parses OnzokuExplicitTaggerStatus and calls tagger endpoints', () async {
      final calls = <(String, String, Map<String, dynamic>?)>[];
      final mockHttp = MockClient((request) async {
        Map<String, dynamic>? body;
        if (request.body.isNotEmpty) {
          body = jsonDecode(request.body) as Map<String, dynamic>;
        }
        calls.add((request.method, request.url.path, body));
        if (request.url.path.endsWith('onzoku/explicit/status') ||
            request.url.path.endsWith('onzoku/explicit/tagger')) {
          return http.Response(
            jsonEncode({
              'status': {
                'running': true,
                'total': 50,
                'processed': 12,
                'taggedExplicit': 4,
                'taggedClean': 7,
                'notFound': 1,
                'writeTags': true,
                'force': false,
                'totalTracks': 200,
                'explicitTracks': 40,
                'cleanTracks': 100,
                'untaggedTracks': 60,
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'updated': 1}), 200);
      });

      final client = SubsonicClient(
        const ServerProfile(
          id: 'srv-1',
          name: 'Local Onzoku',
          baseUrl: 'http://localhost:4533',
          authMode: AuthMode.apiKey,
          username: 'admin',
          credential: 'key-1',
          isAdmin: true,
          serverType: 'onzoku',
        ),
        httpClient: mockHttp,
      );

      final st = await client.getExplicitTaggerStatus(libraryId: 2);
      expect(st.running, isTrue);
      expect(st.total, 50);
      expect(st.processed, 12);
      expect(st.taggedExplicit, 4);
      expect(st.taggedClean, 7);
      expect(st.explicitTracks, 40);
      expect(st.untaggedTracks, 60);

      await client.startExplicitTagger(
        libraryId: 2,
        force: true,
        writeTags: false,
      );
      await client.cancelExplicitTagger(libraryId: 2);
      await client.updateSongTags('s1', explicitStatus: 'explicit');
      await client.updateAlbumTags('a1', explicitStatus: 'clean');

      expect(calls[1].$2, contains('onzoku/explicit/tagger'));
      expect(calls[1].$3?['action'], 'start');
      expect(calls[1].$3?['libraryId'], 2);
      expect(calls[1].$3?['force'], isTrue);
      expect(calls[1].$3?['writeTags'], isFalse);

      expect(calls[2].$3?['action'], 'cancel');
      expect(calls[3].$3?['explicitStatus'], 'explicit');
      expect(calls[4].$3?['explicitStatus'], 'clean');
    });
  });
}
