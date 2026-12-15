import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/player/player_widgets.dart';
import 'package:kikite/features/workspace/modular_workspace_screen.dart';
import 'package:kikite/features/workspace/workspace_layout.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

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

class _StaticWorkspaceLayoutNotifier extends WorkspaceLayoutNotifier {
  _StaticWorkspaceLayoutNotifier(this._state);
  final WorkspaceLayoutState _state;

  @override
  WorkspaceLayoutState build() => _state;
}

class _CoverTheme {
  const _CoverTheme({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.deep,
  });

  final Color primary;
  final Color secondary;
  final Color accent;
  final Color deep;
}

_CoverTheme _coverThemeForMode(String mode) {
  switch (mode.trim().toLowerCase()) {
    case 'cool':
      return const _CoverTheme(
        primary: Color(0xFF14B8A6),
        secondary: Color(0xFF1D4ED8),
        accent: Color(0xFF67E8F9),
        deep: Color(0xFF0A192F),
      );
    case 'neon':
      return const _CoverTheme(
        primary: Color(0xFFA855F7),
        secondary: Color(0xFF06B6D4),
        accent: Color(0xFFEC4899),
        deep: Color(0xFF120726),
      );
    case 'dark':
      return const _CoverTheme(
        primary: Color(0xFF9F1239),
        secondary: Color(0xFF1E1B4B),
        accent: Color(0xFFFB7185),
        deep: Color(0xFF0B0A10),
      );
    case 'warm':
    default:
      return const _CoverTheme(
        primary: Color(0xFFD9468F),
        secondary: Color(0xFF4F2B7A),
        accent: Color(0xFFFFA94D),
        deep: Color(0xFF190C2E),
      );
  }
}

