import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/version.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/router.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/desktop/desktop_media_controls.dart';
import 'package:kikite/core/desktop/discord_cover_resolver.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';
import 'package:kikite/core/desktop/mpris_service.dart';
import 'package:kikite/core/desktop/update_service.dart';
import 'package:kikite/core/desktop/wake_lock_service.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/settings_screen.dart';
import 'package:kikite/main.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

void main() {
  group('M3.1 MPRIS metadata & path helpers', () {
    test('sanitizes D-Bus track object path and builds Metadata dictionary', () {
      expect(
        mprisTrackObjectPath('tr-1/alpha:beta'),
        DBusObjectPath('/com/kikite/track/tr_1_alpha_beta'),
      );
      expect(
        mprisTrackObjectPath(null),
        DBusObjectPath('/org/mpris/MediaPlayer2/TrackList/NoTrack'),
      );

      final track = const Track(
        id: 'tr-42',
        title: 'Midnight',
        artists: [
          ArtistRef(id: 'ar-1', name: 'Artist A'),
          ArtistRef(id: 'ar-2', name: 'Artist B'),
        ],
        album: 'Nocturne',
        track: 3,
        discNumber: 1,
        duration: 215,
      );
      final meta = buildMprisMetadata(
        MprisPlayerSnapshot(
          track: track,
          playing: true,
          duration: const Duration(seconds: 215),
          repeatMode: RepeatMode.all,
          artUrl: 'https://onzoku.local/cover.jpg',
        ),
      );

      expect(meta['xesam:title'], const DBusString('Midnight'));
      expect(meta['xesam:album'], const DBusString('Nocturne'));
      expect(meta['mpris:length'], const DBusInt64(215000000));
      expect(meta['xesam:trackNumber'], const DBusInt32(3));
      expect(
        meta['xesam:artist'],
        DBusArray.string(const ['Artist A', 'Artist B']),
      );
      expect(
        meta['mpris:artUrl'],
        const DBusString('https://onzoku.local/cover.jpg'),
      );
      expect(
        meta['xesam:url'],
        const DBusString('kikite://track/tr-42'),
      );
    });

    test('exports credential-free xesam:url with positionMs and autoPlay', () {
      const track = Track(
        id: 'tr:42/a',
        title: 'Midnight',
        artist: 'Artist A',
        duration: 215,
      );
      final playingMeta = buildMprisMetadata(
        const MprisPlayerSnapshot(
          track: track,
          playing: true,
          position: Duration(milliseconds: 42500),
          duration: Duration(seconds: 215),
          artUrl:
              'https://music.example.com/rest/getCoverArt?id=al-1&u=alice&t=secret&s=salt',
        ),
      );
      expect(
        playingMeta['xesam:url'],
        const DBusString(
          'kikite://track/tr%3A42%2Fa?positionMs=42500&autoPlay=1',
        ),
      );
      expect(playingMeta.containsKey('mpris:artUrl'), isFalse);

      final pausedMeta = buildMprisMetadata(
        const MprisPlayerSnapshot(
          track: track,
          playing: false,
          position: Duration(seconds: 10),
          duration: Duration(seconds: 215),
        ),
      );
      expect(
        pausedMeta['xesam:url'],
        const DBusString(
          'kikite://track/tr%3A42%2Fa?positionMs=10000&autoPlay=0',
        ),
      );
    });

    test('exports MPRIS2 root properties and handles OpenUri method call', () async {
      String? openedUri;
      final service = LinuxMprisService(
        handlers: MprisCommandHandlers(
          onPlay: () async {},
          onPause: () async {},
          onPlayPause: () async {},
          onStop: () async {},
          onNext: () async {},
          onPrevious: () async {},
          onSeekBy: (_) async {},
          onSetPosition: (_) async {},
          onSetVolume: (_) async {},
          onSetShuffle: (_) async {},
          onSetLoopStatus: (_) async {},
          onOpenUri: (uri) async => openedUri = uri,
        ),
      );
      addTearDown(service.dispose);

      final dbusObj = service.createDBusObjectForTesting();
      final rootPropsResp = await dbusObj.getAllProperties(
        LinuxMprisService.rootInterface,
      );
      expect(rootPropsResp, isA<DBusGetAllPropertiesResponse>());
      final rootProps = (rootPropsResp as DBusGetAllPropertiesResponse)
          .returnValues
          .first
          .asStringVariantDict();
      expect(rootProps['DesktopEntry'], const DBusString('com.pulsar.kikite'));
      expect(rootProps['Identity'], const DBusString('Kikite'));
      expect(
        rootProps['SupportedUriSchemes'],
        DBusArray.string(const ['kikite', 'onzoku']),
      );
      expect(
        rootProps['SupportedMimeTypes'],
        DBusArray.string(const [
          'audio/mpeg',
          'audio/flac',
          'audio/ogg',
          'audio/mp4',
          'audio/opus',
          'audio/wav',
          'x-scheme-handler/kikite',
          'x-scheme-handler/onzoku',
        ]),
      );

      final introspected = dbusObj.introspect();
      final playerIface = introspected.firstWhere(
        (i) => i.name == LinuxMprisService.playerInterface,
      );
      expect(
        playerIface.methods.any((m) => m.name == 'OpenUri'),
        isTrue,
      );

      const handoffUri = 'kikite://track/tr-42?positionMs=30000&autoPlay=1';
      final okResp = await dbusObj.handleMethodCall(
        DBusMethodCall(
          sender: ':1.99',
          interface: LinuxMprisService.playerInterface,
          name: 'OpenUri',
          values: const [DBusString(handoffUri)],
        ),
      );
      expect(okResp, isA<DBusMethodSuccessResponse>());
      expect(openedUri, handoffUri);

      final badResp = await dbusObj.handleMethodCall(
        DBusMethodCall(
          sender: ':1.99',
          interface: LinuxMprisService.playerInterface,
          name: 'OpenUri',
          values: const [DBusInt64(123)],
        ),
      );
      expect(badResp, isA<DBusMethodErrorResponse>());
    });
  });

  group('M3.2 DesktopWakeLockService', () {
    test('spawns systemd-inhibit once on acquire and kills on release', () async {
      final calls = <(String, List<String>)>[];
      final wakeLock = DesktopWakeLockService(
        isLinuxOverride: true,
        isMacOsOverride: false,
        processStarter: (exe, args) async {
          calls.add((exe, args));
          return Process.start('sleep', ['30']);
        },
      );

      await wakeLock.setActive(true);
      await wakeLock.setActive(true);
      expect(wakeLock.isActive, isTrue);
      expect(calls, hasLength(1));
      expect(calls.first.$1, 'systemd-inhibit');
      expect(calls.first.$2, containsAll(['--what=sleep', '--who=Kikite', 'sh', '-c', '$pid']));

      await wakeLock.setActive(false);
      expect(wakeLock.isActive, isFalse);
      await wakeLock.dispose();
    });

    test('uses Windows SetThreadExecutionState hook idempotently and releases on dispose', () async {
      final calls = <bool>[];
      final wakeLock = DesktopWakeLockService(
        isLinuxOverride: false,
        isMacOsOverride: false,
        isWindowsOverride: true,
        windowsWakeLockSetter: (active) {
          calls.add(active);
          return true;
        },
      );

      expect(wakeLock.isSupported, isTrue);
      await wakeLock.setActive(true);
      await wakeLock.setActive(true);
      expect(wakeLock.isActive, isTrue);
      expect(calls, [true]);

      await wakeLock.setActive(false);
      await wakeLock.setActive(false);
      expect(wakeLock.isActive, isFalse);
      expect(calls, [true, false]);

      await wakeLock.setActive(true);
      expect(wakeLock.isActive, isTrue);
      await wakeLock.dispose();
      expect(wakeLock.isActive, isFalse);
      expect(calls, [true, false, true, false]);
    });
  });

  group('M3.3 DiscordRpcService', () {
    test('encodes and reassembles split binary IPC packets', () {
      final pktA = encodeDiscordIpcPacket(0, {'v': 1, 'client_id': '123'});
      final pktB = encodeDiscordIpcPacket(1, {'cmd': 'SET_ACTIVITY'});
      final combined = Uint8List.fromList([...pktA, ...pktB]);

      final part1 = decodeDiscordIpcPackets(combined.sublist(0, 12));
      expect(part1.packets, isEmpty);
      expect(part1.remainder.length, 12);

      final tail = Uint8List.fromList([
        ...part1.remainder,
        ...combined.sublist(12),
      ]);
      final part2 = decodeDiscordIpcPackets(tail);
      expect(part2.packets, hasLength(2));
      expect(part2.remainder, isEmpty);
      expect(part2.packets[0].op, 0);
      expect(part2.packets[0].payload['client_id'], '123');
      expect(part2.packets[1].op, 1);
      expect(part2.packets[1].payload['cmd'], 'SET_ACTIVITY');
    });

    test('completes Unix IPC handshake, sends SET_ACTIVITY, and clears on pause', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_rpc_test_');
      final sockPath = '${tmpDir.path}/discord-ipc-0';
      final received = <DiscordIpcPacket>[];
      final server = await ServerSocket.bind(
        InternetAddress(sockPath, type: InternetAddressType.unix),
        0,
      );

      final serverSub = server.listen((client) {
        var buf = Uint8List(0);
        client.listen((chunk) {
          buf = Uint8List.fromList([...buf, ...chunk]);
          final decoded = decodeDiscordIpcPackets(buf);
          buf = decoded.remainder;
          for (final pkt in decoded.packets) {
            received.add(pkt);
            if (pkt.op == 0) {
              client.add(encodeDiscordIpcPacket(1, {'evt': 'READY'}));
            }
          }
        });
      });

      final rpc = DiscordRpcService(
        socketCandidatesResolver: () => [sockPath],
        reconnectCooldown: Duration.zero,
      );

      try {
        const track = Track(
          id: 't1',
          title: 'Starlight',
          artist: 'Muse',
          album: 'Black Holes',
          duration: 240,
        );
        const cfg = DiscordRpcConfig(
          enabled: true,
          showWhenPaused: false,
          displayType: 1,
          clientId: '999888777',
          activityType: 2,
          showTimestamps: true,
        );

        await rpc.update(
          config: cfg,
          track: track,
          playing: true,
          position: const Duration(seconds: 30),
          duration: const Duration(seconds: 240),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(received.length, greaterThanOrEqualTo(2));
        expect(received[0].op, 0);
        expect(received[0].payload['client_id'], '999888777');
        expect(received[1].payload['cmd'], 'SET_ACTIVITY');
        final activity =
            received[1].payload['args']['activity'] as Map<String, dynamic>;
        expect(activity['details'], 'Starlight');
        expect(activity['state'], 'Muse');
        expect(activity['type'], 2);
        expect(activity['status_display_type'], 1);
        expect(activity['timestamps'], isNotNull);

        await rpc.update(
          config: cfg,
          track: track,
          playing: false,
          position: const Duration(seconds: 30),
          duration: const Duration(seconds: 240),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(received.length, greaterThanOrEqualTo(3));
        final clearArgs = received.last.payload['args'] as Map<String, dynamic>;
        expect(clearArgs.containsKey('activity'), isFalse);
      } finally {
        await rpc.dispose();
        await serverSub.cancel();
        await server.close();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('enumerates Windows named pipe candidates and works over Windows transport', () async {
      final candidates = DiscordRpcService.defaultWindowsPipeCandidates();
      expect(candidates, hasLength(10));
      expect(candidates.first, r'\\.\pipe\discord-ipc-0');
      expect(candidates.last, r'\\.\pipe\discord-ipc-9');

      final received = <DiscordIpcPacket>[];
      final controller = StreamController<Uint8List>();
      var closed = false;

      final rpc = DiscordRpcService(
        isWindowsOverride: true,
        reconnectCooldown: Duration.zero,
        transportOpener: (path) async {
          if (path != r'\\.\pipe\discord-ipc-1') return null;
          return _FakeDiscordTransport(
            stream: controller.stream,
            onWrite: (bytes) {
              final decoded = decodeDiscordIpcPackets(bytes);
              for (final pkt in decoded.packets) {
                received.add(pkt);
                if (pkt.op == 0) {
                  controller.add(encodeDiscordIpcPacket(1, {'evt': 'READY'}));
                }
              }
            },
            onClose: () async {
              closed = true;
              if (!controller.isClosed) {
                await controller.close();
              }
            },
          );
        },
      );

      const track = Track(
        id: 't-win',
        title: 'Digital Love',
        artist: 'Daft Punk',
        album: 'Discovery',
        duration: 301,
      );
      const cfg = DiscordRpcConfig(enabled: true, clientId: '111222333');

      await rpc.update(
        config: cfg,
        track: track,
        playing: true,
        position: const Duration(seconds: 12),
        duration: const Duration(seconds: 301),
      );

      expect(received, hasLength(2));
      expect(received[0].op, 0);
      expect(received[0].payload['client_id'], '111222333');
      expect(received[1].payload['cmd'], 'SET_ACTIVITY');
      expect(received[1].payload['args']['activity']['details'], 'Digital Love');

      await rpc.dispose();
      expect(closed, isTrue);
    });
  });

  group('Desktop ChannelDesktopMediaControls', () {
    test('pushes metadata updates and handles native remote commands', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('kikite/media_controls_test');
      final outgoing = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            outgoing.add(call);
            return true;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final events = <String>[];
      Duration? seekedTo;
      final controls = ChannelDesktopMediaControls(
        channel: channel,
        isSupportedOverride: true,
        handlers: MprisCommandHandlers(
          onPlay: () async => events.add('play'),
          onPause: () async => events.add('pause'),
          onPlayPause: () async => events.add('playPause'),
          onStop: () async => events.add('stop'),
          onNext: () async => events.add('next'),
          onPrevious: () async => events.add('previous'),
          onSeekBy: (_) async {},
          onSetPosition: (pos) async => seekedTo = pos,
          onSetVolume: (_) async {},
          onSetShuffle: (_) async {},
          onSetLoopStatus: (_) async {},
        ),
      );

      await controls.start();
      await controls.updateSnapshot(
        const MprisPlayerSnapshot(
          track: Track(
            id: 'tr-1',
            title: 'Midnight City',
            artist: 'M83',
            album: 'Hurry Up',
            duration: 243,
          ),
          playing: true,
          position: Duration(seconds: 42),
          duration: Duration(seconds: 243),
          artUrl: 'https://example.org/art.jpg',
        ),
      );

      expect(outgoing, hasLength(1));
      expect(outgoing.first.method, 'updateMetadata');
      final args = outgoing.first.arguments as Map<Object?, Object?>;
      expect(args['hasTrack'], isTrue);
      expect(args['title'], 'Midnight City');
      expect(args['artist'], 'M83');
      expect(args['album'], 'Hurry Up');
      expect(args['durationMs'], 243000);
      expect(args['positionMs'], 42000);
      expect(args['playing'], isTrue);

      Future<void> sendNative(String method, [dynamic arg]) async {
        final data = const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arg),
        );
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(channel.name, data, (_) {});
      }

      await sendNative('play');
      await sendNative('pause');
      await sendNative('playPause');
      await sendNative('next');
      await sendNative('previous');
      await sendNative('seek', 95000);

      expect(events, ['play', 'pause', 'playPause', 'next', 'previous']);
      expect(seekedTo, const Duration(seconds: 95));

      await controls.dispose();
      expect(outgoing.last.method, 'clear');
    });
  });

  group('M3.4 DesktopUpdateService (GitHub Releases)', () {
    test('compareSemver orders versions properly', () {
      expect(compareSemver('0.0.1', 'v0.0.2'), lessThan(0));
      expect(compareSemver('0.1.0+5', '0.1.0'), 0);
      expect(compareSemver('1.0.0-rc.1', '1.0.0'), lessThan(0));
      expect(compareSemver('1.2.0', '1.1.9'), greaterThan(0));
    });

    test('uses Pulsar-DT/kikite and kAppVersion defaults', () {
      final svc = DesktopUpdateService();
      expect(svc.repo, 'Pulsar-DT/kikite');
      expect(svc.currentVersion, kAppVersion);
      expect(
        svc.latestReleaseUri.toString(),
        'https://api.github.com/repos/Pulsar-DT/kikite/releases/latest',
      );
      svc.dispose();
    });

    test('parses latest GitHub release and streams platform asset download', () async {
      final client = MockClient((req) async {
        if (req.url.host == 'api.github.com') {
          return http.Response(
            jsonEncode({
              'tag_name': 'v1.1.0',
              'html_url': 'https://github.com/Pulsar-DT/kikite/releases/tag/v1.1.0',
              'body': '- Added M3 desktop polish',
              'assets': [
                {
                  'name': 'Kikite-1.1.0-x86_64.AppImage',
                  'browser_download_url': 'https://github.com/Pulsar-DT/kikite/releases/download/v1.1.0/Kikite.AppImage',
                  'size': 11,
                },
                {
                  'name': 'Kikite-1.1.0-setup.exe',
                  'browser_download_url': 'https://github.com/Pulsar-DT/kikite/releases/download/v1.1.0/Kikite.exe',
                  'size': 11,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('binary-data', 200, headers: {'content-length': '11'});
      });

      final tmpDir = await Directory.systemTemp.createTemp('kikite_upd_test_');
      final svc = DesktopUpdateService(
        httpClient: client,
        currentVersion: '1.0.0',
      );
      try {
        final check = await svc.checkForUpdates();
        expect(check.status, DesktopUpdateStatus.updateAvailable);
        final asset = check.release!.pickAssetForCurrentPlatform(
          isLinuxOverride: true,
          isWindowsOverride: false,
          isMacOsOverride: false,
        );
        expect(asset?.name, 'Kikite-1.1.0-x86_64.AppImage');

        double lastProgress = 0;
        final downloaded = await svc.downloadAsset(
          asset!,
          destinationDir: tmpDir,
          onProgress: (p) => lastProgress = p,
        );
        expect(lastProgress, 1.0);
        expect(await downloaded.readAsString(), 'binary-data');
      } finally {
        svc.dispose();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('maps HTTP 404 to noReleases status cleanly', () async {
      final svc = DesktopUpdateService(
        httpClient: MockClient((_) async => http.Response('Not Found', 404)),
      );
      final check = await svc.checkForUpdates();
      expect(check.status, DesktopUpdateStatus.noReleases);
      svc.dispose();
    });
  });

  group('Settings Desktop section & M3.5 Keyboard shortcuts', () {
    testWidgets('Settings Desktop toggles persist and shortcuts dialog lists M3 keys', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fake = FakePlayerService();
      addTearDown(db.close);
      addTearDown(fake.dispose);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fake),
            enableDesktopIntegrationsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Desktop wide layout shows the left category rail.
      await tester.tap(find.text('Playback & Audio'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Prevent sleep while playing'),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('settings-desktop-content')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Prevent sleep while playing'), findsOneWidget);

      await tester.tap(find.text('Discord'));
      await tester.pumpAndSettle();
      expect(find.text('Discord Rich Presence'), findsOneWidget);

      await tester.tap(find.text('Discord Rich Presence'));
      await tester.pumpAndSettle();
      expect(find.text('Show when paused'), findsOneWidget);
      expect(find.text('Discord status display'), findsOneWidget);
      expect(find.text('Cover art source'), findsOneWidget);
      expect(find.text('Public server cover'), findsOneWidget);

      await tester.tap(find.text('Advanced'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Keyboard shortcuts'),
        200,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings-desktop-content')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(find.text('Keyboard shortcuts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keyboard shortcuts'));
      await tester.pumpAndSettle();
      expect(find.text('Space / K'), findsOneWidget);
      expect(find.text('Toggle shuffle'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('Global M3.5 shortcuts control volume, mute, seek, shuffle, repeat', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      const srv = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'http://127.0.0.1:4500',
        authMode: AuthMode.apiKey,
        credential: 'test-key',
        isActive: true,
      );
      await db.upsertServer(srv);
      final fake = FakePlayerService();
      final mockSubsonic = SubsonicClient(
        srv,
        httpClient: MockClient(
          (_) async => http.Response(
            '{"subsonic-response":{"status":"ok","version":"1.16.1"}}',
            200,
          ),
        ),
      );
      addTearDown(db.close);
      addTearDown(fake.dispose);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fake),
          subsonicClientProvider.overrideWithValue(mockSubsonic),
          homeFeedProvider.overrideWithBuild((_, _) => const HomeFeedData()),
          quickPicksProvider.overrideWithBuild((_, _) => const []),
          enableDesktopIntegrationsProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const KikiteApp(enableSplash: false),
        ),
      );
      await tester.pumpAndSettle();

      final ctrl = container.read(playbackControllerProvider);
      await ctrl.playTracks(const [
        Track(id: 'tr-1', title: 'Track 1', artist: 'Artist', duration: 180),
        Track(id: 'tr-2', title: 'Track 2', artist: 'Artist', duration: 200),
      ]);
      await ctrl.seek(const Duration(seconds: 30));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.pump();
      expect(fake.position, const Duration(seconds: 40));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pump();
      expect(fake.position, const Duration(seconds: 30));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(container.read(playbackProvider).volume, closeTo(0.95, 0.001));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.pump();
      expect(container.read(playbackProvider).volume, 0.0);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.pump();
      expect(container.read(playbackProvider).volume, closeTo(0.95, 0.001));

      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pump();
      expect(container.read(playbackProvider).queue.shuffled, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      expect(container.read(playbackProvider).queue.repeatMode, RepeatMode.all);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.pump();
      expect(container.read(playbackProvider).playing, isFalse);

      container.read(routerProvider).go('/search');
      await tester.pumpAndSettle();
      final searchField = find.byType(TextField).first;
      await tester.tap(searchField);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(container.read(playbackProvider).playing, isFalse);
    });
  });

  group('M3.3 DiscordCoverResolver priority & LAN fallback', () {
    test('respects server vs MBZ+CAA priority and falls back to MBZ+CAA on LAN', () async {
      final client = MockClient((req) async {
        if (req.url.host == 'musicbrainz.org') {
          return http.Response(
            jsonEncode({
              'release-groups': [
                {'id': '12345678-1234-4123-8123-123456789abc'},
              ],
            }),
            200,
          );
        }
        if (req.url.host == 'coverartarchive.org') {
          return http.Response(
            jsonEncode({
              'images': [
                {
                  'front': true,
                  'thumbnails': {'large': 'https://caa.example/front-500.jpg'},
                },
              ],
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final resolver = DiscordCoverResolver(httpClient: client);
      addTearDown(resolver.dispose);

      const track = Track(
        id: 't-cover',
        title: 'Spoliarium',
        artist: 'Eraserheads',
        album: 'Sticker Happy',
        albumId: 'al-1',
        coverArt: 'al-1',
      );
      const lanServer = ServerConfig(
        id: 's-lan',
        name: 'LAN',
        baseUrl: 'http://10.0.0.5:4500',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );
      const publicServer = ServerConfig(
        id: 's-pub',
        name: 'Public',
        baseUrl: 'https://music.example.org',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );

      final lanResolved = await resolver.resolveCoverUrl(
        track: track,
        priority: DiscordImagePriority.server,
        server: lanServer,
      );
      expect(lanResolved, 'https://caa.example/front-500.jpg');

      final pubServerNoClient = await resolver.resolveCoverUrl(
        track: track,
        priority: DiscordImagePriority.server,
        server: publicServer,
      );
      expect(pubServerNoClient, 'https://caa.example/front-500.jpg');
      expect(pubServerNoClient, isNot(contains('/rest/getCoverArt')));

      final pubMbzFirst = await resolver.resolveCoverUrl(
        track: track,
        priority: DiscordImagePriority.musicbrainz,
        server: publicServer,
      );
      expect(pubMbzFirst, 'https://caa.example/front-500.jpg');

      // Unauthenticated public server albumInfo URL is allowed when server priority is selected.
      final publicAlbumInfoClient = SubsonicClient(
        publicServer,
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/rest/getAlbumInfo2.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'albumInfo': {
                    'largeImageUrl':
                        'https://cdn.example.org/covers/sticker-happy.jpg',
                  },
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(publicAlbumInfoClient.close);

      resolver.clearCache();
      final pubServerWithPublicArt = await resolver.resolveCoverUrl(
        track: track,
        priority: DiscordImagePriority.server,
        server: publicServer,
        client: publicAlbumInfoClient,
      );
      expect(
        pubServerWithPublicArt,
        'https://cdn.example.org/covers/sticker-happy.jpg',
      );

      // Authenticated server URLs with credentials/tokens must NEVER be leaked to Discord RPC.
      final authAlbumInfoClient = SubsonicClient(
        publicServer,
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/rest/getAlbumInfo2.view')) {
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'albumInfo': {
                    'largeImageUrl':
                        'https://music.example.org/rest/getCoverArt?id=al-1&apiKey=secret',
                  },
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(authAlbumInfoClient.close);

      resolver.clearCache();
      final pubServerAuthArt = await resolver.resolveCoverUrl(
        track: track,
        priority: DiscordImagePriority.server,
        server: publicServer,
        client: authAlbumInfoClient,
      );
      expect(pubServerAuthArt, 'https://caa.example/front-500.jpg');
      expect(pubServerAuthArt, isNot(contains('apiKey')));
      expect(pubServerAuthArt, isNot(contains('/rest/getCoverArt')));

      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://music.example.org/rest/getCoverArt?id=al-1&t=tok&s=salt',
        ),
        isFalse,
      );
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://user:pass@music.example.org/cover.jpg',
        ),
        isFalse,
      );
      expect(
        DiscordCoverResolver.isPublicUrl(
          'https://cdn.example.org/covers/sticker-happy.jpg',
        ),
        isTrue,
      );
    });
  });

  group('Desktop Media Controls & MPRIS playbackSpeed', () {
    test('MPRIS exposes Rate, MinimumRate, MaximumRate, reflects Rate changes, and handles setProperty(Rate)', () async {
      double? receivedRate;
      final service = LinuxMprisService(
        handlers: MprisCommandHandlers(
          onPlay: () async {},
          onPause: () async {},
          onPlayPause: () async {},
          onStop: () async {},
          onNext: () async {},
          onPrevious: () async {},
          onSeekBy: (_) async {},
          onSetPosition: (_) async {},
          onSetVolume: (_) async {},
          onSetRate: (rate) async => receivedRate = rate,
          onSetShuffle: (_) async {},
          onSetLoopStatus: (_) async {},
        ),
      );
      addTearDown(service.dispose);

      final dbusObj = service.createDBusObjectForTesting();

      final initProps = await dbusObj.getAllProperties(
        LinuxMprisService.playerInterface,
      );
      expect(initProps, isA<DBusGetAllPropertiesResponse>());
      final propMap = (initProps as DBusGetAllPropertiesResponse)
          .returnValues
          .first
          .asStringVariantDict();
      expect((propMap['Rate'] as DBusDouble).value, 1.0);
      expect((propMap['MinimumRate'] as DBusDouble).value, 0.5);
      expect((propMap['MaximumRate'] as DBusDouble).value, 2.0);

      await service.updateSnapshot(
        const MprisPlayerSnapshot(
          track: Track(id: 'tr-1', title: 'Track', artist: 'Artist', duration: 120),
          playing: true,
          position: Duration(seconds: 10),
          duration: Duration(seconds: 120),
          playbackSpeed: 1.5,
        ),
      );
      final updatedRateResp = await dbusObj.getProperty(
        LinuxMprisService.playerInterface,
        'Rate',
      );
      expect(updatedRateResp, isA<DBusGetPropertyResponse>());
      expect(
        ((updatedRateResp as DBusGetPropertyResponse).returnValues.first
                as DBusVariant)
            .value,
        const DBusDouble(1.5),
      );

      final rateResp = await dbusObj.setProperty(
        LinuxMprisService.playerInterface,
        'Rate',
        const DBusDouble(1.75),
      );
      expect(rateResp, isA<DBusMethodSuccessResponse>());
      expect(receivedRate, closeTo(1.75, 1e-6));

      final clampedResp = await dbusObj.setProperty(
        LinuxMprisService.playerInterface,
        'Rate',
        const DBusDouble(4.0),
      );
      expect(clampedResp, isA<DBusMethodSuccessResponse>());
      expect(receivedRate, 2.0);
    });

    test('ChannelDesktopMediaControls forwards playbackSpeed in updateMetadata', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel(ChannelDesktopMediaControls.channelName);
      final recorded = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recorded.add(call);
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final controls = ChannelDesktopMediaControls(
        isSupportedOverride: true,
        handlers: MprisCommandHandlers(
          onPlay: () async {},
          onPause: () async {},
          onPlayPause: () async {},
          onStop: () async {},
          onNext: () async {},
          onPrevious: () async {},
          onSeekBy: (_) async {},
          onSetPosition: (_) async {},
          onSetVolume: (_) async {},
          onSetShuffle: (_) async {},
          onSetLoopStatus: (_) async {},
        ),
      );
      addTearDown(controls.dispose);
      await controls.start();

      await controls.updateSnapshot(
        const MprisPlayerSnapshot(
          track: Track(id: 'tr-1', title: 'Track', artist: 'Artist', duration: 120),
          playing: true,
          position: Duration(seconds: 12),
          duration: Duration(seconds: 120),
          playbackSpeed: 1.25,
        ),
      );

      final call = recorded.lastWhere((c) => c.method == 'updateMetadata');
      final args = Map<Object?, Object?>.from(call.arguments as Map);
      expect(args['playbackSpeed'], 1.25);
    });
  });
}

class _FakeDiscordTransport implements DiscordIpcTransport {
  _FakeDiscordTransport({
    required this.stream,
    required this.onWrite,
    required this.onClose,
  });

  @override
  final Stream<Uint8List> stream;
  final void Function(Uint8List bytes) onWrite;
  final Future<void> Function() onClose;

  @override
  Future<void> write(Uint8List bytes) async {
    onWrite(bytes);
  }

  @override
  Future<void> close() => onClose();
}
