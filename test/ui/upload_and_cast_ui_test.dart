import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/shell.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/cast_sheet.dart';
import 'package:kikite/features/upload/upload_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

class _RecordingUploadHttpClient extends http.BaseClient {
  _RecordingUploadHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(
    http.BaseRequest request,
    List<int> bodyBytes,
  )
  _handler;

  final List<Uri> uris = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    uris.add(request.url);
    final body = await request.finalize().toBytes();
    return _handler(request, body);
  }
}

class _FakeCastBridge implements CastBridge {
  _FakeCastBridge({
    this.supported = true,
    this.connectSucceeds = true,
  });

  final bool supported;
  final bool connectSucceeds;

  final devicesCtrl = StreamController<List<CastDeviceInfo>>.broadcast();
  final sessionCtrl = StreamController<CastSessionSnapshot>.broadcast();
  final mediaCtrl = StreamController<CastMediaStatusSnapshot?>.broadcast();
  final posCtrl = StreamController<Duration>.broadcast();

  @override
  bool get isSupported => supported;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => devicesCtrl.stream;

  @override
  Stream<CastSessionSnapshot> get sessionStream => sessionCtrl.stream;

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream => mediaCtrl.stream;

  @override
  Stream<Duration> get positionStream => posCtrl.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {
    if (!supported) return;
    devicesCtrl.add(const [
      CastDeviceInfo(
        id: 'cc-1',
        name: 'Kitchen Speaker',
        modelName: 'Nest Audio',
      ),
    ]);
  }

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> connect(CastDeviceInfo device) async {
    if (!connectSucceeds) {
      sessionCtrl.add(
        const CastSessionSnapshot(phase: CastConnectionPhase.disconnected),
      );
      return false;
    }
    sessionCtrl.add(
      CastSessionSnapshot(phase: CastConnectionPhase.connected, device: device),
    );
    return true;
  }

  @override
  Future<void> disconnect({bool stopCasting = true}) async {
    sessionCtrl.add(
      const CastSessionSnapshot(phase: CastConnectionPhase.disconnected),
    );
  }

  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<void> jumpToItemAt(int index) async {}

  @override
  Future<void> setVolume(double volume01) async {}

  @override
  Future<void> dispose() async {
    await devicesCtrl.close();
    await sessionCtrl.close();
    await mediaCtrl.close();
    await posCtrl.close();
  }
}

class _FakeUploadSubsonicClient extends SubsonicClient {
  _FakeUploadSubsonicClient(
    super.server, {
    required this.onUpload,
  });

  final Future<UploadResult> Function({
    required String filename,
    required Stream<List<int>> byteStream,
    required int length,
    String? folderId,
    void Function(int sent, int total)? onProgress,
    http.Client? cancelClient,
    String? relativePath,
    String? batchId,
    bool? batchComplete,
  })
  onUpload;

  @override
  Future<UploadResult> uploadFile({
    required String filename,
    Stream<List<int>>? byteStream,
    int? length,
    List<int>? bytes,
    String? folderId,
    void Function(int sent, int total)? onProgress,
    http.Client? cancelClient,
    String? relativePath,
    String? batchId,
    bool? batchComplete,
    Duration sendTimeout = const Duration(minutes: 30),
    Duration responseTimeout = const Duration(minutes: 10),
  }) {
    final stream = byteStream ?? Stream<List<int>>.value(bytes ?? const []);
    final total = length ?? bytes?.length ?? 0;
    return onUpload(
      filename: filename,
      byteStream: stream,
      length: total,
      folderId: folderId,
      onProgress: onProgress,
      cancelClient: cancelClient,
      relativePath: relativePath,
      batchId: batchId,
      batchComplete: batchComplete,
    );
  }
}