/// Loads all fonts declared in FontManifest.json (Inter, Lucide, MaterialIcons,
/// etc.) plus registers InterVariable.ttf under Roboto so text renders with
/// real readable typography instead of Ahem test blocks.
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
        } catch (_) {
          // Ignore individual missing assets.
        }
      }
      if (added > 0) {
        await loader.load();
      }
    }
  } catch (_) {
    // Fallback below will still load Inter directly from disk.
  }

  // Ensure Inter and Roboto fallback are always loaded from assets/fonts/.
  final regularFile = File('assets/fonts/InterVariable.ttf');
  final italicFile = File('assets/fonts/InterVariable-Italic.ttf');
  if (regularFile.existsSync()) {
    final regularBytes = await regularFile.readAsBytes();
    final italicBytes = italicFile.existsSync()
        ? await italicFile.readAsBytes()
        : null;

    for (final family in const ['Inter', 'Roboto', 'sans-serif']) {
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

/// Generates crisp procedural album cover PNG bytes (512x512) with synthwave /
/// editorial geometry so CoverArtView renders realistic artwork.
Future<Uint8List> _generateCoverPngBytes(
  _CoverTheme theme, {
  int variant = 0,
}) async {
  const size = 512.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // Shift hue slightly for secondary queue covers so each row looks distinct.
  Color shiftHue(Color c, double deltaDeg) {
    if (deltaDeg == 0) return c;
    final hsl = HSLColor.fromColor(c);
    return hsl.withHue((hsl.hue + deltaDeg) % 360.0).toColor();
  }

  final hueDelta = variant * 48.0;
  final primary = shiftHue(theme.primary, hueDelta);
  final secondary = shiftHue(theme.secondary, hueDelta * 0.7);
  final accent = shiftHue(theme.accent, hueDelta * 0.85);
  final deep = shiftHue(theme.deep, hueDelta * 0.4);

  // 1. Rich multi-stop background gradient.
  final bgPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(0, 0),
      const Offset(size, size),
      [deep, secondary, primary],
      const [0.0, 0.52, 1.0],
    );
  canvas.drawRect(const Rect.fromLTWH(0, 0, size, size), bgPaint);

  // 2. Soft radial glow behind the sun/orb.
  final sunCenter = Offset(
    size * (0.52 + (variant % 3 - 1) * 0.08),
    size * 0.42,
  );
  final glowPaint = Paint()
    ..shader = ui.Gradient.radial(
      sunCenter,
      size * 0.48,
      [
        accent.withValues(alpha: 0.75),
        primary.withValues(alpha: 0.35),
        Colors.transparent,
      ],
      const [0.0, 0.45, 1.0],
    );
  canvas.drawCircle(sunCenter, size * 0.48, glowPaint);

  // 3. Concentric orbital / vinyl rings.
  final ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..color = Colors.white.withValues(alpha: 0.14);
  for (var i = 1; i <= 4; i++) {
    canvas.drawCircle(sunCenter, 72.0 + i * 44.0, ringPaint);
  }

  // 4. Stylized sun / geometric centerpiece with horizontal scan cuts.
  final sunRadius = 96.0;
  final sunPaint = Paint()
    ..shader = ui.Gradient.linear(
      Offset(sunCenter.dx, sunCenter.dy - sunRadius),
      Offset(sunCenter.dx, sunCenter.dy + sunRadius),
      [const Color(0xFFFFF3C4), accent, primary],
      const [0.0, 0.48, 1.0],
    );
  canvas.drawCircle(sunCenter, sunRadius, sunPaint);

  // Subtle horizon bars across lower half of the sun.
  final cutPaint = Paint()..color = secondary.withValues(alpha: 0.85);
  for (var i = 0; i < 4; i++) {
    final y = sunCenter.dy + 22.0 + i * 18.0;
    final h = 3.5 + i * 2.2;
    canvas.drawRect(
      Rect.fromLTWH(sunCenter.dx - sunRadius - 4, y, sunRadius * 2 + 8, h),
      cutPaint,
    );
  }

  // 5. Layered mountain / skyline silhouettes along the bottom.
  final farMountain = Path()
    ..moveTo(0, size)
    ..lineTo(0, size * 0.72)
    ..lineTo(size * 0.18, size * 0.58)
    ..lineTo(size * 0.36, size * 0.69)
    ..lineTo(size * 0.58, size * 0.54)
    ..lineTo(size * 0.79, size * 0.66)
    ..lineTo(size, size * 0.56)
    ..lineTo(size, size)
    ..close();
  canvas.drawPath(
    farMountain,
    Paint()..color = deep.withValues(alpha: 0.72),
  );

  final nearMountain = Path()
    ..moveTo(0, size)
    ..lineTo(0, size * 0.82)
    ..lineTo(size * 0.24, size * 0.68)
    ..lineTo(size * 0.45, size * 0.79)
    ..lineTo(size * 0.72, size * 0.65)
    ..lineTo(size, size * 0.78)
    ..lineTo(size, size)
    ..close();
  canvas.drawPath(
    nearMountain,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, size * 0.65),
        const Offset(0, size),
        [deep.withValues(alpha: 0.94), const Color(0xFF07050F)],
      ),
  );

  // 6. Crisp diagonal light beam + subtle star specks.
  final beamPath = Path()
    ..moveTo(size * 0.08, 0)
    ..lineTo(size * 0.26, 0)
    ..lineTo(size * 0.64, size)
    ..lineTo(size * 0.46, size)
    ..close();
  canvas.drawPath(
    beamPath,
    Paint()..color = Colors.white.withValues(alpha: 0.05),
  );

  final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
  final rng = math.Random(42 + variant * 7);
  for (var i = 0; i < 28; i++) {
    final sx = rng.nextDouble() * size;
    final sy = rng.nextDouble() * size * 0.56;
    final sr = 1.0 + rng.nextDouble() * 2.0;
    canvas.drawCircle(Offset(sx, sy), sr, starPaint);
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  picture.dispose();
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return byteData!.buffer.asUint8List();
}

/// Generates a soft 64x64 blurred ambient backdrop texture for AmbiencePalette.
Future<ui.Image> _generateBlurredAmbienceImage(_CoverTheme theme) async {
  const size = 64.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  canvas.drawRect(
    const Rect.fromLTWH(0, 0, size, size),
    Paint()..color = theme.deep,
  );
  canvas.drawCircle(
    const Offset(size * 0.25, size * 0.30),
    size * 0.58,
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(size * 0.25, size * 0.30),
        size * 0.58,
        [theme.primary.withValues(alpha: 0.85), Colors.transparent],
      ),
  );
  canvas.drawCircle(
    const Offset(size * 0.78, size * 0.68),
    size * 0.62,
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(size * 0.78, size * 0.68),
        size * 0.62,
        [theme.secondary.withValues(alpha: 0.90), Colors.transparent],
      ),
  );
  canvas.drawCircle(
    const Offset(size * 0.55, size * 0.22),
    size * 0.42,
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(size * 0.55, size * 0.22),
        size * 0.42,
        [theme.accent.withValues(alpha: 0.55), Colors.transparent],
      ),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  picture.dispose();
  return image;
}

