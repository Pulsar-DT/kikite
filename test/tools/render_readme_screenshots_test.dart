import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/app/shell.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/local_library/local_library_client.dart';
import 'package:kikite/core/mix/mix_engine.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/persistence/secure_credential_store.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';
import 'package:kikite/core/tagger/musicbrainz_oauth_service.dart';
import 'package:kikite/core/tagger/musicbrainz_tagger_listener.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/detail/detail_screens.dart';
import 'package:kikite/features/home/home_screen.dart';
import 'package:kikite/features/lyrics/lrclib_publisher.dart';
import 'package:kikite/features/lyrics/lyrics_editor_screen.dart';
import 'package:kikite/features/player/expanded_player_screen.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/sessions/sessions_sheet.dart';
import 'package:kikite/features/settings/sections/local_library_settings_section.dart';
import 'package:kikite/features/settings/sections/playback_settings_section.dart';
import 'package:kikite/features/settings/sections/tagging_settings_section.dart';
import 'package:kikite/features/settings/settings_widgets.dart';
import 'package:kikite/features/tv/tv_now_playing_screen.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

const bool _kRenderReadmeScreenshots = bool.fromEnvironment(
  'RENDER_README_SCREENSHOTS',
);

// ---------------------------------------------------------------------------
// Static Notifiers & Fake Services
// ---------------------------------------------------------------------------

class _StaticPlaybackNotifier extends PlaybackNotifier {
  _StaticPlaybackNotifier(this._state);
  final PlaybackState _state;

  @override
  PlaybackState build() => _state;
}

class _StaticDownloadsNotifier extends DownloadsNotifier {
  _StaticDownloadsNotifier(this._state);
  final DownloadsState _state;

  @override
  DownloadsState build() => _state;
}

class _StaticSettingsNotifier extends SettingsNotifier {
  _StaticSettingsNotifier(this._state);
  final SettingsState _state;

  @override
  SettingsState build() => _state;
}

class _StaticServersNotifier extends ServersNotifier {
  _StaticServersNotifier(this._state);
  final ServersState _state;

  @override
  ServersState build() => _state;
}

class _StaticHomeFeedNotifier extends HomeFeedNotifier {
  _StaticHomeFeedNotifier(this._data);
  final HomeFeedData _data;

  @override
  Future<HomeFeedData> build() async => _data;

  @override
  Future<void> refresh() async {}
}

class _StaticQuickPicksNotifier extends QuickPicksNotifier {
  _StaticQuickPicksNotifier(this._picks);
  final List<QuickPick> _picks;

  @override
  Future<List<QuickPick>> build() async => _picks;

  @override
  Future<void> refresh() async {}
}

class _StaticPlaylistsNotifier extends PlaylistsNotifier {
  _StaticPlaylistsNotifier(this._playlists);
  final List<Playlist> _playlists;

  @override
  Future<List<Playlist>> build() async => _playlists;

  @override
  Future<void> refresh() async {}
}

class _StaticSharedSessionNotifier extends SharedSessionNotifier {
  _StaticSharedSessionNotifier(this._state);
  final SharedSessionState _state;

  @override
  SharedSessionState build() => _state;
}

class _StaticWorkspaceLayoutNotifier extends WorkspaceLayoutNotifier {
  _StaticWorkspaceLayoutNotifier(this._state);
  final WorkspaceLayoutState _state;

  @override
  WorkspaceLayoutState build() => _state;
}

class _StaticLocalLibraryIndexNotifier extends LocalLibraryIndexNotifier {
  _StaticLocalLibraryIndexNotifier(this._index);
  final LocalLibraryIndex _index;

  @override
  LocalLibraryIndex build() => _index;

  @override
  Future<void> reload() async {}
}

class _StubSharedSessionController extends SharedSessionController {
  _StubSharedSessionController(this._initialState)
    : super(
        getClient: () => null,
        getServer: () => _kServer,
        isOnline: () => true,
        getAudioOutputs: () => const [],
        getActiveOutputId: () => '',
        deviceId: _initialState.deviceId,
        deviceName: _initialState.deviceName,
      );

  final SharedSessionState _initialState;

  @override
  SharedSessionState get state => _initialState;

  @override
  Future<List<SharedSession>> refreshSessions() async =>
      _initialState.availableSessions;
}

class _StubMusicBrainzTaggerListener implements MusicBrainzTaggerListener {
  final StreamController<MusicBrainzTaggerEvent> _eventsCtrl =
      StreamController<MusicBrainzTaggerEvent>.broadcast();
  final StreamController<MusicBrainzOAuthRedirect> _oauthCtrl =
      StreamController<MusicBrainzOAuthRedirect>.broadcast();

  bool _running = false;
  int? _boundPort;

  @override
  bool get isRunning => _running;

  @override
  int? get boundPort => _boundPort;

  @override
  Stream<MusicBrainzTaggerEvent> get events => _eventsCtrl.stream;

  @override
  Stream<MusicBrainzOAuthRedirect> get oauthRedirects => _oauthCtrl.stream;

  @override
  Future<int> start({int port = MusicBrainzTaggerListener.defaultPort}) async {
    _running = true;
    _boundPort = port;
    return port;
  }

  @override
  Future<void> stop() async {
    _running = false;
    _boundPort = null;
  }

  @override
  Uri? registerOneShotSeedPost(
    Map<String, String> fields, {
    String path = '/release/add',
    int? taggerPort,
  }) => null;

  @override
  Future<void> dispose() async {
    _running = false;
    await _eventsCtrl.close();
    await _oauthCtrl.close();
  }
}

class _FakeSubsonicClient extends SubsonicClient {
  _FakeSubsonicClient(
    super.server, {
    required this.rawLyrics,
    required this.taggerStatus,
    required this.taggerQueue,
  });

  final OnzokuRawLyrics rawLyrics;
  final TaggerStatus taggerStatus;
  final List<TaggerQueueItem> taggerQueue;

  @override
  Future<OnzokuRawLyrics> getOnzokuRawLyrics(String trackId) async =>
      rawLyrics;

  @override
  Future<TaggerStatus> getTaggerStatus() async => taggerStatus;

  @override
  Future<List<TaggerQueueItem>> getTaggerQueue() async => taggerQueue;

  @override
  Future<List<MusicFolder>> getMusicFolders() async => const [
    MusicFolder(id: '1', name: 'Lossless Library'),
    MusicFolder(id: '2', name: 'Incoming Uploads'),
  ];
}

// ---------------------------------------------------------------------------
// Font Loading & Procedural Album Art + Material Color Utilities Palette
// ---------------------------------------------------------------------------

Future<void> _loadRealFonts() async {
  try {
    final manifestJson = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestJson) as List<dynamic>;
    for (final entry in manifest) {
      if (entry is! Map<String, dynamic>) continue;
      final family = entry['family'] as String?;
      final fonts = entry['fonts'] as List<dynamic>?;
      if (family == null || fonts == null || fonts.isEmpty) continue;
      final loader = FontLoader(family);
      var added = 0;
      for (final font in fonts) {
        if (font is! Map<String, dynamic>) continue;
        final asset = font['asset'] as String?;
        if (asset == null || asset.isEmpty) continue;
        try {
          final data = await rootBundle.load(asset);
          loader.addFont(Future<ByteData>.value(data));
          added++;
        } catch (_) {}
      }
      if (added > 0) {
        await loader.load();
      }
    }
  } catch (_) {}

  final regularFile = File('assets/fonts/InterVariable.ttf');
  final italicFile = File('assets/fonts/InterVariable-Italic.ttf');
  if (regularFile.existsSync()) {
    final regularBytes = await regularFile.readAsBytes();
    final italicBytes = italicFile.existsSync()
        ? await italicFile.readAsBytes()
        : null;

    for (final family in const [
      'Inter',
      'Roboto',
      'FlutterTest',
      'Ahem',
      'sans-serif',
      'monospace',
      'RobotoMono',
      'JetBrains Mono',
      'Courier',
    ]) {
      final loader = FontLoader(family);
      loader.addFont(
        Future<ByteData>.value(ByteData.sublistView(regularBytes)),
      );
      if (italicBytes != null) {
        loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(italicBytes)),
        );
      }
      await loader.load();
    }
  }
}

class _ArtPalette {
  const _ArtPalette(this.deep, this.mid, this.primary, this.accent, this.style);
  final Color deep;
  final Color mid;
  final Color primary;
  final Color accent;
  final int style; // 0 = horizon, 1 = orbital vinyl, 2 = bauhaus waves, 3 = prism
}

const _kArtPalettes = <_ArtPalette>[
  // 0: Synthwave Magenta / Amber (M83)
  _ArtPalette(
    Color(0xFF190C2E),
    Color(0xFF4F2B7A),
    Color(0xFFD9468F),
    Color(0xFFFFA94D),
    0,
  ),
  // 1: Teal / Deep Ocean (HOME - Odyssey)
  _ArtPalette(
    Color(0xFF071A24),
    Color(0xFF0E4D64),
    Color(0xFF14B8A6),
    Color(0xFF67E8F9),
    1,
  ),
  // 2: Crimson Outrun (Kavinsky)
  _ArtPalette(
    Color(0xFF160812),
    Color(0xFF6B102E),
    Color(0xFFE11D48),
    Color(0xFFFB7185),
    3,
  ),
  // 3: Cobalt Indigo (Daft Punk / Electronic)
  _ArtPalette(
    Color(0xFF09122B),
    Color(0xFF1E3A8A),
    Color(0xFF3B82F6),
    Color(0xFF93C5FD),
    2,
  ),
  // 4: Warm Analog Sunset (The Midnight)
  _ArtPalette(
    Color(0xFF1F110B),
    Color(0xFF7C2D12),
    Color(0xFFF97316),
    Color(0xFFFDE047),
    0,
  ),
  // 5: Emerald Botanical (Tycho)
  _ArtPalette(
    Color(0xFF061B15),
    Color(0xFF065F46),
    Color(0xFF10B981),
    Color(0xFFA7F3D0),
    2,
  ),
  // 6: Violet Nebula (Boards of Canada)
  _ArtPalette(
    Color(0xFF120826),
    Color(0xFF4C1D95),
    Color(0xFFA855F7),
    Color(0xFFF0ABFC),
    1,
  ),
  // 7: Rose Gold / Sakura (Nujabes)
  _ArtPalette(
    Color(0xFF23101B),
    Color(0xFF831843),
    Color(0xFFF472B6),
    Color(0xFFFBCFE8),
    3,
  ),
  // 8: Slate Gold / Jazz
  _ArtPalette(
    Color(0xFF141311),
    Color(0xFF44403C),
    Color(0xFFD97706),
    Color(0xFFFDE68A),
    1,
  ),
  // 9: Arctic Cyan
  _ArtPalette(
    Color(0xFF0B192C),
    Color(0xFF1E40AF),
    Color(0xFF06B6D4),
    Color(0xFFE0F2FE),
    0,
  ),
];