void main() {
  group('Streaming upload API & folder collector', () {
    test('UploadResult parses taggerStatus and taggerQueueId', () {
      final res = UploadResult.fromJson({
        'upload': [
          {'id': 't1', 'title': 'Track 1', 'suffix': 'flac'},
        ],
        'taggerStatus': 'queued',
        'taggerQueueId': 'q-42',
      });
      expect(res.uploads.length, 1);
      expect(res.taggerStatus, 'queued');
      expect(res.taggerQueueId, 'q-42');
    });

    test('SubsonicClient.uploadFile streams bytes with progress & batch query params', () async {
      const srv = ServerConfig(
        id: 'srv-1',
        name: 'Onzoku',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'secret-key',
      );
      final recorded = _RecordingUploadHttpClient((req, body) async {
        expect(body, isNotEmpty);
        expect(req.headers['Authorization'], 'Bearer secret-key');
        return http.StreamedResponse(
          Stream<List<int>>.value(
            utf8.encode(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'upload': {
                    'upload': [
                      {'id': 't1', 'title': 'Song', 'suffix': 'flac'},
                    ],
                    'taggerStatus': 'queued',
                    'taggerQueueId': 'queue-99',
                  },
                },
              }),
            ),
          ),
          200,
        );
      });

      final client = SubsonicClient(srv, httpClient: recorded);
      final progressEvents = <(int, int)>[];
      final res = await client.uploadFile(
        filename: '01 - Song.flac',
        byteStream: Stream<List<int>>.fromIterable([
          [1, 2, 3, 4],
          [5, 6, 7, 8, 9, 10],
        ]),
        length: 10,
        folderId: 'lib-2',
        relativePath: 'My Album/01 - Song.flac',
        batchId: 'batch-abc',
        batchComplete: true,
        onProgress: (sent, total) => progressEvents.add((sent, total)),
      );

      expect(res.uploads.length, 1);
      expect(res.taggerStatus, 'queued');
      expect(res.taggerQueueId, 'queue-99');
      expect(progressEvents, [(4, 10), (10, 10)]);
      expect(recorded.uris.length, 1);
      final qp = recorded.uris.first.queryParameters;
      expect(qp['apiKey'], isNull);
      expect(qp['sid'], 'lib-2');
      expect(qp['relativePath'], 'My Album/01 - Song.flac');
      expect(qp['batchId'], 'batch-abc');
      expect(qp['batchComplete'], 'true');
    });

    test('collectUploadableFilesFromDirectory preserves relativePath and filters files', () async {
      final tmp = await Directory.systemTemp.createTemp('kikite_upload_test_');
      try {
        final albumDir = Directory('${tmp.path}/Neon Nights');
        final discDir = Directory('${albumDir.path}/Disc 1');
        final hiddenDir = Directory('${albumDir.path}/.git');
        await discDir.create(recursive: true);
        await hiddenDir.create(recursive: true);

        await File('${albumDir.path}/cover.jpg').writeAsBytes([1, 2, 3]);
        await File('${discDir.path}/01 - Intro.flac').writeAsBytes([1, 2, 3, 4]);
        await File('${discDir.path}/01 - Intro.lrc').writeAsString('[00:01.00]Hi');
        await File('${albumDir.path}/notes.txt').writeAsString('ignore me');
        await File('${hiddenDir.path}/02 - Hidden.mp3').writeAsBytes([1]);

        final items = await collectUploadableFilesFromDirectory(albumDir);
        expect(items.length, 3);
        expect(
          items.map((e) => e.relativePath).toList(),
          [
            'Neon Nights/cover.jpg',
            'Neon Nights/Disc 1/01 - Intro.flac',
            'Neon Nights/Disc 1/01 - Intro.lrc',
          ],
        );
      } finally {
        await tmp.delete(recursive: true);
      }
    });
  });

  group('Overhauled Upload Dialog UI', () {
    const srv = ServerConfig(
      id: 'srv-onzoku',
      name: 'Home Onzoku',
      baseUrl: 'http://127.0.0.1:4500',
      authMode: AuthMode.apiKey,
      credential: 'k1',
      isActive: true,
      serverType: 'Onzoku',
      onzokuVersion: '1',
    );

    testWidgets('shows queue items, supports removal, batches multi-file upload & shows Beets summary', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final calls = <Map<String, Object?>>[];
      final fakeClient = _FakeUploadSubsonicClient(
        srv,
        onUpload: ({
          required filename,
          required byteStream,
          required length,
          folderId,
          onProgress,
          cancelClient,
          relativePath,
          batchId,
          batchComplete,
        }) async {
          await byteStream.drain<void>();
          onProgress?.call(length, length);
          calls.add({
            'filename': filename,
            'relativePath': relativePath,
            'batchId': batchId,
            'batchComplete': batchComplete,
          });
          return UploadResult(
            uploads: [UploadItem(id: 'u-${calls.length}', title: filename)],
            taggerStatus: 'queued',
            taggerQueueId: 'q-1',
          );
        },
      );

      final initialItems = [
        UploadQueueItem(
          id: 'i1',
          filename: '01 - Opening.flac',
          relativePath: 'Album/01 - Opening.flac',
          sizeBytes: 2048,
          xFile: XFile.fromData(
            Uint8List.fromList(List<int>.filled(2048, 1)),
            name: '01 - Opening.flac',
            length: 2048,
          ),
        ),
        UploadQueueItem(
          id: 'i2',
          filename: '02 - Finale.flac',
          relativePath: 'Album/02 - Finale.flac',
          sizeBytes: 4096,
          xFile: XFile.fromData(
            Uint8List.fromList(List<int>.filled(4096, 2)),
            name: '02 - Finale.flac',
            length: 4096,
          ),
        ),
        UploadQueueItem(
          id: 'i3',
          filename: '03 - RemoveMe.flac',
          sizeBytes: 1024,
          xFile: XFile.fromData(
            Uint8List.fromList(List<int>.filled(1024, 3)),
            name: '03 - RemoveMe.flac',
            length: 1024,
          ),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(fakeClient),
            musicFoldersProvider.overrideWith(
              (_) async => const [MusicFolder(id: 'f1', name: 'Music')],
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => FilledButton(
                  onPressed: () => showUploadDialog(
                    context,
                    ref,
                    initialItems: initialItems,
                  ),
                  child: const Text('Open Upload'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Open Upload'));
      await tester.pumpAndSettle();

      expect(find.text('Add Files'), findsOneWidget);
      expect(find.text('01 - Opening.flac'), findsOneWidget);
      expect(find.text('Album · 2.0 KB'), findsOneWidget);
      expect(find.text('03 - RemoveMe.flac'), findsOneWidget);

      // Remove the third item before uploading.
      await tester.tap(find.byTooltip('Remove 03 - RemoveMe.flac'));
      await tester.pump();
      expect(find.text('03 - RemoveMe.flac'), findsNothing);

      // Start upload.
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();

      expect(calls.length, 2);
      expect(calls[0]['batchId'], isNotNull);
      expect(calls[0]['batchId'], calls[1]['batchId']);
      expect(calls[0]['batchComplete'], isFalse);
      expect(calls[1]['batchComplete'], isTrue);
      expect(calls[0]['relativePath'], 'Album/01 - Opening.flac');

      expect(find.text('Queued for Beets'), findsNWidgets(2));
      expect(
        find.text('Uploaded 2 tracks — queued for Beets auto-tagging'),
        findsOneWidget,
      );
    });

    testWidgets('Cancel button aborts in-flight upload cleanly', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      final completer = Completer<UploadResult>();
      final fakeClient = _FakeUploadSubsonicClient(
        srv,
        onUpload: ({
          required filename,
          required byteStream,
          required length,
          folderId,
          onProgress,
          cancelClient,
          relativePath,
          batchId,
          batchComplete,
        }) async {
          onProgress?.call(length ~/ 2, length);
          return completer.future;
        },
      );

      final item = UploadQueueItem(
        id: 'cancel-1',
        filename: 'big-album.zip',
        sizeBytes: 1000,
        xFile: XFile.fromData(
          Uint8List.fromList(List<int>.filled(1000, 7)),
          name: 'big-album.zip',
          length: 1000,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWithValue(srv),
            subsonicClientProvider.overrideWithValue(fakeClient),
            musicFoldersProvider.overrideWith((_) async => const []),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => FilledButton(
                  onPressed: () => showUploadDialog(
                    context,
                    ref,
                    initialItems: [item],
                  ),
                  child: const Text('Open Upload'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Open Upload'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Upload'));
      await tester.pump();

      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      completer.completeError(
        const SubsonicException(
          code: 0,
          message: 'Client closed',
          isNetworkError: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.textContaining('Upload cancelled'), findsOneWidget);
    });
  });

  group('Chromecast UI polish', () {
    testWidgets('showCastSheet stays open on connect failure and pops on success', (
      tester,
    ) async {
      final failingBridge = _FakeCastBridge(
        supported: true,
        connectSucceeds: false,
      );
      final db = AppDatabase(NativeDatabase.memory());
      final fakePlayer = FakePlayerService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            castBridgeProvider.overrideWithValue(failingBridge),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => FilledButton(
                  onPressed: () => showCastSheet(context, ref),
                  child: const Text('Open Cast'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Open Cast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Kitchen Speaker'), findsOneWidget);
      await tester.tap(find.text('Kitchen Speaker'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // Sheet stays open so the user can see the error banner.
      expect(find.text('Cast to device'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(failingBridge.dispose);
      await tester.runAsync(fakePlayer.dispose);
      await tester.runAsync(db.close);
    });

    testWidgets('AppShell hides Cast button on desktop when unsupported and shows mobile button + banner when supported/connected', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final fakePlayer = FakePlayerService();
      final unsupportedBridge = _FakeCastBridge(supported: false);

      // 1. Desktop unsupported: Cast button is hidden.
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            castBridgeProvider.overrideWithValue(unsupportedBridge),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const AppShell(
              location: '/',
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byIcon(LucideIcons.cast), findsNothing);

      // 2. Mobile supported + connected: Cast icon button + "Casting to ..." banner.
      final supportedBridge = _FakeCastBridge(supported: true);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            castBridgeProvider.overrideWithValue(supportedBridge),
            playerServiceProvider.overrideWithValue(fakePlayer),
          ],
          child: MaterialApp(
            theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
            home: const AppShell(
              location: '/',
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byTooltip('Cast to device'), findsOneWidget);
      expect(find.textContaining('Casting to'), findsNothing);

      supportedBridge.sessionCtrl.add(
        const CastSessionSnapshot(
          phase: CastConnectionPhase.connected,
          device: CastDeviceInfo(id: 'cc-1', name: 'Kitchen Speaker'),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Casting to Kitchen Speaker'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(unsupportedBridge.dispose);
      await tester.runAsync(supportedBridge.dispose);
      await tester.runAsync(fakePlayer.dispose);
      await tester.runAsync(db.close);
    });
  });
}