/// Realistic 64-band musical spectrum curve (strong bass, sculpted mids,
/// tapering treble) for active visualizer tiles.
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

List<Track> _buildMockQueueTracks() {
  return const [
    Track(
      id: 'trk-1',
      title: 'Midnight City (Remastered)',
      artist: 'M83 · Anthony Gonzalez',
      displayArtist: 'M83 · Anthony Gonzalez',
      album: "Hurry Up, We're Dreaming",
      albumId: 'alb-1',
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
      title: 'Wait',
      artist: 'M83',
      displayArtist: 'M83',
      album: "Hurry Up, We're Dreaming",
      albumId: 'alb-1',
      coverArt: 'cov-2',
      duration: 343,
      track: 5,
      year: 2011,
      genre: 'Dream Pop',
      bitRate: 1411,
      suffix: 'flac',
      size: 58120312,
    ),
    Track(
      id: 'trk-3',
      title: 'Resonance',
      artist: 'HOME',
      displayArtist: 'HOME',
      album: 'Odyssey',
      albumId: 'alb-2',
      coverArt: 'cov-3',
      duration: 212,
      track: 6,
      year: 2014,
      genre: 'Synthwave',
      bitRate: 1411,
      suffix: 'flac',
      size: 36104920,
    ),
    Track(
      id: 'trk-4',
      title: 'Nightcall',
      artist: 'Kavinsky',
      displayArtist: 'Kavinsky',
      album: 'OutRun',
      albumId: 'alb-3',
      coverArt: 'cov-4',
      duration: 258,
      track: 3,
      year: 2013,
      genre: 'Outrun',
      bitRate: 1411,
      suffix: 'flac',
      size: 44019288,
    ),
    Track(
      id: 'trk-5',
      title: 'A Real Hero',
      artist: 'College & Electric Youth',
      displayArtist: 'College & Electric Youth',
      album: 'Drive (Original Motion Picture Soundtrack)',
      albumId: 'alb-4',
      coverArt: 'cov-5',
      duration: 267,
      track: 4,
      year: 2011,
      genre: 'Synthpop',
      bitRate: 1411,
      suffix: 'flac',
      size: 45210811,
    ),
    Track(
      id: 'trk-6',
      title: 'Sunset',
      artist: 'The Midnight',
      displayArtist: 'The Midnight',
      album: 'Endless Summer',
      albumId: 'alb-5',
      coverArt: 'cov-6',
      duration: 276,
      track: 2,
      year: 2016,
      genre: 'Synthwave',
      bitRate: 1411,
      suffix: 'flac',
      size: 47001920,
    ),
  ];
}

List<StructuredLyrics> _buildMockSyncedLyrics() {
  return const [
    StructuredLyrics(
      displayArtist: 'M83 · Anthony Gonzalez',
      displayTitle: 'Midnight City (Remastered)',
      lang: 'en',
      synced: true,
      source: 'LRCLIB',
      lines: [
        LyricLine(start: 38000, end: 43000, value: 'Waiting in a car'),
        LyricLine(start: 44000, end: 50000, value: 'Waiting for a ride in the dark'),
        LyricLine(start: 51000, end: 57000, value: 'The night city grows'),
        LyricLine(start: 58000, end: 64000, value: 'Look and see her eyes, they glow'),
        LyricLine(start: 68000, end: 74000, value: 'Waiting in a car'),
        LyricLine(start: 75000, end: 82000, value: 'Waiting for the right time'),
        LyricLine(start: 84000, end: 92000, value: 'The city is my church'),
        LyricLine(start: 93000, end: 100000, value: 'It wraps me in the sparkling twilight'),
        LyricLine(start: 102000, end: 109000, value: 'Waiting in a car'),
        LyricLine(start: 110000, end: 117000, value: 'Waiting for a ride in the dark'),
        LyricLine(start: 118000, end: 126000, value: 'Drinking in the lounge'),
        LyricLine(start: 127000, end: 135000, value: 'Following the neon signs'),
      ],
    ),
  ];
}