Future<ui.Image> _renderDistinctCoverImage(
  int index, {
  int pixelSize = 512,
}) async {
  final size = pixelSize.toDouble();
  final scale = size / 512.0;
  final pal = _kArtPalettes[index % _kArtPalettes.length];
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, size));
  canvas.scale(scale, scale);

  const s = 512.0;

  // Base gradient
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, s, s),
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(s, s),
        [pal.deep, pal.mid, pal.primary],
        const [0.0, 0.55, 1.0],
      ),
  );

  final rng = math.Random(101 + index * 37);

  if (pal.style == 0) {
    // Horizon sun + mountains
    const sunCenter = Offset(s * 0.5, s * 0.42);
    canvas.drawCircle(
      sunCenter,
      s * 0.46,
      Paint()
        ..shader = ui.Gradient.radial(
          sunCenter,
          s * 0.46,
          [pal.accent.withValues(alpha: 0.7), Colors.transparent],
        ),
    );
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.14);
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(sunCenter, 72 + i * 44.0, ringPaint);
    }
    canvas.drawCircle(
      sunCenter,
      94,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(sunCenter.dx, sunCenter.dy - 94),
          Offset(sunCenter.dx, sunCenter.dy + 94),
          [const Color(0xFFFFF8DC), pal.accent, pal.primary],
          const [0.0, 0.5, 1.0],
        ),
    );
    final mountain = Path()
      ..moveTo(0, s)
      ..lineTo(0, s * 0.74)
      ..lineTo(s * 0.22, s * 0.58)
      ..lineTo(s * 0.46, s * 0.72)
      ..lineTo(s * 0.72, s * 0.55)
      ..lineTo(s, s * 0.70)
      ..lineTo(s, s)
      ..close();
    canvas.drawPath(mountain, Paint()..color = pal.deep.withValues(alpha: 0.88));
  } else if (pal.style == 1) {
    // Minimalist vinyl + orbital arcs
    const center = Offset(s * 0.5, s * 0.5);
    canvas.drawCircle(
      center,
      s * 0.44,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          s * 0.44,
          [pal.accent.withValues(alpha: 0.5), Colors.transparent],
        ),
    );
    canvas.drawCircle(
      center,
      168,
      Paint()..color = pal.deep.withValues(alpha: 0.86),
    );
    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: 0.14);
    for (var r = 64.0; r <= 156.0; r += 16.0) {
      canvas.drawCircle(center, r, groovePaint);
    }
    canvas.drawCircle(
      center,
      54,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(200, 200),
          const Offset(312, 312),
          [pal.accent, pal.primary],
        ),
    );
    canvas.drawCircle(center, 12, Paint()..color = pal.deep);
  } else if (pal.style == 2) {
    // Bauhaus layered waves + circles
    for (var layer = 0; layer < 4; layer++) {
      final yBase = s * (0.32 + layer * 0.17);
      final wave = Path()..moveTo(0, s);
      wave.lineTo(0, yBase);
      wave.quadraticBezierTo(
        s * 0.28,
        yBase - 60 + layer * 14,
        s * 0.52,
        yBase + 10,
      );
      wave.quadraticBezierTo(
        s * 0.78,
        yBase + 70 - layer * 12,
        s,
        yBase - 20,
      );
      wave.lineTo(s, s);
      wave.close();
      final c = Color.lerp(pal.accent, pal.deep, layer / 3.2)!;
      canvas.drawPath(wave, Paint()..color = c.withValues(alpha: 0.72));
    }
    canvas.drawCircle(
      const Offset(s * 0.72, s * 0.24),
      56,
      Paint()..color = pal.accent.withValues(alpha: 0.9),
    );
  } else {
    // Diagonal prism / neon shards
    for (var i = 0; i < 5; i++) {
      final offset = i * 68.0;
      final shard = Path()
        ..moveTo(offset - 80, 0)
        ..lineTo(offset + 40, 0)
        ..lineTo(offset + 240, s)
        ..lineTo(offset + 120, s)
        ..close();
      canvas.drawPath(
        shard,
        Paint()
          ..color = (i.isEven ? pal.accent : pal.primary)
              .withValues(alpha: 0.22 + i * 0.06),
      );
    }
    final tri = Path()
      ..moveTo(s * 0.5, s * 0.18)
      ..lineTo(s * 0.80, s * 0.76)
      ..lineTo(s * 0.20, s * 0.76)
      ..close();
    canvas.drawPath(
      tri,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withValues(alpha: 0.75),
    );
  }

  // Subtle stars / grain
  final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
  for (var i = 0; i < 20; i++) {
    canvas.drawCircle(
      Offset(rng.nextDouble() * s, rng.nextDouble() * s * 0.55),
      1.0 + rng.nextDouble() * 1.8,
      starPaint,
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(pixelSize, pixelSize);
  picture.dispose();
  return image;
}

Future<Uint8List> _generateDistinctCoverPng(int index) async {
  final image = await _renderDistinctCoverImage(index);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Extracts an authentic Material Color Utilities (Wu + WSMeans + Score + HCT)
/// [AmbiencePalette] and pre-blurred 64×64 texture directly from cover art.
Future<AmbiencePalette> _extractAuthenticAmbiencePalette(
  int coverIndex, {
  ImageProvider<Object>? coverImageProvider,
}) async {
  const sampleSize = 64;
  final sampleImg = await _renderDistinctCoverImage(
    coverIndex,
    pixelSize: sampleSize,
  );
  final rawData = await sampleImg.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  sampleImg.dispose();
  final rgba = rawData!.buffer.asUint8List();
  final base = AmbienceExtractor.extractPaletteFromRgba(rgba);
  final blurredBytes = AmbienceExtractor.buildBlurredBackdropBytes(
    rgba,
    sampleSize,
    sampleSize,
  );
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    blurredBytes,
    sampleSize,
    sampleSize,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  final blurredImage = await completer.future;
  return AmbiencePalette(
    base.primary,
    base.secondary,
    seedColor: base.seedColor,
    blurredImage: blurredImage,
    coverImageProvider: coverImageProvider,
  );
}

/// Realistic 64-band musical spectrum curve (strong bass, sculpted mids,
/// tapering treble) for live visualizer bars.
List<double> _buildMusicalVisualizerBands() {
  return List<double>.generate(64, (i) {
    final t = i / 63.0;
    final bass = 0.88 * math.exp(-math.pow((t - 0.08) / 0.11, 2));
    final punch = 0.72 * math.exp(-math.pow((t - 0.24) / 0.12, 2));
    final mids = 0.58 * math.exp(-math.pow((t - 0.46) / 0.16, 2));
    final air = 0.34 * math.exp(-math.pow((t - 0.72) / 0.18, 2));
    final ripple = 0.08 * math.sin(i * 0.95) + 0.05 * math.cos(i * 1.7);
    return (bass + punch + mids + air + ripple).clamp(0.08, 0.96).toDouble();
  });
}

// ---------------------------------------------------------------------------
// Realistic Seed Data
// ---------------------------------------------------------------------------

const ServerConfig _kServer = ServerConfig(
  id: 'srv-onzoku',
  name: 'Onzoku Studio',
  baseUrl: 'https://music.onzoku.studio',
  authMode: AuthMode.apiKey,
  credential: 'preview-token',
  username: 'alex',
  isActive: true,
  isAdmin: true,
  serverType: 'onzoku',
  serverVersion: '1.16.1',
  onzokuVersion: '0.9.4',
  extensions: [
    OpenSubsonicExtension(name: 'onzoku', versions: [1]),
    OpenSubsonicExtension(name: 'songLyrics', versions: [1, 2]),
    OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
    OpenSubsonicExtension(name: 'federatedSessions', versions: [1]),
    OpenSubsonicExtension(name: 'sonicSimilarity', versions: [1]),
  ],
);

List<Track> _buildMockTracks() => const [
  Track(
    id: 'trk-1',
    title: 'Midnight City (Remastered)',
    artist: 'M83',
    displayArtist: 'M83 · Anthony Gonzalez',
    album: "Hurry Up, We're Dreaming",
    albumId: 'alb-1',
    artistId: 'art-1',
    coverArt: 'cov-1',
    duration: 243,
    track: 2,
    year: 2011,
    genre: 'Synthpop',
    bitRate: 1411,
    suffix: 'flac',
    size: 42891264,
    starred: '2026-01-15T20:30:00Z',
  ),
  Track(
    id: 'trk-2',
    title: 'Resonance',
    artist: 'HOME',
    displayArtist: 'HOME',
    album: 'Odyssey',
    albumId: 'alb-2',
    artistId: 'art-2',
    coverArt: 'cov-2',
    duration: 212,
    track: 6,
    year: 2014,
    genre: 'Synthwave',
    bitRate: 1411,
    suffix: 'flac',
    size: 36104920,
    starred: '2026-02-01T18:10:00Z',
  ),
  Track(
    id: 'trk-3',
    title: 'Nightcall',
    artist: 'Kavinsky',
    displayArtist: 'Kavinsky',
    album: 'OutRun',
    albumId: 'alb-3',
    artistId: 'art-3',
    coverArt: 'cov-3',
    duration: 258,
    track: 3,
    year: 2013,
    genre: 'Outrun',
    bitRate: 1411,
    suffix: 'flac',
    size: 44019288,
  ),
  Track(
    id: 'trk-4',
    title: 'Veridis Quo',
    artist: 'Daft Punk',
    displayArtist: 'Daft Punk',
    album: 'Discovery',
    albumId: 'alb-4',
    artistId: 'art-4',
    coverArt: 'cov-4',
    duration: 345,
    track: 11,
    year: 2001,
    genre: 'Electronic',
    bitRate: 1411,
    suffix: 'flac',
    size: 56201820,
    starred: '2026-01-22T09:15:00Z',
  ),
  Track(
    id: 'trk-5',
    title: 'Sunset',
    artist: 'The Midnight',
    displayArtist: 'The Midnight',
    album: 'Endless Summer',
    albumId: 'alb-5',
    artistId: 'art-5',
    coverArt: 'cov-5',
    duration: 276,
    track: 2,
    year: 2016,
    genre: 'Synthwave',
    bitRate: 1411,
    suffix: 'flac',
    size: 47001920,
  ),
  Track(
    id: 'trk-6',
    title: 'Awake',
    artist: 'Tycho',
    displayArtist: 'Tycho',
    album: 'Awake',
    albumId: 'alb-6',
    artistId: 'art-6',
    coverArt: 'cov-6',
    duration: 284,
    track: 1,
    year: 2014,
    genre: 'Ambient',
    bitRate: 2116,
    suffix: 'flac',
    size: 62100400,
  ),
  Track(
    id: 'trk-7',
    title: 'Roygbiv',
    artist: 'Boards of Canada',
    displayArtist: 'Boards of Canada',
    album: 'Music Has the Right to Children',
    albumId: 'alb-7',
    artistId: 'art-7',
    coverArt: 'cov-7',
    duration: 151,
    track: 6,
    year: 1998,
    genre: 'IDM',
    bitRate: 1411,
    suffix: 'flac',
    size: 25104200,
  ),
  Track(
    id: 'trk-8',
    title: 'Aruarian Dance',
    artist: 'Nujabes',
    displayArtist: 'Nujabes',
    album: 'Modal Soul',
    albumId: 'alb-8',
    artistId: 'art-8',
    coverArt: 'cov-8',
    duration: 250,
    track: 4,
    year: 2005,
    genre: 'Lo-Fi Hip Hop',
    bitRate: 1411,
    suffix: 'flac',
    size: 41200800,
  ),
  Track(
    id: 'trk-9',
    title: 'So What',
    artist: 'Miles Davis',
    displayArtist: 'Miles Davis',
    album: 'Kind of Blue',
    albumId: 'alb-9',
    artistId: 'art-9',
    coverArt: 'cov-9',
    duration: 562,
    track: 1,
    year: 1959,
    genre: 'Jazz',
    bitRate: 2822,
    suffix: 'flac',
    size: 112400100,
  ),
  Track(
    id: 'trk-10',
    title: 'Intro',
    artist: 'M83',
    displayArtist: 'M83 · Zola Jesus',
    album: "Hurry Up, We're Dreaming",
    albumId: 'alb-1',
    artistId: 'art-1',
    coverArt: 'cov-1',
    duration: 322,
    track: 1,
    year: 2011,
    genre: 'Synthpop',
    bitRate: 1411,
    suffix: 'flac',
    size: 51891264,
  ),
  Track(
    id: 'trk-11',
    title: 'Reunion',
    artist: 'M83',
    displayArtist: 'M83',
    album: "Hurry Up, We're Dreaming",
    albumId: 'alb-1',
    artistId: 'art-1',
    coverArt: 'cov-1',
    duration: 235,
    track: 3,
    year: 2011,
    genre: 'Synthpop',
    bitRate: 1411,
    suffix: 'flac',
    size: 38901120,
  ),
  Track(
    id: 'trk-12',
    title: 'Wait',
    artist: 'M83',
    displayArtist: 'M83',
    album: "Hurry Up, We're Dreaming",
    albumId: 'alb-1',
    artistId: 'art-1',
    coverArt: 'cov-1',
    duration: 343,
    track: 5,
    year: 2011,
    genre: 'Dream Pop',
    bitRate: 1411,
    suffix: 'flac',
    size: 58120312,
    starred: '2026-02-11T22:00:00Z',
  ),
  Track(
    id: 'trk-13',
    title: 'Steve McQueen',
    artist: 'M83',
    displayArtist: 'M83',
    album: "Hurry Up, We're Dreaming",
    albumId: 'alb-1',
    artistId: 'art-1',
    coverArt: 'cov-1',
    duration: 228,
    track: 7,
    year: 2011,
    genre: 'Synthpop',
    bitRate: 1411,
    suffix: 'flac',
    size: 37410020,
  ),
  Track(
    id: 'trk-14',
    title: 'Outro',
    artist: 'M83',
    displayArtist: 'M83',
    album: "Hurry Up, We're Dreaming",
    albumId: 'alb-1',
    artistId: 'art-1',
    coverArt: 'cov-1',
    duration: 247,
    track: 22,
    year: 2011,
    genre: 'Dream Pop',
    bitRate: 1411,
    suffix: 'flac',
    size: 40910000,
    starred: '2026-02-14T21:15:00Z',
  ),
];

List<Album> _buildMockAlbums(List<Track> tracks) => [
  Album(
    id: 'alb-1',
    name: "Hurry Up, We're Dreaming",
    artist: 'M83',
    artistId: 'art-1',
    coverArt: 'cov-1',
    songCount: 6,
    duration: 1618,
    year: 2011,
    genre: 'Synthpop',
    songs: [
      tracks[9],
      tracks[0],
      tracks[10],
      tracks[11],
      tracks[12],
      tracks[13],
    ],
  ),
  const Album(
    id: 'alb-2',
    name: 'Odyssey',
    artist: 'HOME',
    artistId: 'art-2',
    coverArt: 'cov-2',
    songCount: 12,
    duration: 2410,
    year: 2014,
    genre: 'Synthwave',
  ),
  const Album(
    id: 'alb-3',
    name: 'OutRun',
    artist: 'Kavinsky',
    artistId: 'art-3',
    coverArt: 'cov-3',
    songCount: 13,
    duration: 2890,
    year: 2013,
    genre: 'Outrun',
  ),
  const Album(
    id: 'alb-4',
    name: 'Discovery',
    artist: 'Daft Punk',
    artistId: 'art-4',
    coverArt: 'cov-4',
    songCount: 14,
    duration: 3654,
    year: 2001,
    genre: 'Electronic',
  ),
  const Album(
    id: 'alb-5',
    name: 'Endless Summer',
    artist: 'The Midnight',
    artistId: 'art-5',
    coverArt: 'cov-5',
    songCount: 12,
    duration: 3120,
    year: 2016,
    genre: 'Synthwave',
  ),
  const Album(
    id: 'alb-6',
    name: 'Awake',
    artist: 'Tycho',
    artistId: 'art-6',
    coverArt: 'cov-6',
    songCount: 8,
    duration: 2195,
    year: 2014,
    genre: 'Ambient',
  ),
  const Album(
    id: 'alb-7',
    name: 'Music Has the Right to Children',
    artist: 'Boards of Canada',
    artistId: 'art-7',
    coverArt: 'cov-7',
    songCount: 18,
    duration: 4230,
    year: 1998,
    genre: 'IDM',
  ),
  const Album(
    id: 'alb-8',
    name: 'Modal Soul',
    artist: 'Nujabes',
    artistId: 'art-8',
    coverArt: 'cov-8',
    songCount: 14,
    duration: 3480,
    year: 2005,
    genre: 'Lo-Fi Hip Hop',
  ),
  const Album(
    id: 'alb-9',
    name: 'Kind of Blue',
    artist: 'Miles Davis',
    artistId: 'art-9',
    coverArt: 'cov-9',
    songCount: 5,
    duration: 2744,
    year: 1959,
    genre: 'Jazz',
  ),
];

List<Playlist> _buildMockPlaylists() => const [
  Playlist(
    id: 'pl-1',
    name: 'Midnight Drive',
    songCount: 28,
    duration: 6420,
    coverArt: 'cov-1',
  ),
  Playlist(
    id: 'pl-2',
    name: 'Analog Dreams',
    songCount: 19,
    duration: 4510,
    coverArt: 'cov-2',
  ),
  Playlist(
    id: 'pl-3',
    name: 'FLAC Reference',
    songCount: 42,
    duration: 11200,
    coverArt: 'cov-6',
  ),
  Playlist(
    id: 'pl-4',
    name: 'Late Night Coding',
    songCount: 34,
    duration: 8140,
    coverArt: 'cov-4',
  ),
];

List<QuickPick> _buildMockQuickPicks(List<Track> tracks) => [
  QuickPick(
    id: 'qp-1',
    title: 'Neon Synthwave',
    subtitle: 'M83 · HOME · Kavinsky',
    seedTrack: tracks[0],
    collageCoverIds: const ['cov-1', 'cov-2', 'cov-3', 'cov-5'],
    heuristicPool: tracks.sublist(0, 5),
  ),
  QuickPick(
    id: 'qp-2',
    title: 'Analog Focus',
    subtitle: 'Tycho · Boards of Canada · Nujabes',
    seedTrack: tracks[5],
    collageCoverIds: const ['cov-6', 'cov-7', 'cov-8', 'cov-4'],
    heuristicPool: tracks.sublist(3, 8),
  ),
  QuickPick(
    id: 'qp-3',
    title: 'Hi-Res Classics',
    subtitle: 'Daft Punk · Miles Davis · M83',
    seedTrack: tracks[3],
    collageCoverIds: const ['cov-4', 'cov-9', 'cov-1', 'cov-6'],
    heuristicPool: tracks.sublist(0, 6),
  ),
  QuickPick(
    id: 'qp-4',
    title: 'After Hours Chill',
    subtitle: 'The Midnight · Nujabes · HOME',
    seedTrack: tracks[4],
    collageCoverIds: const ['cov-5', 'cov-8', 'cov-2', 'cov-7'],
    heuristicPool: tracks.sublist(1, 7),
  ),
];

List<StructuredLyrics> _buildMockSyncedLyrics() => const [
  StructuredLyrics(
    displayArtist: 'M83 · Anthony Gonzalez',
    displayTitle: 'Midnight City (Remastered)',
    lang: 'en',
    synced: true,
    source: 'LRCLIB',
    lines: [
      LyricLine(start: 38000, end: 43000, value: 'Waiting in a car'),
      LyricLine(
        start: 44000,
        end: 50000,
        value: 'Waiting for a ride in the dark',
      ),
      LyricLine(start: 51000, end: 57000, value: 'The night city grows'),
      LyricLine(
        start: 58000,
        end: 64000,
        value: 'Look and see her eyes, they glow',
      ),
      LyricLine(start: 68000, end: 74000, value: 'Waiting in a car'),
      LyricLine(start: 75000, end: 82000, value: 'Waiting for the right time'),
      LyricLine(start: 84000, end: 92000, value: 'The city is my church'),
      LyricLine(
        start: 93000,
        end: 100000,
        value: 'It wraps me in the sparkling twilight',
      ),
      LyricLine(start: 102000, end: 109000, value: 'Waiting in a car'),
      LyricLine(
        start: 110000,
        end: 117000,
        value: 'Waiting for a ride in the dark',
      ),
      LyricLine(start: 118000, end: 126000, value: 'Drinking in the lounge'),
      LyricLine(start: 127000, end: 135000, value: 'Following the neon signs'),
    ],
  ),
];

OnzokuRawLyrics _buildMockRawLyrics() => const OnzokuRawLyrics(
  trackId: 'trk-1',
  title: 'Midnight City (Remastered)',
  artist: 'M83 · Anthony Gonzalez',
  source: 'LRCLIB',
  path: "/music/M83/Hurry Up, We're Dreaming/02 - Midnight City.lrc",
  writable: true,
  hasWordSync: false,
  lrc: '''[00:38.40]Waiting in a car
[00:44.10]Waiting for a ride in the dark
[00:51.25]The night city grows
[00:58.00]Look and see her eyes, they glow
[01:08.50]Waiting in a car
[01:15.20]Waiting for the right time
[01:24.80]The city is my church
[01:33.10]It wraps me in the sparkling twilight
[01:42.00]Waiting in a car
[01:50.30]Waiting for a ride in the dark
[01:58.60]Drinking in the lounge
[02:07.15]Following the neon signs''',
);

TaggerStatus _buildMockTaggerStatus() => const TaggerStatus(
  installed: true,
  installing: false,
  pythonAvailable: true,
  fpcalcAvailable: true,
  beetsVersion: '2.2.0',
  pendingCount: 2,
  totalQueueCount: 2,
  config: TaggerConfig(
    enabled: true,
    reviewAll: true,
    organizeFiles: true,
    fetchArt: true,
    useAcoustID: true,
    pathTemplate: r'$albumartist/$album ($year)/$track - $title',
  ),
);

List<TaggerQueueItem> _buildMockTaggerQueue() => const [
  TaggerQueueItem(
    id: 'tq-1',
    status: 'pending_review',
    isLibraryItem: false,
    label: 'M83 - Midnight City [24-bit FLAC Single]',
    sourceDir: '/uploads/M83_Midnight_City_FLAC',
    files: ['02_midnight_city.flac'],
    currentTags: [
      TaggerTrackTags(
        filename: '02_midnight_city.flac',
        title: 'Midnight City',
        artist: 'M83',
        album: 'Hurry Up Were Dreaming',
        albumArtist: 'M83',
        genre: 'Electronic',
        year: 2011,
        track: 2,
        trackTotal: 22,
        format: 'FLAC',
      ),
    ],
    selectedCandidateId: 'cand-1',
    candidates: [
      TaggerCandidate(
        id: 'cand-1',
        dataSource: 'MusicBrainz',
        album: "Hurry Up, We're Dreaming",
        artist: 'M83',
        year: 2011,
        country: 'FR',
        media: '2×CD',
        label: 'Naïve Records',
        trackCount: 22,
        confidence: 98.0,
        distance: 0.02,
        tracks: [
          TaggerTrackMatch(
            sourcePath: '02_midnight_city.flac',
            before: TaggerTrackTags(
              title: 'Midnight City',
              artist: 'M83',
              album: 'Hurry Up Were Dreaming',
              genre: 'Electronic',
              year: 2011,
              track: 2,
              trackTotal: 22,
            ),
            after: TaggerTrackTags(
              title: 'Midnight City (Remastered)',
              artist: 'M83',
              album: "Hurry Up, We're Dreaming",
              genre: 'Synthpop',
              year: 2011,
              track: 2,
              trackTotal: 22,
            ),
            destPath:
                "M83/Hurry Up, We're Dreaming (2011)/02 - Midnight City.flac",
          ),
        ],
      ),
      TaggerCandidate(
        id: 'cand-2',
        dataSource: 'MusicBrainz',
        album: "Hurry Up, We're Dreaming (10th Anniversary)",
        artist: 'M83',
        year: 2021,
        country: 'US',
        media: 'Digital Media',
        label: 'Mute',
        trackCount: 22,
        confidence: 91.0,
        distance: 0.09,
      ),
    ],
  ),
  TaggerQueueItem(
    id: 'tq-2',
    status: 'pending_review',
    isLibraryItem: true,
    label: 'HOME - Odyssey [24-bit FLAC]',
    sourceDir: '/music/HOME/Odyssey',
    files: [
      '01 - Intro.flac',
      '06 - Resonance.flac',
      '10 - Come Back Down.flac',
      '12 - Odyssey.flac',
    ],
    currentTags: [
      TaggerTrackTags(
        filename: '06 - Resonance.flac',
        title: 'Resonance',
        artist: 'HOME',
        album: 'Odyssey',
        year: 2014,
        track: 6,
        format: 'FLAC',
      ),
    ],
    selectedCandidateId: 'cand-3',
    candidates: [
      TaggerCandidate(
        id: 'cand-3',
        dataSource: 'MusicBrainz',
        album: 'Odyssey',
        artist: 'HOME',
        year: 2014,
        country: 'US',
        media: 'Digital Media',
        label: 'Midwest Collective',
        trackCount: 12,
        confidence: 96.0,
        distance: 0.04,
      ),
    ],
  ),
];

SharedSessionState _buildMockSessionState(List<Track> tracks) {
  final nowMs = DateTime(2026, 6, 15, 21, 30).toUtc().millisecondsSinceEpoch;
  final activeSession = SharedSession(
    id: 'sess-live-1',
    name: 'Late Night Synthwave',
    ownerUsername: 'alex',
    joinCode: 'K7M9P2',
    allowOthers: true,
    showInDiscordRpc: true,
    guestAccess: SessionGuestAccess.control,
    revision: 14,
    queue: [for (final t in tracks.take(6)) t.id],
    currentIndex: 0,
    playing: true,
    positionMs: 88000,
    positionUpdatedAtMs: nowMs,
    remoteServer: 'https://music.onzoku.studio',
    isFederated: true,
    remoteDeviceCount: 1,
    publicUrl: 'https://music.onzoku.studio/listen/K7M9P2',
    devices: const [
      SessionDevice(
        deviceId: 'dev-host',
        name: 'MacBook Pro · Studio',
        platform: 'macos',
        username: 'alex',
        isGuest: false,
        isOutputActive: true,
        volume: 0.85,
      ),
      SessionDevice(
        deviceId: 'dev-guest-1',
        name: 'Pixel 9 Pro',
        platform: 'android',
        username: 'maya',
        isGuest: true,
        isOutputActive: true,
        volume: 0.78,
      ),
      SessionDevice(
        deviceId: 'dev-remote-1',
        name: 'iPad Air',
        platform: 'ios',
        username: 'alex',
        isGuest: false,
        isOutputActive: false,
        volume: 1.0,
      ),
    ],
  );

  final otherSession = SharedSession(
    id: 'sess-other-2',
    name: 'Sunday Morning Jazz',
    ownerUsername: 'sora',
    joinCode: 'J4Z8Q1',
    allowOthers: true,
    guestAccess: SessionGuestAccess.listenOnly,
    playing: true,
    devices: const [
      SessionDevice(
        deviceId: 'dev-sora',
        name: 'Arch Workstation',
        platform: 'linux',
        username: 'sora',
        isOutputActive: true,
      ),
    ],
  );

  return SharedSessionState(
    supported: true,
    deviceId: 'dev-host',
    deviceName: 'MacBook Pro · Studio',
    session: activeSession,
    availableSessions: [activeSession, otherSession],
    sseConnected: true,
  );
}

LocalLibraryIndex _buildMockLocalLibraryIndex(
  List<Track> tracks,
  Map<String, String> coverPathsByCoverId,
) {
  final now = DateTime.now();
  final folders = <LocalFolder>[
    LocalFolder(
      id: 'lf-1',
      name: 'FLAC Studio Masters',
      path: '/home/alex/Music/FLAC-Masters',
      enabled: true,
      addedAt: now.subtract(const Duration(days: 45)),
      lastScannedAt: now.subtract(const Duration(minutes: 4)),
      trackCount: 142,
    ),
    LocalFolder(
      id: 'lf-2',
      name: 'Vinyl Rips (24-bit)',
      path: '/mnt/nas/Audio/Vinyl-24bit',
      enabled: true,
      addedAt: now.subtract(const Duration(days: 19)),
      lastScannedAt: now.subtract(const Duration(hours: 2)),
      trackCount: 106,
    ),
    LocalFolder(
      id: 'lf-3',
      name: 'Podcasts & Demos',
      path: '/home/alex/Music/Demos',
      enabled: false,
      addedAt: now.subtract(const Duration(days: 8)),
      lastScannedAt: now.subtract(const Duration(days: 3)),
      trackCount: 24,
    ),
  ];

  final localTracks = <LocalTrack>[];
  void addBatch(String folderId, String rootPath, int count) {
    for (var i = 0; i < count; i++) {
      final src = tracks[i % tracks.length];
      final coverPath = coverPathsByCoverId[src.coverArt];
      localTracks.add(
        LocalTrack(
          id: 'lt_${folderId}_$i',
          folderId: folderId,
          filePath: '$rootPath/${src.artist}/${src.album}/${i + 1}_${src.title}.flac',
          relativePath: '${src.artist}/${src.album}/${i + 1}_${src.title}.flac',
          fileSize: src.size,
          modifiedAtMs: now.millisecondsSinceEpoch,
          title: src.title,
          artist: src.artist,
          albumArtist: src.artist,
          album: src.album,
          artistId: 'lar_${src.artistId}',
          albumId: 'la_${src.albumId}',
          genre: src.genre,
          year: src.year,
          trackNumber: src.track,
          discNumber: 1,
          durationSec: src.duration,
          bitRate: src.bitRate,
          sampleRate: 96000,
          bitDepth: 24,
          channels: 2,
          suffix: 'flac',
          contentType: 'audio/flac',
          coverId: 'lc_${src.coverArt}',
          coverPath: coverPath,
          starred: src.starred.isNotEmpty,
          userRating: 0,
          playCount: 4,
          addedAt: now.subtract(const Duration(days: 10)),
        ),
      );
    }
  }

  addBatch('lf-1', '/home/alex/Music/FLAC-Masters', 142);
  addBatch('lf-2', '/mnt/nas/Audio/Vinyl-24bit', 106);
  addBatch('lf-3', '/home/alex/Music/Demos', 24);

  return LocalLibraryIndex.fromRows(localTracks, folders);
}

// ---------------------------------------------------------------------------
// PNG Capture, Multi-Frame Compositor & Layout Preview Shell
// ---------------------------------------------------------------------------

Future<ui.Image> _captureBoundaryImage(
  WidgetTester tester,
  GlobalKey key, {
  double pixelRatio = 1.5,
}) async {
  late ui.Image img;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    img = await boundary.toImage(pixelRatio: pixelRatio);
  });
  return img;
}

