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
import 'package:kikite/features/library/tag_editor_dialog.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

const _adminOnzokuServer = ServerConfig(
  id: 'onzoku-admin',
  name: 'Onzoku Admin',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'admin-secret',
  isActive: true,
  isAdmin: true,
  onzokuVersion: '1.0.0',
);

const _nonAdminOnzokuServer = ServerConfig(
  id: 'onzoku-user',
  name: 'Onzoku User',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'user-secret',
  isActive: true,
  isAdmin: false,
  onzokuVersion: '1.0.0',
);

const _nonOnzokuAdminServer = ServerConfig(
  id: 'navidrome-admin',
  name: 'Navidrome Admin',
  baseUrl: 'https://nav.example.com',
  authMode: AuthMode.token,
  username: 'admin',
  credential: 'pw',
  isActive: true,
  isAdmin: true,
  serverType: 'navidrome',
);

Widget _wrapWithProviders({
  required ServerConfig server,
  required SubsonicClient client,
  required AppDatabase db,
  required FakePlayerService player,
  required Widget Function(BuildContext context, WidgetRef ref) builder,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      playerServiceProvider.overrideWithValue(player),
      activeServerProvider.overrideWithValue(server),
      subsonicClientProvider.overrideWithValue(client),
      enableDesktopIntegrationsProvider.overrideWithValue(false),
    ],
    child: MaterialApp(
      theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => Center(child: builder(context, ref)),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Song tag editor loads, saves tags, and enqueues for Beets', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final player = FakePlayerService();
    addTearDown(db.close);
    addTearDown(player.dispose);

    final posts = <({String path, Map<String, dynamic> body})>[];
    final client = SubsonicClient(
      _adminOnzokuServer,
      httpClient: MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/rest/onzoku/tags/song') {
          return http.Response(
            jsonEncode({
              'song': {
                'id': 's-1',
                'path': '/music/Artist A/Night Drive/01.flac',
                'title': 'Midnight Run',
                'artist': 'Artist A; Artist B',
                'artists': ['Artist A', 'Artist B'],
                'album': 'Night Drive',
                'albumArtist': 'Artist A',
                'albumArtists': ['Artist A'],
                'genre': 'Synthwave',
                'year': 2023,
                'track': 1,
                'trackTotal': 10,
                'disc': 1,
                'discTotal': 1,
                'comment': 'Original',
                'label': 'Neon Records',
              },
            }),
            200,
          );
        }
        if (req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          posts.add((path: req.url.path, body: body));
          if (req.url.path == '/rest/onzoku/tags/song') {
            return http.Response(jsonEncode({'updated': 1}), 200);
          }
          if (req.url.path == '/rest/onzoku/tagger/enqueue-library') {
            return http.Response(
              jsonEncode({
                'queued': ['q-1'],
                'count': 1,
              }),
              200,
            );
          }
        }
        return http.Response('Not found', 404);
      }),
    );

    await tester.pumpWidget(
      _wrapWithProviders(
        server: _adminOnzokuServer,
        client: client,
        db: db,
        player: player,
        builder: (context, ref) => ElevatedButton(
          onPressed: () => showSongTagEditorDialog(
            context,
            ref,
            songId: 's-1',
            initialTitle: 'Midnight Run',
          ),
          child: const Text('Open Song Editor'),
        ),
      ),
    );

    await tester.tap(find.text('Open Song Editor'));
    await tester.pumpAndSettle();

    expect(find.text('Midnight Run'), findsOneWidget);
    expect(find.text('Separate multiple artists with ;'), findsNWidgets(2));

    // Trigger Auto-tag with Beets first.
    await tester.tap(find.text('Auto-tag with Beets'));
    await tester.pumpAndSettle();
    expect(posts.length, 1);
    expect(posts.first.path, '/rest/onzoku/tagger/enqueue-library');
    expect(posts.first.body, {
      'songIds': ['s-1'],
    });
    expect(find.textContaining('Server Admin → Tagger'), findsOneWidget);

    // Edit title & save.
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Midnight Run (Remaster)',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(posts.length, 2);
    expect(posts.last.path, '/rest/onzoku/tags/song');
    expect(posts.last.body['id'], 's-1');
    expect(posts.last.body['title'], 'Midnight Run (Remaster)');
    expect(posts.last.body['artist'], 'Artist A; Artist B');
    expect(posts.last.body['year'], 2023);
  });

  testWidgets(
    'Album tag editor only sends modified fields and supports Beets enqueue',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      final posts = <({String path, Map<String, dynamic> body})>[];
      final client = SubsonicClient(
        _adminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.method == 'GET' &&
              req.url.path == '/rest/onzoku/tags/album') {
            return http.Response(
              jsonEncode({
                'album': {
                  'id': 'al-1',
                  'name': 'Night Drive',
                  'albumArtist': 'Artist A',
                  'albumArtists': ['Artist A'],
                  'genre': 'Synthwave',
                  'year': 2023,
                  'label': 'Neon Records',
                  'trackCount': 8,
                  'tracks': [],
                },
              }),
              200,
            );
          }
          if (req.method == 'POST') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            posts.add((path: req.url.path, body: body));
            if (req.url.path == '/rest/onzoku/tags/album') {
              return http.Response(
                jsonEncode({'updated': 8, 'failed': 0, 'errors': []}),
                200,
              );
            }
            if (req.url.path == '/rest/onzoku/tagger/enqueue-library') {
              return http.Response(
                jsonEncode({
                  'queued': ['q-alb'],
                  'count': 1,
                }),
                200,
              );
            }
          }
          return http.Response('Not found', 404);
        }),
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          server: _adminOnzokuServer,
          client: client,
          db: db,
          player: player,
          builder: (context, ref) => ElevatedButton(
            onPressed: () => showAlbumTagEditorDialog(
              context,
              ref,
              albumId: 'al-1',
              initialName: 'Night Drive',
            ),
            child: const Text('Open Album Editor'),
          ),
        ),
      );

      await tester.tap(find.text('Open Album Editor'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          'Only modified fields are written to all tracks in this album',
        ),
        findsOneWidget,
      );

      // Enqueue album for Beets.
      await tester.tap(find.text('Auto-tag Album with Beets'));
      await tester.pumpAndSettle();
      expect(posts.length, 1);
      expect(posts.first.path, '/rest/onzoku/tagger/enqueue-library');
      expect(posts.first.body, {'albumId': 'al-1'});

      // Modify ONLY Genre and Year.
      await tester.enterText(
        find.widgetWithText(TextField, 'Genre'),
        'Retrowave',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Year'), '2024');

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(posts.length, 2);
      expect(posts.last.path, '/rest/onzoku/tags/album');
      expect(posts.last.body, {
        'id': 'al-1',
        'genre': 'Retrowave',
        'year': 2024,
      });
    },
  );

  testWidgets('Artist tag editor renames artist and supports Beets enqueue', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final player = FakePlayerService();
    addTearDown(db.close);
    addTearDown(player.dispose);

    final posts = <({String path, Map<String, dynamic> body})>[];
    final client = SubsonicClient(
      _adminOnzokuServer,
      httpClient: MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/rest/onzoku/tags/artist') {
          return http.Response(
            jsonEncode({
              'artist': {
                'id': 'ar-1',
                'name': 'Artist A',
                'albumCount': 3,
                'songCount': 24,
                'albums': [],
              },
            }),
            200,
          );
        }
        if (req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          posts.add((path: req.url.path, body: body));
          if (req.url.path == '/rest/onzoku/tags/artist') {
            return http.Response(
              jsonEncode({'updated': 24, 'failed': 0, 'errors': []}),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/tagger/enqueue-library') {
            return http.Response(
              jsonEncode({
                'queued': ['q-1', 'q-2', 'q-3'],
                'count': 3,
              }),
              200,
            );
          }
        }
        return http.Response('Not found', 404);
      }),
    );

    await tester.pumpWidget(
      _wrapWithProviders(
        server: _adminOnzokuServer,
        client: client,
        db: db,
        player: player,
        builder: (context, ref) => ElevatedButton(
          onPressed: () => showArtistTagEditorDialog(
            context,
            ref,
            artistId: 'ar-1',
            initialName: 'Artist A',
          ),
          child: const Text('Open Artist Editor'),
        ),
      ),
    );

    await tester.tap(find.text('Open Artist Editor'));
    await tester.pumpAndSettle();

    expect(find.text('3 albums · 24 tracks'), findsOneWidget);
    expect(
      find.text('Co-artists in ;-separated artist tags are preserved.'),
      findsOneWidget,
    );

    // Enqueue artist for Beets.
    await tester.tap(find.text('Auto-tag Artist with Beets'));
    await tester.pumpAndSettle();
    expect(posts.length, 1);
    expect(posts.first.path, '/rest/onzoku/tagger/enqueue-library');
    expect(posts.first.body, {'artistId': 'ar-1'});

    // Rename and uncheck Update album artists.
    await tester.enterText(
      find.widgetWithText(TextField, 'New Artist Name'),
      'Artist Alpha',
    );
    await tester.tap(find.text('Update album artists'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(posts.length, 2);
    expect(posts.last.path, '/rest/onzoku/tags/artist');
    expect(posts.last.body, {
      'id': 'ar-1',
      'newName': 'Artist Alpha',
      'updateTrackArtists': true,
      'updateAlbumArtists': false,
    });
  });

  testWidgets(
    'Track context menu gates Edit tags to Onzoku admins only',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      const track = Track(
        id: 's-1',
        title: 'Midnight Run',
        artist: 'Artist A',
        album: 'Night Drive',
        albumId: 'al-1',
        artistId: 'ar-1',
        duration: 210,
      );

      Future<void> openMenuFor(ServerConfig server) async {
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        await tester.pumpWidget(
          _wrapWithProviders(
            server: server,
            client: client,
            db: db,
            player: player,
            builder: (context, ref) => ElevatedButton(
              onPressed: () => showTrackContextMenuAt(
                context: context,
                ref: ref,
                track: track,
                globalPos: const Offset(200, 200),
              ),
              child: const Text('Track Menu'),
            ),
          ),
        );
        await tester.tap(find.text('Track Menu'));
        await tester.pumpAndSettle();
      }

      // Onzoku admin sees Edit tags…
      await openMenuFor(_adminOnzokuServer);
      expect(find.text('Edit tags…'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Non-admin Onzoku user does NOT see Edit tags…
      await openMenuFor(_nonAdminOnzokuServer);
      expect(find.text('Edit tags…'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Non-Onzoku admin does NOT see Edit tags…
      await openMenuFor(_nonOnzokuAdminServer);
      expect(find.text('Edit tags…'), findsNothing);
    },
  );
}