List<SavedPlayerLayoutPreset> _parsePresetsFromJsonFile(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw StateError('LAYOUT_JSON_PATH does not exist: $path');
  }
  final rawText = file.readAsStringSync();
  final decoded = jsonDecode(rawText);
  final presets = <SavedPlayerLayoutPreset>[];

  if (decoded is Map<String, dynamic>) {
    final parsed = SavedPlayerLayoutPreset.fromJson(decoded);
    if (parsed == null) {
      throw StateError(
        'Failed to parse SavedPlayerLayoutPreset from JSON object in $path',
      );
    }
    presets.add(parsed);
  } else if (decoded is List) {
    for (var i = 0; i < decoded.length; i++) {
      final entry = decoded[i];
      if (entry is! Map<String, dynamic>) {
        throw StateError('Array element $i in $path is not a JSON object.');
      }
      final parsed = SavedPlayerLayoutPreset.fromJson(entry);
      if (parsed == null) {
        throw StateError(
          'Failed to parse SavedPlayerLayoutPreset at index $i in $path',
        );
      }
      presets.add(parsed);
    }
  } else {
    throw StateError(
      'LAYOUT_JSON_PATH must contain a JSON object or JSON array of presets.',
    );
  }

  if (presets.isEmpty) {
    throw StateError('No presets found in $path');
  }
  return presets;
}

String _sanitizeFilePrefix(String id) {
  return id.replaceAll(RegExp(r'[/\\]'), '_');
}