Future<void> _saveImageAsPng(
  WidgetTester tester,
  ui.Image image,
  String outPath,
) async {
  await tester.runAsync(() async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(outPath);
    file.parent.createSync(recursive: true);
    await file.writeAsBytes(byteData!.buffer.asUint8List(), flush: true);
  });
}

/// Composites multiple portrait phone screenshots side-by-side in sleek rounded
/// device bezels with centered labels beneath each frame.
Future<ui.Image> _compositePhoneShowcase(
  List<({String label, ui.Image image})> frames, {
  double gap = 52.0,
  double outerPadX = 72.0,
  double fontSize = 30.0,
}) async {
  final count = frames.length;
  final firstImg = frames.first.image;
  final frameW = firstImg.width.toDouble();
  final frameH = firstImg.height.toDouble();

  const outerPadTop = 64.0;
  const outerPadBottom = 108.0;
  const bezel = 12.0;
  const cornerR = 46.0;

  final totalW =
      (outerPadX * 2 + count * (frameW + bezel * 2) + (count - 1) * gap).round();
  final totalH = (outerPadTop + frameH + bezel * 2 + outerPadBottom).round();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, totalW.toDouble(), totalH.toDouble()),
  );

  // Subtle studio radial gradient backdrop
  canvas.drawRect(
    Rect.fromLTWH(0, 0, totalW.toDouble(), totalH.toDouble()),
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        Offset(totalW.toDouble(), totalH.toDouble()),
        const [
          Color(0xFF0B111A),
          Color(0xFF131522),
          Color(0xFF100E1B),
        ],
        const [0.0, 0.5, 1.0],
      ),
  );
  canvas.drawCircle(
    Offset(totalW * 0.25, totalH * 0.3),
    totalW * 0.4,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(totalW * 0.25, totalH * 0.3),
        totalW * 0.4,
        [const Color(0xFF2DD4BF).withValues(alpha: 0.08), Colors.transparent],
      ),
  );
  canvas.drawCircle(
    Offset(totalW * 0.78, totalH * 0.65),
    totalW * 0.4,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(totalW * 0.78, totalH * 0.65),
        totalW * 0.4,
        [const Color(0xFFA78BFA).withValues(alpha: 0.09), Colors.transparent],
      ),
  );

  for (var i = 0; i < count; i++) {
    final item = frames[i];
    final x = outerPadX + i * (frameW + bezel * 2 + gap);
    final y = outerPadTop;
    final outerRect = Rect.fromLTWH(x, y, frameW + bezel * 2, frameH + bezel * 2);
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      const Radius.circular(cornerR + bezel * 0.5),
    );

    // Soft drop shadow
    canvas.drawRRect(
      outerRRect.shift(const Offset(0, 18)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.52)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );

    // Metallic dark bezel
    canvas.drawRRect(
      outerRRect,
      Paint()..color = const Color(0xFF1E202B),
    );
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = Colors.white.withValues(alpha: 0.14),
    );

    // Clipped screen content
    final innerRect = Rect.fromLTWH(x + bezel, y + bezel, frameW, frameH);
    final innerRRect = RRect.fromRectAndRadius(
      innerRect,
      const Radius.circular(cornerR),
    );
    canvas.save();
    canvas.clipRRect(innerRRect);
    canvas.drawImageRect(
      item.image,
      Rect.fromLTWH(
        0,
        0,
        item.image.width.toDouble(),
        item.image.height.toDouble(),
      ),
      innerRect,
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();

    // Crisp label below phone
    final pb = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textAlign: TextAlign.center,
        fontFamily: 'Inter',
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
      ),
    )
      ..pushStyle(ui.TextStyle(color: const Color(0xFFECEFF4)))
      ..addText(item.label);
    final para = pb.build()
      ..layout(ui.ParagraphConstraints(width: frameW + bezel * 2));
    canvas.drawParagraph(
      para,
      Offset(x, y + frameH + bezel * 2 + 34),
    );
  }

  final picture = recorder.endRecording();
  final outImg = await picture.toImage(totalW, totalH);
  picture.dispose();
  return outImg;
}

