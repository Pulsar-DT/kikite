import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/airplay_route_picker.dart';
import 'package:kikite/features/player/cast_sheet.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../helpers/fake_player_service.dart';

class _StubCastBridge implements CastBridge {
  _StubCastBridge({this.supported = false});

  final bool supported;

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
  Future<void> startDiscovery({bool activeScan = false}) async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> connect(CastDeviceInfo device) async => false;

  @override
  Future<void> disconnect({bool stopCasting = true}) async {}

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

Future<void> _openCastSheetForPlatform(
  WidgetTester tester,
  TargetPlatform platform, {
  required bool castSupported,
  required Future<void> Function() verify,
}) async {
  debugDefaultTargetPlatformOverride = platform;
  final db = AppDatabase(NativeDatabase.memory());
  final fakePlayer = FakePlayerService();
  final bridge = _StubCastBridge(supported: castSupported);

  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          castBridgeProvider.overrideWithValue(bridge),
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

    await verify();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  } finally {
    debugDefaultTargetPlatformOverride = null;
    await tester.runAsync(bridge.dispose);
    await tester.runAsync(fakePlayer.dispose);
    await tester.runAsync(db.close);
  }
}

void main() {
  group('isAirPlaySupported', () {
    test('returns true on iOS and macOS when not web', () {
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.iOS,
          isWebOverride: false,
        ),
        isTrue,
      );
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.macOS,
          isWebOverride: false,
        ),
        isTrue,
      );
    });

    test('returns false on Android, Linux, Windows, and Web', () {
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.android,
          isWebOverride: false,
        ),
        isFalse,
      );
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.linux,
          isWebOverride: false,
        ),
        isFalse,
      );
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.windows,
          isWebOverride: false,
        ),
        isFalse,
      );
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.iOS,
          isWebOverride: true,
        ),
        isFalse,
      );
      expect(
        isAirPlaySupported(
          platformOverride: TargetPlatform.macOS,
          isWebOverride: true,
        ),
        isFalse,
      );
    });
  });

  group('CastSheet AirPlay section', () {
    testWidgets('shows AirPlay row with iOS subtitle on TargetPlatform.iOS', (
      tester,
    ) async {
      await _openCastSheetForPlatform(
        tester,
        TargetPlatform.iOS,
        castSupported: true,
        verify: () async {
          expect(find.text('AirPlay'), findsOneWidget);
          expect(
            find.text('Stream to AirPlay speakers & Apple TV'),
            findsOneWidget,
          );
          expect(find.byType(AirPlayRoutePicker), findsOneWidget);
        },
      );
    });

    testWidgets(
      'shows AirPlay row with macOS subtitle on TargetPlatform.macOS',
      (tester) async {
        await _openCastSheetForPlatform(
          tester,
          TargetPlatform.macOS,
          castSupported: false,
          verify: () async {
            expect(find.text('AirPlay'), findsOneWidget);
            expect(
              find.text(
                'Switches macOS system audio output (requires Auto output)',
              ),
              findsOneWidget,
            );
            expect(find.byType(AirPlayRoutePicker), findsOneWidget);
          },
        );
      },
    );

    testWidgets('hides AirPlay row on TargetPlatform.android', (tester) async {
      await _openCastSheetForPlatform(
        tester,
        TargetPlatform.android,
        castSupported: true,
        verify: () async {
          expect(find.text('AirPlay'), findsNothing);
          expect(find.byType(AirPlayRoutePicker), findsNothing);
        },
      );
    });

    testWidgets('hides AirPlay row on TargetPlatform.linux', (tester) async {
      await _openCastSheetForPlatform(
        tester,
        TargetPlatform.linux,
        castSupported: false,
        verify: () async {
          expect(find.text('AirPlay'), findsNothing);
          expect(find.byType(AirPlayRoutePicker), findsNothing);
        },
      );
    });
  });
}