/// Realistic player shell mirroring ExpandedPlayerOverlay's header + ambience
/// backdrop around ModularWorkspaceScreen.
class _PreviewPlayerShell extends ConsumerWidget {
  const _PreviewPlayerShell({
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

void main() {
  final jsonPath = Platform.environment['LAYOUT_JSON_PATH']?.trim() ?? '';
  if (jsonPath.isEmpty) {
    test(
      'render_layout_preview_test skipped when LAYOUT_JSON_PATH is unset',
      () {},
      skip: 'Set LAYOUT_JSON_PATH to render layout PNG previews.',
    );
    return;
  }

  final outDirPath = (Platform.environment['LAYOUT_OUT_DIR']?.trim() ?? '')
          .isNotEmpty
      ? Platform.environment['LAYOUT_OUT_DIR']!.trim()
      : File(jsonPath).parent.path;
  final coverMode = Platform.environment['LAYOUT_COVER_MODE']?.trim() ?? 'warm';

  testWidgets('Render layout preset PNG previews (landscape & portrait)', (
    tester,
  ) async {
    final presets = _parsePresetsFromJsonFile(jsonPath);
    final outDir = Directory(outDirPath)..createSync(recursive: true);
    final tempDir = Directory.systemTemp.createTempSync('kikite_layout_prev_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final coverTheme = _coverThemeForMode(coverMode);
    final tracks = _buildMockQueueTracks();
    final lyrics = _buildMockSyncedLyrics();
    final visualizerBands = _buildMusicalVisualizerBands();

    late ui.Image blurredAmbienceImage;
    final coverPathsByTrackId = <String, String>{};

    await tester.runAsync(() async {
      await _loadRealFonts();
      for (var i = 0; i < tracks.length; i++) {
        final pngBytes = await _generateCoverPngBytes(coverTheme, variant: i);
        final file = File(p.join(tempDir.path, 'cover_$i.png'));
        await file.writeAsBytes(pngBytes, flush: true);
        coverPathsByTrackId[tracks[i].id] = file.path;
      }
      blurredAmbienceImage = await _generateBlurredAmbienceImage(coverTheme);
    });
    addTearDown(() => blurredAmbienceImage.dispose());

    final palette = AmbiencePalette(
      coverTheme.primary,
      coverTheme.secondary,
      blurredImage: blurredAmbienceImage,
    );

    final now = DateTime(2026, 6, 15, 20, 0);
    final offlineEntries = <String, OfflineTrackEntry>{
      for (final t in tracks)
        t.id: OfflineTrackEntry(
          track: t,
          status: DownloadTaskStatus.completed,
          localPath: '',
          coverPath: coverPathsByTrackId[t.id],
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
      serverId: 'srv-preview',
      tracks: offlineEntries,
    );

    final queueItems = [
      for (var i = 0; i < tracks.length; i++)
        QueueItem(uid: 'q-$i', track: tracks[i]),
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
      buffer: const Duration(seconds: 180),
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

    final layoutState = WorkspaceLayoutState(
      layoutsByBucket: presets.first.layoutsByBucket,
      savedPresets: presets,
      loaded: true,
      seededDefaults: true,
      seededDefaultsVersion: kCurrentSeededDefaultsVersion,
    );

    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await db.upsertServer(
        const ServerConfig(
          id: 'srv-preview',
          name: 'Onzoku Preview',
          baseUrl: 'http://127.0.0.1:4533',
          authMode: AuthMode.apiKey,
          credential: 'preview-key',
          isActive: true,
        ),
      );
    });
    addTearDown(() async => tester.runAsync(db.close));

    final fakePlayer = FakePlayerService()..supportsRealVisualizerValue = true;
    addTearDown(() async => tester.runAsync(fakePlayer.dispose));

    final errors = <String>[];
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final msg = details.exceptionAsString();
      errors.add(msg);
      // Still print for visibility.
      FlutterError.dumpErrorToConsole(details);
    };
    addTearDown(() {
      FlutterError.onError = originalOnError;
    });

    const viewports = <({String suffix, Size size})>[
      (suffix: 'landscape', size: Size(1280, 800)),
      (suffix: 'portrait', size: Size(430, 932)),
    ];

    for (var presetIndex = 0; presetIndex < presets.length; presetIndex++) {
      final preset = presets[presetIndex];
      final prefix = presetIndex == 0
          ? ''
          : '${_sanitizeFilePrefix(preset.id)}_';

      for (final vp in viewports) {
        final errorCountBefore = errors.length;
        final captureKey = GlobalKey();

        tester.view.physicalSize = vp.size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('scope-${preset.id}-${vp.suffix}'),
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              workspaceLayoutProvider.overrideWith(
                () => _StaticWorkspaceLayoutNotifier(layoutState),
              ),
              playbackProvider.overrideWith(
                () => _StaticPlaybackNotifier(playbackState),
              ),
              downloadsProvider.overrideWith(
                () => _StaticDownloadsNotifier(downloadsState),
              ),
              playerAmbiencePaletteProvider.overrideWith((ref) async => palette),
              trackLyricsProvider.overrideWith((ref, trackId) async => lyrics),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: _PreviewPlayerShell(
                captureKey: captureKey,
                preset: preset,
                palette: palette,
              ),
            ),
          ),
        );

        // Let async providers (lyrics, palette) & FileImages resolve.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Drive active visualizer bands & allow smooth attack ticks to rise.
        fakePlayer.simulateVisualizerBands(visualizerBands);
        for (var frame = 0; frame < 8; frame++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }

        // Capture PNG bytes from the RepaintBoundary.
        final outFilePath = p.join(outDir.path, '$prefix${vp.suffix}.png');
        await tester.runAsync(() async {
          final boundary =
              captureKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          image.dispose();
          final bytes = byteData!.buffer.asUint8List();
          await File(outFilePath).writeAsBytes(bytes, flush: true);
        });

        final newErrors = errors.sublist(errorCountBefore);
        // ignore: avoid_print
        print(
          '[render_layout_preview] Wrote $outFilePath '
          '(${vp.size.width.toInt()}x${vp.size.height.toInt()})'
          '${newErrors.isEmpty ? '' : ' [ERRORS: ${newErrors.length}]'}',
        );
      }
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    if (errors.isNotEmpty) {
      fail(
        'FlutterError(s) detected during layout preview render '
        '(e.g. RenderFlex overflow):\n${errors.join('\n---\n')}',
      );
    }
  });
}
