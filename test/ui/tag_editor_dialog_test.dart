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
import 'package:kikite/features/settings/sections/integrations_settings_section.dart';
import 'package:kikite/features/settings/sections/lyrics_settings_section.dart';
import 'package:kikite/features/settings/sections/server_settings_section.dart';
import 'package:kikite/features/settings/sections/sonic_settings_section.dart';
import 'package:kikite/features/settings/sections/tagging_settings_section.dart';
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
    expect(find.textContaining('Onzoku Manager → Tagging'), findsOneWidget);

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
    'Track context menu shows Edit tags for both admin and non-admin Onzoku users',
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

      // Non-admin Onzoku user ALSO sees Edit tags…
      await openMenuFor(_nonAdminOnzokuServer);
      expect(find.text('Edit tags…'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Non-Onzoku admin does NOT see Edit tags…
      await openMenuFor(_nonOnzokuAdminServer);
      expect(find.text('Edit tags…'), findsNothing);
    },
  );

  testWidgets(
    'TaggingSettingsSection shows queue and library search/edit/auto-tag for non-admin Onzoku user',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      final posts = <({String path, Map<String, dynamic> body})>[];
      final client = SubsonicClient(
        _nonAdminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.method == 'GET' &&
              req.url.path == '/rest/onzoku/tagger/status') {
            return http.Response(
              jsonEncode({
                'status': {
                  'installed': true,
                  'installing': false,
                  'pythonAvailable': true,
                  'fpcalcAvailable': true,
                  'beetsVersion': '2.0.0',
                  'config': {'enabled': true},
                  'pendingCount': 2,
                  'totalQueueCount': 2,
                },
              }),
              200,
            );
          }
          if (req.method == 'GET' &&
              req.url.path == '/rest/onzoku/tagger/queue') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'q-import',
                    'status': 'pending_review',
                    'isLibraryItem': false,
                    'sourceDir': '/uploads/NewRelease',
                    'files': ['/uploads/NewRelease/01.flac'],
                    'candidates': [
                      {
                        'id': 'c-1',
                        'album': 'New Release',
                        'artist': 'Synth Artist',
                        'year': 2025,
                        'confidence': 0.94,
                        'dataSource': 'MusicBrainz',
                      },
                    ],
                  },
                  {
                    'id': 'q-lib',
                    'status': 'pending_review',
                    'isLibraryItem': true,
                    'label': 'Night Drive (Library Album)',
                    'files': ['/music/Artist A/Night Drive/01.flac'],
                    'candidates': [
                      {
                        'id': 'c-2',
                        'album': 'Night Drive',
                        'artist': 'Artist A',
                        'year': 2023,
                        'confidence': 0.91,
                        'dataSource': 'MusicBrainz',
                      },
                    ],
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path == '/rest/search3.view') {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'searchResult3': {
                    'song': [
                      {
                        'id': 's-1',
                        'title': 'Midnight Run',
                        'artist': 'Artist A',
                        'album': 'Night Drive',
                        'albumId': 'al-1',
                        'artistId': 'ar-1',
                        'year': 2023,
                        'duration': 210,
                      },
                    ],
                    'album': [
                      {
                        'id': 'al-1',
                        'name': 'Night Drive',
                        'artist': 'Artist A',
                        'year': 2023,
                        'songCount': 8,
                      },
                    ],
                    'artist': [
                      {'id': 'ar-1', 'name': 'Artist A', 'albumCount': 2},
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.method == 'GET' && req.url.path == '/rest/onzoku/tags/song') {
            return http.Response(
              jsonEncode({
                'song': {
                  'id': 's-1',
                  'path': '/music/Artist A/Night Drive/01.flac',
                  'title': 'Midnight Run',
                  'artist': 'Artist A',
                  'album': 'Night Drive',
                  'year': 2023,
                },
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/rest/onzoku/tagger/enqueue-library') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            posts.add((path: req.url.path, body: body));
            return http.Response(
              jsonEncode({
                'queued': ['q-new'],
                'count': 1,
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(player),
            activeServerProvider.overrideWithValue(_nonAdminOnzokuServer),
            subsonicClientProvider.overrideWithValue(client),
            uploadSupportedProvider.overrideWith((ref) async => true),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: TaggingSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Queue & status visible for non-admin Onzoku user.
      expect(find.text('Beets Tagging Queue'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Upload music'), findsOneWidget);
      expect(find.text('Import'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Night Drive (Library Album)'), findsOneWidget);
      // Both import and library items have a Remove button to clear them from the queue.
      expect(find.text('Remove'), findsNWidgets(2));
      // Admin-only section is hidden for non-admin user.
      expect(find.text('Beets setup & path templates'), findsNothing);

      // Search existing library and trigger Auto-tag & Edit tags.
      await tester.enterText(
        find.byKey(const Key('tagging-library-search-field')),
        'Midnight',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Midnight Run'), findsOneWidget);

      await tester.ensureVisible(find.text('Auto-tag'));
      await tester.tap(find.text('Auto-tag'));
      await tester.pumpAndSettle();
      expect(posts.length, 1);
      expect(posts.first.path, '/rest/onzoku/tagger/enqueue-library');
      expect(posts.first.body, {
        'songIds': ['s-1'],
      });

      // Clear the "Queued for Auto-tag" snackbar so it doesn't sit over bottom actions.
      ScaffoldMessenger.of(
        tester.element(find.byType(TaggingSettingsSection)),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Edit tags'));
      await tester.tap(find.text('Edit tags'));
      await tester.pumpAndSettle();
      expect(find.text('Edit tags — Midnight Run'), findsOneWidget);
    },
  );

  testWidgets(
    'LyricsSettingsSection lets non-admin Onzoku user view, toggle, reorder, and save providers',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      Map<String, dynamic>? savedPayload;
      final client = SubsonicClient(
        _nonAdminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/getLyricProviders.view') {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'onzokuLyricProviders': {
                    'allowByModel': false,
                    'provider': [
                      {
                        'provider': 'lrclib',
                        'enabled': true,
                        'order': 0,
                        'quality': 'word',
                      },
                      {
                        'provider': 'lrc.red',
                        'enabled': true,
                        'order': 1,
                        'quality': 'line',
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/setLyricProviders.view') {
            final q = req.url.queryParameters;
            savedPayload = Map<String, dynamic>.from(q);
            if (req.body.isNotEmpty) {
              try {
                final decoded = jsonDecode(req.body);
                if (decoded is Map<String, dynamic>) {
                  savedPayload = decoded;
                }
              } catch (_) {}
            }
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'onzokuLyricProviders': {
                    'allowByModel': false,
                    'provider': [
                      {
                        'provider': 'lrc.red',
                        'enabled': false,
                        'order': 0,
                        'quality': 'line',
                      },
                      {
                        'provider': 'lrclib',
                        'enabled': true,
                        'order': 1,
                        'quality': 'word',
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(player),
            activeServerProvider.overrideWithValue(_nonAdminOnzokuServer),
            subsonicClientProvider.overrideWithValue(client),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: LyricsSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LRCLib'), findsOneWidget);
      expect(find.text('LRC.Red'), findsOneWidget);
      expect(
        find.text('Allow lrc.red model-generated (byModel) lyrics'),
        findsOneWidget,
      );

      // Disable LRC.Red and move it up to first position.
      await tester.tap(find.byKey(const Key('lyrics-provider-toggle-lrc.red:line')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lyrics-provider-up-lrc.red:line')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-lyrics-save-button')));
      await tester.pumpAndSettle();

      expect(savedPayload, isNotNull);
      expect(find.text('Lyric provider order saved.'), findsOneWidget);
    },
  );

  testWidgets(
    'LyricsSettingsSection renders track trace, editor, and refetch tools for a non-admin Onzoku user',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      var refetchedTrackId = '';
      final client = SubsonicClient(
        _nonAdminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/getLyricProviders.view') {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'onzokuLyricProviders': {
                    'allowByModel': false,
                    'provider': [
                      {
                        'provider': 'lrclib',
                        'enabled': true,
                        'order': 0,
                        'quality': 'word',
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/lyricsTrace.view') {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'onzokuLyricsTrace': {
                    'id': 'tr-42',
                    'title': 'Midnight Run',
                    'artist': 'Artist A',
                    'winner': 'lrclib',
                    'timing': 'word',
                    'cached': false,
                    'steps': [
                      {
                        'provider': 'lrclib',
                        'consulted': true,
                        'outcome': 'hit',
                        'rank': 'word',
                        'detail': 'matched track',
                      },
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/lyrics/refetch') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            refetchedTrackId = body['id']?.toString() ?? '';
            return http.Response(
              jsonEncode({
                'id': 'tr-42',
                'title': 'Midnight Run',
                'artist': 'Artist A',
                'source': 'lrclib',
                'lrc': '[00:01.00] Refetched',
                'writable': true,
              }),
              200,
            );
          }
          return http.Response(
            '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
            200,
          );
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(player),
            activeServerProvider.overrideWithValue(_nonAdminOnzokuServer),
            subsonicClientProvider.overrideWithValue(client),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: LyricsSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LRCLib'), findsOneWidget);
      expect(find.text('Lyrics resolution trace'), findsOneWidget);
      expect(find.text('Find a track'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('settings-lyrics-trace-id')),
        'tr-42',
      );
      await tester.tap(find.byKey(const Key('settings-lyrics-trace-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Winner: LRCLIB'), findsOneWidget);
      expect(find.text('Open Editor'), findsOneWidget);
      expect(find.text('Re-fetch'), findsOneWidget);

      await tester.tap(find.text('Re-fetch'));
      await tester.pumpAndSettle();

      expect(refetchedTrackId, 'tr-42');
      expect(find.text('Re-fetched lyrics for track tr-42.'), findsOneWidget);
    },
  );

  testWidgets(
    'SonicSettingsSection renders stats and analyze controls for a non-admin Onzoku user',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      final analyzedQueries = <Map<String, String>>[];
      final client = SubsonicClient(
        _nonAdminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/getMusicFolders.view') {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'musicFolders': {
                    'musicFolder': [
                      {'id': 1, 'name': 'Main Library'},
                      {'id': 2, 'name': 'Lossless'},
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/sonic/status') {
            return http.Response(
              jsonEncode({
                'installed': true,
                'installing': false,
                'pythonAvailable': true,
                'ffmpegAvailable': true,
                'enabled': true,
                'autoAnalyze': true,
                'running': false,
                'analyzed': 320,
                'total': 400,
                'workers': 4,
                'maxWorkers': 8,
                'stats': {
                  'analyzedCount': 320,
                  'totalCount': 400,
                  'avgBpm': 122.0,
                  'minBpm': 72,
                  'maxBpm': 174,
                  'avgEnergy': 0.68,
                  'avgBrightness': 0.51,
                  'moodCounts': [
                    {'mood': 'energetic', 'count': 180},
                    {'mood': 'calm', 'count': 140},
                  ],
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/sonic/analyze') {
            analyzedQueries.add(Map<String, String>.from(req.url.queryParameters));
            return http.Response(
              jsonEncode({
                'installed': true,
                'installing': false,
                'enabled': true,
                'running': false,
                'analyzed': 320,
                'total': 400,
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(player),
            activeServerProvider.overrideWithValue(_nonAdminOnzokuServer),
            subsonicClientProvider.overrideWithValue(client),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: SonicSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('320 / 400 · 80%'), findsOneWidget);
      expect(find.text('122 BPM'), findsOneWidget);
      expect(find.text('Mood Distribution'), findsOneWidget);
      expect(find.text('Energetic'), findsOneWidget);
      expect(find.text('Analyze New'), findsOneWidget);
      expect(find.text('Re-analyze'), findsOneWidget);
      // Non-admin does not see the admin-only configuration link.
      expect(
        find.text('Configure Sonic workers & installation'),
        findsNothing,
      );

      // Select a specific library and trigger Analyze New.
      await tester.tap(find.byKey(const Key('settings-sonic-library-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lossless').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-sonic-analyze-new')));
      await tester.pumpAndSettle();

      expect(analyzedQueries, hasLength(1));
      expect(analyzedQueries.single['libraryId'], '2');
      expect(find.text('Sonic analysis started.'), findsOneWidget);
    },
  );

  testWidgets(
    'ServerSettingsSection shows API keys (and not ListenBrainz) for a non-admin Onzoku user',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      await db.upsertServer(_nonAdminOnzokuServer);

      final client = SubsonicClient(
        _nonAdminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/onzoku/apiKey.view') {
            final action = req.url.queryParameters['action'];
            if (action == 'list') {
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'ok',
                    'version': '1.16.1',
                    'onzokuApiKeys': {
                      'onzokuApiKey': [
                        {
                          'id': 'key-1',
                          'name': 'My Phone',
                          'prefix': 'ozk_1234',
                        },
                      ],
                    },
                  },
                }),
                200,
              );
            }
          }
          return http.Response(
            '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
            200,
          );
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(player),
            activeServerProvider.overrideWithValue(_nonAdminOnzokuServer),
            subsonicClientProvider.overrideWithValue(client),
            uploadSupportedProvider.overrideWith((_) async => false),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: ServerSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-server-listenbrainz')), findsNothing);
      expect(find.byKey(const Key('settings-server-api-keys')), findsOneWidget);
      expect(find.text('Server admin'), findsNothing);

      // Open Personal API keys dialog and verify key list.
      await tester.tap(find.byKey(const Key('settings-server-api-keys')));
      await tester.pumpAndSettle();
      expect(find.text('Personal API keys'), findsOneWidget);
      expect(find.text('My Phone'), findsOneWidget);
      expect(find.text('Revoke'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'IntegrationsSettingsSection lets non-admin Onzoku user manage ListenBrainz and per-library MusicBrainz enrichment',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      final player = FakePlayerService();
      addTearDown(db.close);
      addTearDown(player.dispose);

      var lbLinked = false;
      var lbUser = '';
      final statusQueries = <Map<String, String>>[];
      final artistTriggerQueries = <Map<String, String>>[];
      final albumTriggerQueries = <Map<String, String>>[];
      var syncCalls = 0;
      var unlinkCalls = 0;
      String? linkedToken;

      final client = SubsonicClient(
        _nonAdminOnzokuServer,
        httpClient: MockClient((req) async {
          if (req.url.path == '/rest/getMusicFolders.view') {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'musicFolders': {
                    'musicFolder': [
                      {'id': 1, 'name': 'Main Library'},
                      {'id': 2, 'name': 'Lossless'},
                    ],
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/integrations.view') {
            final q = Map<String, String>.from(req.url.queryParameters);
            statusQueries.add(q);
            final libId = q['libraryId'];
            final artistEnriched = libId == '2' ? 10 : 40;
            final artistTotal = libId == '2' ? 20 : 42;
            final albumEnriched = libId == '2' ? 15 : 80;
            final albumTotal = libId == '2' ? 25 : 88;
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'integrations': {
                    'artistInfo': {
                      'enabled': true,
                      'running': false,
                      'total': artistTotal,
                      'enriched': artistEnriched,
                      'missing': artistTotal - artistEnriched,
                    },
                    'albumInfo': {
                      'enabled': true,
                      'running': false,
                      'total': albumTotal,
                      'enriched': albumEnriched,
                      'missing': albumTotal - albumEnriched,
                    },
                    'listenBrainz': {
                      'linked': lbLinked,
                      'username': lbUser,
                    },
                    'listenBrainzSync': {
                      'syncing': false,
                      'total': 12,
                      'lastSynced': lbLinked ? '2026-12-10T00:00:00Z' : '',
                    },
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/integrations/listenBrainz/link.view') {
            linkedToken = req.url.queryParameters['token'];
            lbLinked = true;
            lbUser = 'listener_one';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'listenBrainzLink': {'username': 'listener_one'},
                },
              }),
              200,
            );
          }
          if (req.url.path == '/rest/onzoku/integrations/listenBrainz/sync.view') {
            syncCalls++;
            return http.Response(
              '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
              200,
            );
          }
          if (req.url.path ==
              '/rest/onzoku/integrations/listenBrainz/unlink.view') {
            unlinkCalls++;
            lbLinked = false;
            lbUser = '';
            return http.Response(
              '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
              200,
            );
          }
          if (req.url.path ==
              '/rest/onzoku/integrations/musicBrainz/artistInfo.view') {
            artistTriggerQueries.add(
              Map<String, String>.from(req.url.queryParameters),
            );
            return http.Response(
              '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
              200,
            );
          }
          if (req.url.path ==
              '/rest/onzoku/integrations/musicBrainz/albumInfo.view') {
            albumTriggerQueries.add(
              Map<String, String>.from(req.url.queryParameters),
            );
            return http.Response(
              '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
              200,
            );
          }
          return http.Response(
            '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
            200,
          );
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(player),
            activeServerProvider.overrideWithValue(_nonAdminOnzokuServer),
            subsonicClientProvider.overrideWithValue(client),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const Scaffold(
              body: SingleChildScrollView(child: IntegrationsSettingsSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unlinked ListenBrainz state + MusicBrainz enrichment progress indicators.
      expect(find.text('Not linked'), findsOneWidget);
      expect(find.text('40/42 enriched'), findsOneWidget);
      expect(find.text('80/88 enriched'), findsOneWidget);
      expect(
        find.byKey(const Key('settings-integrations-artist-progress')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('settings-integrations-album-progress')),
        findsOneWidget,
      );

      // Link ListenBrainz with a user token.
      await tester.enterText(
        find.byKey(const Key('settings-integrations-lb-token')),
        'lb-secret-token',
      );
      await tester.tap(find.byKey(const Key('settings-integrations-lb-link')));
      await tester.pumpAndSettle();

      expect(linkedToken, 'lb-secret-token');
      expect(find.text('Linked (listener_one)'), findsOneWidget);
      expect(find.text('Synced 2026-12-10'), findsOneWidget);

      // Sync ListenBrainz feedback.
      await tester.tap(find.byKey(const Key('settings-integrations-lb-sync')));
      await tester.pumpAndSettle();
      expect(syncCalls, 1);
      expect(find.text('ListenBrainz sync started.'), findsOneWidget);

      // Select a specific library and trigger MusicBrainz enrichment.
      await tester.tap(
        find.byKey(const Key('settings-integrations-library-picker')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lossless').last);
      await tester.pumpAndSettle();

      expect(statusQueries.last['libraryId'], '2');
      expect(find.text('10/20 enriched'), findsOneWidget);
      expect(find.text('15/25 enriched'), findsOneWidget);

      final artistBar = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('settings-integrations-artist-progress')),
      );
      expect(artistBar.value, closeTo(0.5, 0.001));

      await tester.tap(find.byKey(const Key('settings-integrations-mb-artist')));
      await tester.pumpAndSettle();
      expect(artistTriggerQueries, hasLength(1));
      expect(artistTriggerQueries.single['libraryId'], '2');

      await tester.tap(find.byKey(const Key('settings-integrations-mb-album')));
      await tester.pumpAndSettle();
      expect(albumTriggerQueries, hasLength(1));
      expect(albumTriggerQueries.single['libraryId'], '2');

      // Unlink ListenBrainz.
      await tester.tap(find.byKey(const Key('settings-integrations-lb-unlink')));
      await tester.pumpAndSettle();
      expect(unlinkCalls, 1);
      expect(find.text('Not linked'), findsOneWidget);
    },
  );
}