/// Realistic player shell mirroring ExpandedPlayerOverlay's header + ambience
/// backdrop around ModularWorkspaceScreen.
class _LayoutPreviewShell extends ConsumerWidget {
  const _LayoutPreviewShell({
    required this.captureKey,
    required this.preset,
    required this.palette,
  });

  final GlobalKey captureKey;
  final SavedPlayerLayoutPreset preset;
  final AmbiencePalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 720;
    final resolvedHeaderTheme = resolveWorkspaceTheme(
      base: c,
      style: preset.style,
      palette: palette,
    );
    final headerColors = resolvedHeaderTheme.colors;
    final headerStyle = preset.style.headerStyle;

    return RepaintBoundary(
      key: captureKey,
      child: Material(
        color: resolvedHeaderTheme.solidBackgroundColor ?? c.bg,
        child: WorkspaceStyleBackdrop(
          baseColors: c,
          style: preset.style,
          resolvedTheme: resolvedHeaderTheme,
          palette: palette,
          isDesktopLayout: isWide,
          fallbackAmbienceStyle: AmbienceStyle.blur,
          child: SafeArea(
            top: headerStyle != WorkspaceHeaderStyle.hidden,
            child: Column(
              children: [
                if (headerStyle == WorkspaceHeaderStyle.minimal)
                  Theme(
                    data: Theme.of(context).copyWith(extensions: [headerColors]),
                    child: SizedBox(
                      height: 44,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: NavigationToolbar(
                          centerMiddle: true,
                          leading: Icon(
                            LucideIcons.chevronDown,
                            size: 20,
                            color: headerColors.text.withValues(alpha: 0.9),
                          ),
                          middle: Text(
                            'NOW PLAYING',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                              color: headerColors.text.withValues(alpha: 0.72),
                            ),
                          ),
                          trailing: Icon(
                            LucideIcons.ellipsisVertical,
                            size: 18,
                            color: headerColors.text.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ),
                  )
                else if (headerStyle == WorkspaceHeaderStyle.standard)
                  Theme(
                    data: Theme.of(context).copyWith(extensions: [headerColors]),
                    child: SizedBox(
                      height: 44,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.chevronDown,
                              size: 18,
                              color: headerColors.dim,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'NOW PLAYING · ${preset.name.toUpperCase()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  color: headerColors.dim,
                                ),
                              ),
                            ),
                            QualityChip(
                              dense: true,
                              accentColor: headerColors.accent,
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              LucideIcons.cast,
                              size: 16,
                              color: headerColors.dim,
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              LucideIcons.ellipsis,
                              size: 16,
                              color: headerColors.dim,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: ModularWorkspaceScreen(
                    key: ValueKey('preview-${preset.id}'),
                    embeddedInPlayer: true,
                    hasExternalTitleBar:
                        headerStyle != WorkspaceHeaderStyle.hidden,
                    paintOwnBackdrop: false,
                    layoutIdOverride: preset.id,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Helper widget that triggers [onReady] on the first frame (used to open
/// modals like `showSessionsSheet` inside a real `AppShell`).
class _PostFrameTrigger extends ConsumerStatefulWidget {
  const _PostFrameTrigger({required this.onReady, required this.child});

  final void Function(BuildContext context, WidgetRef ref) onReady;
  final Widget child;

  @override
  ConsumerState<_PostFrameTrigger> createState() => _PostFrameTriggerState();
}

class _PostFrameTriggerState extends ConsumerState<_PostFrameTrigger> {
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _fired) return;
      _fired = true;
      widget.onReady(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ---------------------------------------------------------------------------
// Main Test Entrypoint
// ---------------------------------------------------------------------------

void main() {
  if (!_kRenderReadmeScreenshots) {
    test(
      'render_readme_screenshots_test skipped without --dart-define=RENDER_README_SCREENSHOTS=true',
      () {},
      skip:
          'Pass --dart-define=RENDER_README_SCREENSHOTS=true to render README screenshots.',
    );
    return;
  }

  testWidgets('Render authentic Kikite README & Docs screenshots', (
    tester,
  ) async {
    final outDir = Directory('docs/images')..createSync(recursive: true);
    final tempDir = Directory.systemTemp.createTempSync('kikite_readme_art_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final tracks = _buildMockTracks();
    final albums = _buildMockAlbums(tracks);
    final playlists = _buildMockPlaylists();
    final quickPicks = _buildMockQuickPicks(tracks);
    final syncedLyrics = _buildMockSyncedLyrics();
    final rawLyrics = _buildMockRawLyrics();
    final taggerStatus = _buildMockTaggerStatus();
    final taggerQueue = _buildMockTaggerQueue();
    final sessionState = _buildMockSessionState(tracks);
    final visualizerBands = _buildMusicalVisualizerBands();
    final seededPresets = defaultSeededPlayerLayoutPresets();

    final coverPathsByCoverId = <String, String>{};
    late AmbiencePalette ambiencePalette;

    await tester.runAsync(() async {
      await _loadRealFonts();
      for (var i = 1; i <= 9; i++) {
        final pngBytes = await _generateDistinctCoverPng(i - 1);
        final file = File(p.join(tempDir.path, 'cov_$i.png'));
        await file.writeAsBytes(pngBytes, flush: true);
        coverPathsByCoverId['cov-$i'] = file.path;
      }
      ambiencePalette = await _extractAuthenticAmbiencePalette(
        0,
        coverImageProvider: FileImage(File(coverPathsByCoverId['cov-1']!)),
      );
    });
    addTearDown(() => ambiencePalette.blurredImage?.dispose());

    final now = DateTime(2026, 6, 15, 20, 0);
    final offlineEntries = <String, OfflineTrackEntry>{
      for (final t in tracks)
        t.id: OfflineTrackEntry(
          track: t,
          status: DownloadTaskStatus.completed,
          localPath: '',
          coverPath: coverPathsByCoverId[t.coverArt],
          lyricsJson: null,
          qualityPreset: 'max',
          format: 'flac',
          bitRate: t.bitRate,
          fileBytes: t.size,
          bytesReceived: t.size,
          totalBytes: t.size,
          addedAt: now,
          lastPlayedAt: now,
          completedAt: now,
        ),
    };
    final downloadsState = DownloadsState.precomputed(
      serverId: _kServer.id,
      tracks: offlineEntries,
    );

    final localLibraryIndex = _buildMockLocalLibraryIndex(
      tracks,
      coverPathsByCoverId,
    );

    final queueItems = [
      for (var i = 0; i < 10; i++) QueueItem(uid: 'q-$i', track: tracks[i]),
    ];
    final playbackState = PlaybackState(
      queue: QueueState(
        items: queueItems,
        originalItems: queueItems,
        currentIndex: 0,
      ),
      playing: true,
      position: const Duration(seconds: 88),
      duration: const Duration(seconds: 243),
      buffer: const Duration(seconds: 185),
      volume: 0.82,
      effectiveQuality: const ResolvedQuality(
        source: PlaybackSource.stream,
        effectiveFormat: 'flac',
        effectiveBitrate: 1411,
        requestFormat: null,
        requestMaxBitRate: null,
      ),
      measuredAudioBitrate: 1411.0,
    );

    final homeFeed = HomeFeedData(
      heroSongs: [tracks[0], tracks[1], tracks[2], tracks[3]],
      recent: albums.sublist(0, 6),
      frequent: [albums[3], albums[4], albums[5], albums[6], albums[7]],
      newest: [albums[8], albums[6], albums[1], albums[2], albums[4]],
      random: albums.reversed.toList(),
      playlists: playlists,
    );

    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await db.upsertServer(_kServer);
    });
    addTearDown(() async => tester.runAsync(db.close));

    final fakePlayer = FakePlayerService()
      ..supportsRealVisualizerValue = true
      ..fakeAudioDevices = const [
        AudioOutputDevice.auto,
        AudioOutputDevice(
          id: 'pipewire/alsa_output.usb-Schiit_Modius_DAC',
          description: 'Schiit Modius DAC (USB)',
        ),
        AudioOutputDevice(
          id: 'pipewire/alsa_output.pci-analog-stereo',
          description: 'Built-in Analog Stereo',
        ),
      ];
    addTearDown(() async => tester.runAsync(fakePlayer.dispose));

    final fakeClient = _FakeSubsonicClient(
      _kServer,
      rawLyrics: rawLyrics,
      taggerStatus: taggerStatus,
      taggerQueue: taggerQueue,
    );

    final mbCredStore = InMemorySecureCredentialStore({
      'musicbrainz_oauth_v1': jsonEncode({
        'refreshToken': 'mb-refresh-demo-token',
        'accessToken': 'mb-access-demo-token',
        'accessTokenExpiresAtMs': DateTime(2030, 1, 1).millisecondsSinceEpoch,
        'scopes': kMusicBrainzOAuthScopes,
        'username': 'alex_music',
        'customClientId': 'kikite-demo-client',
        'customClientSecret': '',
      }),
    });
    final mbOAuthService = MusicBrainzOAuthService(
      credentialStore: mbCredStore,
    );
    addTearDown(() async => tester.runAsync(mbOAuthService.dispose));

    final localServer = ServerConfig.localProfile(name: 'Local Music');
    final localScanner = LocalLibraryScanner(db);
    final localClient = LocalLibraryClient(
      server: localServer,
      db: db,
      scanner: localScanner,
    );

    final errors = <String>[];
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final msg = details.exceptionAsString();
      errors.add(msg);
      FlutterError.dumpErrorToConsole(details);
    };
    addTearDown(() {
      FlutterError.onError = originalOnError;
    });

    List<dynamic> baseOverrides({
      required SettingsState settings,
      SharedSessionState? session,
      ServerConfig activeServer = _kServer,
      SubsonicClient? clientOverride,
      List<dynamic> extra = const [],
    }) {
      final effSession =
          session ??
          const SharedSessionState(
            supported: true,
            deviceId: 'dev-host',
            deviceName: 'MacBook Pro · Studio',
          );
      return [
        appDatabaseProvider.overrideWithValue(db),
        playerServiceProvider.overrideWithValue(fakePlayer),
        subsonicClientProvider.overrideWithValue(clientOverride ?? fakeClient),
        serversProvider.overrideWith(
          () => _StaticServersNotifier(
            ServersState(
              servers: [activeServer],
              activeServer: activeServer,
              loaded: true,
              reachable: true,
            ),
          ),
        ),
        settingsProvider.overrideWith(() => _StaticSettingsNotifier(settings)),
        playbackProvider.overrideWith(
          () => _StaticPlaybackNotifier(playbackState),
        ),
        downloadsProvider.overrideWith(
          () => _StaticDownloadsNotifier(downloadsState),
        ),
        homeFeedProvider.overrideWith(() => _StaticHomeFeedNotifier(homeFeed)),
        quickPicksProvider.overrideWith(
          () => _StaticQuickPicksNotifier(quickPicks),
        ),
        playlistsProvider.overrideWith(
          () => _StaticPlaylistsNotifier(playlists),
        ),
        sharedSessionControllerProvider.overrideWithValue(
          _StubSharedSessionController(effSession),
        ),
        sharedSessionProvider.overrideWith(
          () => _StaticSharedSessionNotifier(effSession),
        ),
        playerAmbiencePaletteProvider.overrideWith(
          (ref) async => ambiencePalette,
        ),
        trackLyricsProvider.overrideWith((ref, trackId) async => syncedLyrics),
        uploadSupportedProvider.overrideWith((ref) async => true),
        musicBrainzOAuthServiceProvider.overrideWithValue(mbOAuthService),
        localLibraryIndexProvider.overrideWith(
          () => _StaticLocalLibraryIndexNotifier(localLibraryIndex),
        ),
        externalLyricsPublisherOverride,
        albumDetailProvider.overrideWith((ref, albumId) async {
          final album = albums.firstWhere(
            (a) => a.id == albumId,
            orElse: () => albums.first,
          );
          return AlbumDetailBundle(
            album: album,
            info: const AlbumInfo(
              notes:
                  'Double-album synthpop landmark blending widescreen analog synthesizers, shoegaze textures, and soaring vocal hooks.',
            ),
          );
        }),
        ...extra,
      ];
    }

    Future<void> pumpAndSettleImages(
      GlobalKey captureKey, {
      int rounds = 8,
    }) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 90)),
        );
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.pump();
    }

    Widget buildRoutedApp({
      required GlobalKey captureKey,
      required AppThemeMode themeMode,
      required AppAccent accent,
      required String location,
      required Widget child,
      required SettingsState settings,
      SharedSessionState? session,
      ColorScheme? overrideColorScheme,
      ServerConfig activeServer = _kServer,
      SubsonicClient? clientOverride,
      List<dynamic> extraOverrides = const [],
      bool wrapInShell = true,
      String scopeTag = '',
    }) {
      final router = GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: location,
            builder: (context, state) => wrapInShell
                ? AppShell(location: location, child: child)
                : child,
          ),
        ],
      );
      final baseTheme = buildAppTheme(
        themeMode,
        accent,
        overrideColorScheme: overrideColorScheme,
      );
      final appTheme = baseTheme.copyWith(
        chipTheme: baseTheme.chipTheme.copyWith(
          labelStyle: TextStyle(
            fontFamily: 'Inter',
            color: baseTheme.extension<AppColors>()?.text,
          ),
        ),
      );
      return ProviderScope(
        key: ValueKey(
          'scope-$location-${themeMode.id}-${session?.isInSession}-${activeServer.id}-$scopeTag',
        ),
        retry: (_, _) => null,
        overrides: baseOverrides(
          settings: settings,
          session: session,
          activeServer: activeServer,
          clientOverride: clientOverride,
          extra: extraOverrides,
        ).cast(),
        child: RepaintBoundary(
          key: captureKey,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: appTheme,
            routerConfig: router,
          ),
        ),
      );
    }

    // =========================================================================
    // 1. desktop-hero.png (1280x800 @ 1.5x -> 1920x1200)
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/',
          scopeTag: 'desktop-hero',
          settings: const SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            rightPanelOpen: false,
            loaded: true,
          ),
          child: const HomeScreen(),
        ),
      );
      await pumpAndSettleImages(captureKey, rounds: 16);

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1.5,
      );
      await _saveImageAsPng(
        tester,
        img,
        p.join(outDir.path, 'desktop-hero.png'),
      );
      img.dispose();
    }

    // =========================================================================
    // 2. modular-sessions.png (1280x800 @ 1.5x -> 1920x1200)
    //    Desktop AppShell + right-side synced Queue + opaque SessionsSheet dialog
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/',
          scopeTag: 'modular-sessions',
          settings: const SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            rightPanelOpen: true,
            rightPanelWidth: 330,
            loaded: true,
          ),
          session: sessionState,
          child: _PostFrameTrigger(
            onReady: (ctx, ref) {
              showSessionsSheet(ctx, ref);
            },
            child: const HomeScreen(),
          ),
        ),
      );
      await pumpAndSettleImages(captureKey);
      await tester.pump(const Duration(milliseconds: 250));

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1.5,
      );
      await _saveImageAsPng(
        tester,
        img,
        p.join(outDir.path, 'modular-sessions.png'),
      );
      img.dispose();
    }

    // =========================================================================
    // 3. lyrics-editor.png (1280x800 @ 1.5x -> 1920x1200)
    //    Synced Lyrics Editor with Import/Export menu & Publish to LRCLIB open
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/lyrics-editor',
          wrapInShell: false,
          scopeTag: 'lyrics-editor',
          settings: const SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            loaded: true,
          ),
          child: const LyricsEditorScreen(trackId: 'trk-1'),
        ),
      );
      await pumpAndSettleImages(captureKey);

      // Open the Export popup menu to showcase multi-format export & Publish to LRCLIB.
      final exportBtn = find.byTooltip('Export / Copy lyrics');
      if (exportBtn.evaluate().isNotEmpty) {
        await tester.tap(exportBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
      }

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1.5,
      );
      await _saveImageAsPng(
        tester,
        img,
        p.join(outDir.path, 'lyrics-editor.png'),
      );
      img.dispose();
    }

    // =========================================================================
    // 4. tagger-uploads.png (1760x1100 @ 1920/1760 -> 1920x1200)
    //    Picard-style Tagging & Uploads: Upload music row, MusicBrainz Browser
    //    [Tagger] listener bar, MusicBrainz Account OAuth2 card, visual
    //    candidate picker, expanded diff preview, and Add to MB / Recording
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1760, 1100);
      tester.view.devicePixelRatio = 1.0;

      final taggerScrollCtrl = ScrollController();
      addTearDown(taggerScrollCtrl.dispose);

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/settings',
          scopeTag: 'tagger-uploads',
          settings: const SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            rightPanelOpen: false,
            loaded: true,
          ),
          child: Builder(
            builder: (context) {
              final c = context.colors;
              return SettingsLayoutScope(
                isDesktop: true,
                child: SingleChildScrollView(
                  controller: taggerScrollCtrl,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Tagging & Uploads',
                        style: TextStyle(
                          color: c.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Upload lossless folders, match via Beets & MusicBrainz, and review tag diffs',
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      TaggingSettingsSection(
                        listenerFactory: _StubMusicBrainzTaggerListener.new,
                        browserIntegrationSupportedOverride: true,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      await pumpAndSettleImages(captureKey);

      // Enable the MusicBrainz Browser Integration [Tagger] listener switch
      // so the live "Listening :8000" badge, Tagger target pill, and Browse MB
      // controls are showcased.
      final listenerSwitch = find.byKey(const Key('tagger-mb-listener-switch'));
      if (listenerSwitch.evaluate().isNotEmpty) {
        await tester.tap(listenerSwitch);
        await pumpAndSettleImages(captureKey, rounds: 4);
      }

      // Scroll just past the page heading so Upload music, Browser [Tagger]
      // listener bar, MusicBrainz Account card, candidate picker, full diff
      // preview, and Add to MusicBrainz / Add Recording buttons are all visible.
      if (taggerScrollCtrl.hasClients) {
        final targetOffset = 92.0.clamp(
          0.0,
          taggerScrollCtrl.position.maxScrollExtent,
        );
        taggerScrollCtrl.jumpTo(targetOffset);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1920.0 / 1760.0,
      );
      await _saveImageAsPng(
        tester,
        img,
        p.join(outDir.path, 'tagger-uploads.png'),
      );
      img.dispose();
    }

    // =========================================================================
    // 5. themes-editorial.png (Midnight, Light, Espresso, Sakura, Material You,
    //    Material You AMOLED)
    // =========================================================================
    {
      final materialYouScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF5CE6A0),
        brightness: Brightness.dark,
      );
      final materialYouAmoledScheme = ColorScheme.fromSeed(
        seedColor: ambiencePalette.seedColor ?? const Color(0xFFD9468F),
        brightness: Brightness.dark,
      );
      final themeSpecs =
          <({
            String label,
            AppThemeMode mode,
            AppAccent accent,
            ColorScheme? overrideScheme,
          })>[
            (
              label: 'Midnight',
              mode: AppThemeMode.midnight,
              accent: AppAccent.blue,
              overrideScheme: null,
            ),
            (
              label: 'Light',
              mode: AppThemeMode.light,
              accent: AppAccent.teal,
              overrideScheme: null,
            ),
            (
              label: 'Espresso',
              mode: AppThemeMode.espresso,
              accent: AppAccent.orange,
              overrideScheme: null,
            ),
            (
              label: 'Sakura',
              mode: AppThemeMode.sakura,
              accent: AppAccent.pink,
              overrideScheme: null,
            ),
            (
              label: 'Material You',
              mode: AppThemeMode.materialYou,
              accent: AppAccent.green,
              overrideScheme: materialYouScheme,
            ),
            (
              label: 'Material You AMOLED',
              mode: AppThemeMode.materialYouAmoled,
              accent: AppAccent.purple,
              overrideScheme: materialYouAmoledScheme,
            ),
          ];

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      final frames = <({String label, ui.Image image})>[];
      for (final spec in themeSpecs) {
        final captureKey = GlobalKey();
        await tester.pumpWidget(
          buildRoutedApp(
            captureKey: captureKey,
            themeMode: spec.mode,
            accent: spec.accent,
            overrideColorScheme: spec.overrideScheme,
            location: '/',
            scopeTag: 'theme-${spec.mode.id}',
            settings: SettingsState(
              themeMode: spec.mode,
              accent: spec.accent,
              loaded: true,
            ),
            child: const HomeScreen(),
          ),
        );
        await pumpAndSettleImages(captureKey, rounds: 14);
        final img = await _captureBoundaryImage(
          tester,
          captureKey,
          pixelRatio: 1.5,
        );
        frames.add((label: spec.label, image: img));
      }

      late ui.Image composite;
      await tester.runAsync(() async {
        composite = await _compositePhoneShowcase(frames, gap: 44.0);
      });
      await _saveImageAsPng(
        tester,
        composite,
        p.join(outDir.path, 'themes-editorial.png'),
      );
      composite.dispose();
      for (final f in frames) {
        f.image.dispose();
      }
    }

    // =========================================================================
    // 6. mobile-shell.png (3 Real Mobile Screens side-by-side in phone frames)
    //    Home · Album Detail · Up Next Queue
    // =========================================================================
    {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;

      final mobileSpecs = <({String label, String loc, Widget child, bool shell})>[
        (
          label: 'Home & Quick Picks',
          loc: '/',
          child: const HomeScreen(),
          shell: true,
        ),
        (
          label: 'Album Detail',
          loc: '/album/alb-1',
          child: const AlbumDetailScreen(albumId: 'alb-1'),
          shell: true,
        ),
        (
          label: 'Up Next Queue',
          loc: '/queue',
          child: const Scaffold(body: SafeArea(child: QueuePanel())),
          shell: false,
        ),
      ];

      final frames = <({String label, ui.Image image})>[];
      for (final spec in mobileSpecs) {
        final captureKey = GlobalKey();
        await tester.pumpWidget(
          buildRoutedApp(
            captureKey: captureKey,
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            location: spec.loc,
            wrapInShell: spec.shell,
            scopeTag: 'mobile-${spec.label}',
            settings: const SettingsState(
              themeMode: AppThemeMode.dark,
              accent: AppAccent.teal,
              loaded: true,
            ),
            child: spec.child,
          ),
        );
        await pumpAndSettleImages(captureKey);
        final img = await _captureBoundaryImage(
          tester,
          captureKey,
          pixelRatio: 1.5,
        );
        frames.add((label: spec.label, image: img));
      }

      late ui.Image composite;
      await tester.runAsync(() async {
        composite = await _compositePhoneShowcase(frames);
      });
      await _saveImageAsPng(
        tester,
        composite,
        p.join(outDir.path, 'mobile-shell.png'),
      );
      composite.dispose();
      for (final f in frames) {
        f.image.dispose();
      }
    }

    // =========================================================================
    // 7. Player Layouts (layout-*.png + mobile-layouts-showcase.png)
    // =========================================================================
    {
      final presetById = <String, SavedPlayerLayoutPreset>{
        for (final preset in seededPresets) preset.id: preset,
      };

      Future<ui.Image> renderLayoutPreset(
        SavedPlayerLayoutPreset preset, {
        required Size viewport,
        double pixelRatio = 1.0,
      }) async {
        final captureKey = GlobalKey();
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final layoutState = WorkspaceLayoutState(
          layoutsByBucket: preset.layoutsByBucket,
          savedPresets: seededPresets,
          loaded: true,
          seededDefaults: true,
          seededDefaultsVersion: kCurrentSeededDefaultsVersion,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(
              'layout-${preset.id}-${viewport.width.toInt()}x${viewport.height.toInt()}',
            ),
            retry: (_, _) => null,
            overrides: baseOverrides(
              settings: SettingsState(
                themeMode: AppThemeMode.dark,
                accent: AppAccent.teal,
                equalizerConfig: preset.id == 'saved:preset_console'
                    ? EqualizerConfig.fromPreset(
                        EqualizerPresets.electronic,
                        enabled: true,
                      )
                    : EqualizerConfig(),
                loaded: true,
              ),
              extra: [
                workspaceLayoutProvider.overrideWith(
                  () => _StaticWorkspaceLayoutNotifier(layoutState),
                ),
              ],
            ).cast(),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: _LayoutPreviewShell(
                captureKey: captureKey,
                preset: preset,
                palette: ambiencePalette,
              ),
            ),
          ),
        );

        await pumpAndSettleImages(captureKey, rounds: 4);
        fakePlayer.simulateVisualizerBands(visualizerBands);
        for (var frame = 0; frame < 8; frame++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }

        return _captureBoundaryImage(
          tester,
          captureKey,
          pixelRatio: pixelRatio,
        );
      }

      // Landscape desktop layout previews (1280x800)
      const landscapeTargets = <({String id, String file})>[
        (id: 'saved:preset_immersive', file: 'layout-immersive.png'),
        (id: 'saved:preset_lumina', file: 'layout-lumina.png'),
        (id: 'saved:preset_horizon', file: 'layout-horizon.png'),
        (id: 'saved:preset_wave', file: 'layout-wave.png'),
        (id: 'saved:preset_hires', file: 'layout-hires.png'),
        (id: 'saved:preset_console', file: 'layout-console.png'),
        (id: 'saved:preset_turntable', file: 'layout-turntable.png'),
      ];
      for (final target in landscapeTargets) {
        final preset = presetById[target.id]!;
        final img = await renderLayoutPreset(
          preset,
          viewport: const Size(1280, 800),
          pixelRatio: 1.0,
        );
        await _saveImageAsPng(tester, img, p.join(outDir.path, target.file));
        img.dispose();
      }

      // Portrait individual layout previews (430x932)
      const portraitTargets = <({String id, String file})>[
        (id: 'saved:preset_immersive', file: 'layout-immersive-portrait.png'),
        (id: 'saved:preset_aura', file: 'layout-aura-portrait.png'),
        (id: 'saved:preset_prism', file: 'layout-prism-portrait.png'),
      ];
      for (final target in portraitTargets) {
        final preset = presetById[target.id]!;
        final img = await renderLayoutPreset(
          preset,
          viewport: const Size(430, 932),
          pixelRatio: 1.0,
        );
        await _saveImageAsPng(tester, img, p.join(outDir.path, target.file));
        img.dispose();
      }

      // Mobile layouts 6-phone showcase (Immersive, Lumina, Pulse, Horizon, Wave, Turntable)
      const showcaseTargets = <({String id, String label})>[
        (id: 'saved:preset_immersive', label: 'Immersive'),
        (id: 'saved:preset_lumina', label: 'Lumina'),
        (id: 'saved:preset_pulse', label: 'Pulse'),
        (id: 'saved:preset_horizon', label: 'Horizon'),
        (id: 'saved:preset_wave', label: 'Wave'),
        (id: 'saved:preset_turntable', label: 'Turntable'),
      ];
      final showcaseFrames = <({String label, ui.Image image})>[];
      for (final target in showcaseTargets) {
        final preset = presetById[target.id]!;
        final img = await renderLayoutPreset(
          preset,
          viewport: const Size(430, 932),
          pixelRatio: 1.0,
        );
        showcaseFrames.add((label: target.label, image: img));
      }
      late ui.Image showcaseComposite;
      await tester.runAsync(() async {
        showcaseComposite = await _compositePhoneShowcase(
          showcaseFrames,
          gap: 36.0,
          outerPadX: 56.0,
          fontSize: 28.0,
        );
      });
      await _saveImageAsPng(
        tester,
        showcaseComposite,
        p.join(outDir.path, 'mobile-layouts-showcase.png'),
      );
      showcaseComposite.dispose();
      for (final f in showcaseFrames) {
        f.image.dispose();
      }
    }

    // =========================================================================
    // 8. NEW: tv-mode.png (1280x720 @ 1.5x -> 1920x1080 16:9)
    //    10-foot Android TV Ambient Karaoke Now Playing stage
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/tv',
          wrapInShell: false,
          scopeTag: 'tv-mode',
          settings: const SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            ambienceStyle: AmbienceStyle.blur,
            loaded: true,
          ),
          child: const TvNowPlayingScreen(
            screensaverSeconds: 0,
            initialShowVisualizer: true,
            handlePopScope: false,
          ),
        ),
      );
      await pumpAndSettleImages(captureKey, rounds: 10);

      // Drive the live 64-band bottom visualizer.
      fakePlayer.simulateVisualizerBands(visualizerBands);
      for (var frame = 0; frame < 8; frame++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1.5,
      );
      await _saveImageAsPng(tester, img, p.join(outDir.path, 'tv-mode.png'));
      img.dispose();
    }

    // =========================================================================
    // 9. NEW: local-folders.png (1280x800 @ 1.5x -> 1920x1200)
    //    Standalone Offline Local Folder(s) Mode showcase
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/settings',
          activeServer: localServer,
          clientOverride: localClient,
          scopeTag: 'local-folders',
          settings: const SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            rightPanelOpen: false,
            loaded: true,
          ),
          child: Builder(
            builder: (context) {
              final c = context.colors;
              return SettingsLayoutScope(
                isDesktop: true,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Local Music',
                        style: TextStyle(
                          color: c.text,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Manage local music folders, offline library scanning, and M3U playlists — zero server required',
                        style: TextStyle(color: c.dim, fontSize: 13.5),
                      ),
                      const SizedBox(height: 8),
                      const LocalLibrarySettingsSection(),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      await pumpAndSettleImages(captureKey);

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1.5,
      );
      await _saveImageAsPng(
        tester,
        img,
        p.join(outDir.path, 'local-folders.png'),
      );
      img.dispose();
    }

    // =========================================================================
    // 10. NEW: eq-dsp.png (1600x1000 @ 1.2x -> 1920x1200)
    //     10-Band Equalizer, Preamp, Custom Presets, Audiophile DSP & Crossfade
    // =========================================================================
    {
      final captureKey = GlobalKey();
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;

      final eqPresets = <EqualizerPreset>[
        EqualizerPreset(
          name: 'Studio Warm',
          bandGainsDb: const [3.5, 2.5, 1.5, 0.5, -0.5, 0.5, 1.5, 2.5, 3.0, 2.0],
          preampDb: 1.5,
        ),
        EqualizerPreset(
          name: 'Late Night Headphones',
          bandGainsDb: const [-2.0, -1.0, 0.5, 1.5, 2.5, 2.0, 1.0, 0.0, -1.5, -2.0],
          preampDb: 0.0,
        ),
      ];
      final activeEq = EqualizerConfig(
        enabled: true,
        presetName: 'Studio Warm',
        bandGainsDb: eqPresets.first.bandGainsDb,
        preampDb: eqPresets.first.preampDb,
      );

      final scrollCtrl = ScrollController(initialScrollOffset: 340);
      addTearDown(scrollCtrl.dispose);

      await tester.pumpWidget(
        buildRoutedApp(
          captureKey: captureKey,
          themeMode: AppThemeMode.dark,
          accent: AppAccent.teal,
          location: '/settings',
          scopeTag: 'eq-dsp',
          settings: SettingsState(
            themeMode: AppThemeMode.dark,
            accent: AppAccent.teal,
            rightPanelOpen: false,
            replayGainMode: ReplayGainMode.album,
            replayGainPreAmpDb: 1.5,
            gaplessEnabled: true,
            crossfadeSeconds: 4,
            audioDeviceId: 'pipewire/alsa_output.usb-Schiit_Modius_DAC',
            equalizerConfig: activeEq,
            customEqualizerPresets: eqPresets,
            audioExclusiveMode: true,
            skipSilence: true,
            monoDownmix: false,
            stereoBalance: 0.0,
            pitchSemitones: 0.0,
            loaded: true,
          ),
          child: Builder(
            builder: (context) {
              final c = context.colors;
              return SettingsLayoutScope(
                isDesktop: true,
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Playback & Audio',
                        style: TextStyle(
                          color: c.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Crossfade, 10-band equalizer, preamp, custom presets, and audiophile DSP',
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      const PlaybackSettingsSection(),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      await pumpAndSettleImages(captureKey);

      final img = await _captureBoundaryImage(
        tester,
        captureKey,
        pixelRatio: 1.2,
      );
      await _saveImageAsPng(tester, img, p.join(outDir.path, 'eq-dsp.png'));
      img.dispose();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    if (errors.isNotEmpty) {
      fail(
        'FlutterError(s) detected during README screenshot render:\n'
        '${errors.join('\n---\n')}',
      );
    }
  });
}
