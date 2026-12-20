import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/core/api/onzoku_models.dart';
import 'package:kikite/core/tagger/musicbrainz_seeding.dart';
import 'package:kikite/core/tagger/musicbrainz_tagger_listener.dart';

void main() {
  group('MusicBrainz Release Seeding', () {
    test('builds single-track release seed URI with duration in ms and tport', () {
      const item = TaggerQueueItem(
        id: 'q-single',
        label: 'My Single',
        files: ['/uploads/01_midnight.flac'],
        currentTags: [
          TaggerTrackTags(
            path: '/uploads/01_midnight.flac',
            filename: '01_midnight.flac',
            title: 'Midnight Drive',
            artist: 'Synth Runner',
            album: 'Midnight Drive',
            albumArtist: 'Synth Runner',
            year: 2024,
            track: 1,
            trackTotal: 1,
            duration: 215,
          ),
        ],
      );

      final uri = buildMusicBrainzReleaseSeedUri(item, taggerPort: 8000);
      expect(uri.scheme, 'https');
      expect(uri.host, 'musicbrainz.org');
      expect(uri.path, '/release/add');
      expect(uri.queryParameters['name'], 'Midnight Drive');
      expect(uri.queryParameters['artist_credit.names.0.name'], 'Synth Runner');
      expect(uri.queryParameters['type'], 'Single');
      expect(uri.queryParameters['status'], 'official');
      expect(uri.queryParameters['date.year'], '2024');
      expect(uri.queryParameters['mediums.0.format'], 'Digital Media');
      expect(uri.queryParameters['mediums.0.track.0.name'], 'Midnight Drive');
      expect(uri.queryParameters['mediums.0.track.0.number'], '1');
      expect(uri.queryParameters['mediums.0.track.0.length'], '215000');
      expect(
        uri.queryParameters['mediums.0.track.0.artist_credit.names.0.name'],
        'Synth Runner',
      );
      expect(uri.queryParameters['edit_note'], 'Seeded from Kikite');
      expect(uri.queryParameters['tport'], '8000');
    });

    test('groups multi-disc tracks into separate mediums and sorts tracks', () {
      const item = TaggerQueueItem(
        id: 'q-album',
        files: ['/a/d2t1.flac', '/a/d1t2.flac', '/a/d1t1.flac'],
        currentTags: [
          TaggerTrackTags(
            title: 'Bonus Track',
            artist: 'Band A',
            album: 'Deluxe Edition',
            albumArtist: 'Band A',
            disc: 2,
            track: 1,
            duration: 180,
          ),
          TaggerTrackTags(
            title: 'Second Song',
            artist: 'Band A',
            album: 'Deluxe Edition',
            albumArtist: 'Band A',
            disc: 1,
            track: 2,
            duration: 200,
          ),
          TaggerTrackTags(
            title: 'Opening Track',
            artist: 'Band A',
            album: 'Deluxe Edition',
            albumArtist: 'Band A',
            disc: 1,
            track: 1,
            duration: 150,
          ),
        ],
      );

      final fields = buildMusicBrainzReleaseSeedFields(item);
      expect(fields['type'], 'Album');
      expect(fields['name'], 'Deluxe Edition');
      expect(fields['mediums.0.format'], 'Digital Media');
      expect(fields['mediums.0.track.0.name'], 'Opening Track');
      expect(fields['mediums.0.track.1.name'], 'Second Song');
      expect(fields['mediums.1.format'], 'Digital Media');
      expect(fields['mediums.1.track.0.name'], 'Bonus Track');
      expect(fields.containsKey('tport'), isFalse);
    });

    test('falls back to cleaned filenames and folder name when tags are empty', () {
      const item = TaggerQueueItem(
        id: 'q-untagged',
        label: 'Indie Artist - Hidden EP [FLAC]',
        files: [
          '/uploads/01 - First_Song.flac',
          '/uploads/02 - Second_Song.flac',
        ],
      );

      final fields = buildMusicBrainzReleaseSeedFields(item);
      expect(fields['artist_credit.names.0.name'], 'Indie Artist');
      expect(fields['name'], 'Hidden EP');
      expect(fields['mediums.0.track.0.name'], 'First Song');
      expect(fields['mediums.0.track.1.name'], 'Second Song');
    });

    test('escapes HTML entities in auto-POST release seed form', () {
      final html = buildMusicBrainzReleaseSeedHtml({
        'name': 'Rock & Roll <"Live">',
        'edit_note': "Seeded from 'Kikite'",
      });
      expect(html, contains('action="https://musicbrainz.org/release/add"'));
      expect(html, contains('value="Rock &amp; Roll &lt;&quot;Live&quot;&gt;"'));
      expect(html, contains('value="Seeded from &#39;Kikite&#39;"'));
    });

    test('builds MusicBrainz search URI with optional tport', () {
      final uri = buildMusicBrainzSearchUri(
        artist: 'Daft Punk',
        album: 'Discovery',
        taggerPort: 8000,
      );
      expect(uri.host, 'musicbrainz.org');
      expect(uri.path, '/search');
      expect(uri.queryParameters['type'], 'release');
      expect(uri.queryParameters['query'], 'Daft Punk Discovery');
      expect(uri.queryParameters['tport'], '8000');
    });
  });

  group('MusicBrainz Tagger Callback Parser & Loopback Listener', () {
    const validReleaseId = '11111111-2222-3333-4444-555555555555';
    const validRecordingId = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';

    test('parses Picard-compatible callback paths and rejects bad UUIDs', () {
      final album = parseMusicBrainzTaggerCallbackUri(
        Uri.parse('http://127.0.0.1:8000/openalbum?id=$validReleaseId'),
      );
      expect(album?.kind, MusicBrainzTaggerEventKind.release);
      expect(album?.id, validReleaseId);

      final nat = parseMusicBrainzTaggerCallbackUri(
        Uri.parse(
          'http://127.0.0.1:8000/opennat?id=${validRecordingId.toUpperCase()}',
        ),
      );
      expect(nat?.kind, MusicBrainzTaggerEventKind.recording);
      expect(nat?.id, validRecordingId);

      expect(
        parseMusicBrainzTaggerCallbackUri(
          Uri.parse('http://127.0.0.1:8000/openalbum?id=not-a-uuid'),
        ),
        isNull,
      );
      expect(
        parseMusicBrainzTaggerCallbackUri(
          Uri.parse('http://127.0.0.1:8000/unknown?id=$validReleaseId'),
        ),
        isNull,
      );
    });

    test('serves loopback HTTP callbacks with CORS and one-shot seed POST', () async {
      if (!MusicBrainzTaggerListener.isSupported) return;

      final listener = createMusicBrainzTaggerListener();
      addTearDown(listener.dispose);

      final port = await listener.start(port: 0);
      expect(port, greaterThan(0));
      expect(listener.isRunning, isTrue);
      expect(listener.boundPort, port);

      final received = <MusicBrainzTaggerEvent>[];
      final sub = listener.events.listen(received.add);
      addTearDown(sub.cancel);

      // Probe root endpoint
      final rootRes = await http.get(Uri.parse('http://127.0.0.1:$port/'));
      expect(rootRes.statusCode, 200);
      expect(rootRes.headers['access-control-allow-origin'], '*');

      // Trigger openalbum release callback
      final albumRes = await http.get(
        Uri.parse('http://127.0.0.1:$port/openalbum?id=$validReleaseId'),
      );
      expect(albumRes.statusCode, 200);
      expect(albumRes.headers['access-control-allow-origin'], '*');

      // Trigger opennat recording callback
      final recRes = await http.get(
        Uri.parse('http://127.0.0.1:$port/opennat?id=$validRecordingId'),
      );
      expect(recRes.statusCode, 200);

      // Invalid UUID returns 400 and does not emit an event
      final badRes = await http.get(
        Uri.parse('http://127.0.0.1:$port/openalbum?id=bad-id'),
      );
      expect(badRes.statusCode, 400);

      // Allow stream microtasks to flush
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(received, hasLength(2));
      expect(received[0].kind, MusicBrainzTaggerEventKind.release);
      expect(received[0].id, validReleaseId);
      expect(received[1].kind, MusicBrainzTaggerEventKind.recording);
      expect(received[1].id, validRecordingId);

      // One-shot POST seed form works once then returns 404
      final seedUri = listener.registerOneShotSeedPost({
        'name': 'Giant Compilation',
      });
      expect(seedUri, isNotNull);
      final firstSeed = await http.get(seedUri!);
      expect(firstSeed.statusCode, 200);
      expect(firstSeed.body, contains('Giant Compilation'));

      final secondSeed = await http.get(seedUri);
      expect(secondSeed.statusCode, 404);

      await listener.stop();
      expect(listener.isRunning, isFalse);
      expect(listener.boundPort, isNull);
    });
  });
}
