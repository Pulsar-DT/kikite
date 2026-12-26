import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/desktop/drag_payload.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

const _track1 = Track(
  id: 'tr-1',
  title: 'Midnight Drive',
  artist: 'Synthwave Collective',
  album: 'Neon Horizon',
  albumId: 'alb-1',
  duration: 215,
  track: 1,
);

const _track2 = Track(
  id: 'tr-2',
  title: 'Starlight Echo',
  artist: 'Synthwave Collective',
  album: 'Neon Horizon',
  albumId: 'alb-1',
  duration: 198,
  track: 2,
);

const _album1 = Album(
  id: 'alb-1',
  name: 'Neon Horizon',
  artist: 'Synthwave Collective',
  songCount: 10,
);

const _playlist1 = Playlist(
  id: 'pl-1',
  name: 'Late Night Mix',
  songCount: 4,
);

const _smartPlaylist = Playlist(
  id: 'smart:recent',
  name: 'Recently Added',
  songCount: 25,
);

Widget _wrapApp(Widget child) => MaterialApp(
  theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'Dragging a single track onto PlaylistDropTarget highlights on hover and invokes onDrop',
    (tester) async {
      MusicDragPayload? dropped;
      var everHovered = false;

      await tester.pumpWidget(
        _wrapApp(
          Row(
            children: [
              SizedBox(
                width: 240,
                height: 60,
                child: DesktopMusicDraggable(
                  enabled: true,
                  payload: MusicDragPayload.track(_track1),
                  child: const Card(
                    key: Key('drag-source-track'),
                    child: Center(child: Text('Midnight Drive')),
                  ),
                ),
              ),
              const SizedBox(width: 40),
              SizedBox(
                width: 220,
                height: 60,
                child: PlaylistDropTarget(
                  playlist: _playlist1,
                  onDrop: (p) => dropped = p,
                  builder: (context, isHovering) {
                    if (isHovering) everHovered = true;
                    return Container(
                      key: const Key('playlist-target'),
                      color: isHovering ? Colors.teal : Colors.transparent,
                      child: Row(
                        children: [
                          Expanded(child: Text(_playlist1.name)),
                          if (isHovering)
                            const Text(
                              'HOVERING',
                              key: Key('playlist-hover-badge'),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );

      final sourceCenter = tester.getCenter(
        find.byKey(const Key('drag-source-track')),
      );
      final targetCenter = tester.getCenter(
        find.byKey(const Key('playlist-target')),
      );

      final gesture = await tester.startGesture(
        sourceCenter,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(sourceCenter + const Offset(25, 0));
      await tester.pump();

      expect(find.byKey(const Key('music-drag-feedback')), findsOneWidget);

      await gesture.moveTo(targetCenter);
      await tester.pump();

      expect(everHovered, isTrue);
      expect(find.byKey(const Key('playlist-hover-badge')), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(dropped, isNotNull);
      expect(dropped!.isSingleTrack, isTrue);
      expect(dropped!.tracks.single.id, _track1.id);
      expect(find.byKey(const Key('playlist-hover-badge')), findsNothing);
    },
  );

  testWidgets(
    'Smart playlists reject drag-and-drop payloads without highlighting',
    (tester) async {
      var dropCount = 0;
      var hovered = false;

      await tester.pumpWidget(
        _wrapApp(
          Row(
            children: [
              SizedBox(
                width: 200,
                height: 60,
                child: DesktopMusicDraggable(
                  enabled: true,
                  payload: MusicDragPayload.track(_track1),
                  child: const Card(
                    key: Key('drag-source'),
                    child: Center(child: Text('Track')),
                  ),
                ),
              ),
              const SizedBox(width: 40),
              SizedBox(
                width: 200,
                height: 60,
                child: PlaylistDropTarget(
                  playlist: _smartPlaylist,
                  onDrop: (_) => dropCount++,
                  builder: (_, isHovering) {
                    if (isHovering) hovered = true;
                    return Container(
                      key: const Key('smart-playlist-target'),
                      alignment: Alignment.center,
                      child: Text(_smartPlaylist.name),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('drag-source'))),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('smart-playlist-target'))),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(hovered, isFalse);
      expect(dropCount, 0);
    },
  );

  testWidgets(
    'Dragging multi-track payload onto QueueDropTarget shows count badge, hover highlight, and invokes onDrop',
    (tester) async {
      MusicDragPayload? dropped;

      await tester.pumpWidget(
        _wrapApp(
          Row(
            children: [
              SizedBox(
                width: 260,
                height: 60,
                child: DesktopMusicDraggable(
                  enabled: true,
                  payload: MusicDragPayload.tracks(const [_track1, _track2]),
                  child: const Card(
                    key: Key('multi-track-source'),
                    child: Center(child: Text('2 Selected Tracks')),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 260,
                height: 200,
                child: QueueDropTarget(
                  dropHintLabel: 'Add to queue',
                  onDrop: (p) => dropped = p,
                  child: Container(
                    key: const Key('queue-panel-body'),
                    alignment: Alignment.center,
                    child: const Text('Docked Queue'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      final sourceCenter = tester.getCenter(
        find.byKey(const Key('multi-track-source')),
      );
      final queueCenter = tester.getCenter(
        find.byKey(const Key('queue-panel-body')),
      );

      final gesture = await tester.startGesture(
        sourceCenter,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(sourceCenter + const Offset(30, 0));
      await tester.pump();

      expect(find.byKey(const Key('music-drag-feedback')), findsOneWidget);
      expect(find.text('2 tracks'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      await gesture.moveTo(queueCenter);
      await tester.pump();

      expect(
        find.byKey(const Key('queue-drop-target-highlight')),
        findsOneWidget,
      );
      expect(find.text('Add to queue (2)'), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(dropped, isNotNull);
      expect(dropped!.isMultiTrack, isTrue);
      expect(dropped!.tracks.map((t) => t.id).toList(), ['tr-1', 'tr-2']);
      expect(
        find.byKey(const Key('queue-drop-target-highlight')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Dragging album payload onto QueueDropTarget delivers album and respects enabled: false on mobile',
    (tester) async {
      MusicDragPayload? dropped;

      await tester.pumpWidget(
        _wrapApp(
          Row(
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: DesktopMusicDraggable(
                  key: const Key('album-draggable'),
                  enabled: true,
                  payload: MusicDragPayload.album(_album1),
                  child: const Card(
                    child: Center(child: Text('Neon Horizon')),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 140,
                height: 140,
                child: DesktopMusicDraggable(
                  key: const Key('album-mobile'),
                  enabled: false,
                  payload: MusicDragPayload.album(_album1),
                  child: const Card(
                    child: Center(child: Text('Mobile Album')),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 220,
                height: 180,
                child: QueueDropTarget(
                  onDrop: (p) => dropped = p,
                  child: Container(
                    key: const Key('queue-target-album'),
                    alignment: Alignment.center,
                    child: const Text('Queue'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      // Mobile-disabled draggable must not mount a Draggable wrapper.
      expect(
        find.descendant(
          of: find.byKey(const Key('album-mobile')),
          matching: find.byType(Draggable<MusicDragPayload>),
        ),
        findsNothing,
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('album-draggable'))),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(
        tester.getCenter(find.byKey(const Key('queue-target-album'))),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('queue-drop-target-highlight')),
        findsOneWidget,
      );

      await gesture.up();
      await tester.pumpAndSettle();

      expect(dropped, isNotNull);
      expect(dropped!.isAlbum, isTrue);
      expect(dropped!.album?.id, _album1.id);
      expect(dropped!.itemCount, 10);
    },
  );
}
