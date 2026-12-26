import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/shell.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/desktop/shortcut_bindings.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/star_rating.dart';
import '../media/bookmarks_screen.dart';
import '../player/expanded_player_screen.dart';
import '../player/player_widgets.dart';
import '../player/sonic_path_dialog.dart';
import '../sessions/sessions_sheet.dart';
import '../settings/desktop_settings_section.dart'
    as desktop_shortcuts_settings;
import '../workspace/modules/workspace_tile_colors.dart'
    show showWorkspaceEqualizerSheet;
import '../workspace/workspace_layout.dart'
    show
        isSavedPlayerLayoutId,
        kAllPlayerLayoutIds,
        playerLayoutLabel,
        workspaceLayoutProvider;

VoidCallback? _closeCommandPalette;
VoidCallback? _closeShortcutsDialog;

/// Returns whether either the Command Palette or Keyboard Shortcuts overlay is
/// currently visible.
bool get isCommandOverlayOpen =>
    _closeCommandPalette != null || _closeShortcutsDialog != null;

/// Computes a fuzzy match score for [query] against [target].
///
/// Returns `0` when [query] does not match [target]. Higher positive scores
/// indicate stronger matches (prefix > word-boundary > substring > ordered
/// subsequence).
int fuzzyMatchScore(String query, String target) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return 1;
  final t = target.toLowerCase();
  if (t.isEmpty) return 0;

  if (t == q) return 1000;
  if (t.startsWith(q)) return 800 - (t.length - q.length).clamp(0, 100);

  final substrIdx = t.indexOf(q);
  if (substrIdx >= 0) {
    final isWordStart =
        substrIdx == 0 ||
        t[substrIdx - 1] == ' ' ||
        t[substrIdx - 1] == '/' ||
        t[substrIdx - 1] == '-';
    return (isWordStart ? 600 : 400) - substrIdx.clamp(0, 100);
  }

  // Ordered subsequence fuzzy match.
  var qi = 0;
  var score = 100;
  var lastMatch = -2;
  for (var ti = 0; ti < t.length && qi < q.length; ti++) {
    if (t[ti] == q[qi]) {
      if (ti == lastMatch + 1) {
        score += 15; // consecutive character bonus
      } else if (ti == 0 || t[ti - 1] == ' ' || t[ti - 1] == '/') {
        score += 10; // word boundary bonus
      } else {
        score += 2;
      }
      lastMatch = ti;
      qi++;
    }
  }
  return qi == q.length ? score : 0;
}

/// Opens or toggles the desktop Command Palette modal (`Ctrl+K` / `Cmd+K`).
Future<void> showCommandPaletteDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  if (_closeShortcutsDialog != null) {
    _closeShortcutsDialog!();
  }
  if (_closeCommandPalette != null) {
    _closeCommandPalette!();
    return;
  }
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.brwCloseCommandPalette,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (dialogCtx, _, _) {
      _closeCommandPalette = () {
        if (dialogCtx.mounted) {
          Navigator.of(dialogCtx).pop();
        }
      };
      return CommandPaletteDialog(
        hostRef: ref,
        onClose: () {
          if (dialogCtx.mounted) {
            Navigator.of(dialogCtx).pop();
          }
        },
      );
    },
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.97, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    ),
  ).whenComplete(() {
    _closeCommandPalette = null;
  });
}

/// Opens or toggles the desktop Keyboard Shortcuts overlay (`?`).
Future<void> showKeyboardShortcutsDialog(BuildContext context) async {
  if (_closeCommandPalette != null) {
    _closeCommandPalette!();
  }
  if (_closeShortcutsDialog != null) {
    _closeShortcutsDialog!();
    return;
  }
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.brwCloseKeyboardShortcuts,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (dialogCtx, _, _) {
      _closeShortcutsDialog = () {
        if (dialogCtx.mounted) {
          Navigator.of(dialogCtx).pop();
        }
      };
      return KeyboardShortcutsDialog(
        onClose: () {
          if (dialogCtx.mounted) {
            Navigator.of(dialogCtx).pop();
          }
        },
      );
    },
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.97, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    ),
  ).whenComplete(() {
    _closeShortcutsDialog = null;
  });
}

class _PaletteAction {
  const _PaletteAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.shortcutHint,
    this.keywords = '',
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? shortcutHint;
  final String keywords;

  int matchScore(String query) {
    final sTitle = fuzzyMatchScore(query, title);
    final sSub = fuzzyMatchScore(query, subtitle);
    final sKey = keywords.isEmpty ? 0 : fuzzyMatchScore(query, keywords);
    final best = sTitle >= sSub ? sTitle : sSub;
    return best >= sKey ? best : sKey;
  }
}

/// Modal Command Palette with fuzzy-filtered quick actions and live Subsonic
/// `search3` results when typing 2+ characters.
class CommandPaletteDialog extends ConsumerStatefulWidget {
  const CommandPaletteDialog({
    super.key,
    required this.onClose,
    this.hostRef,
  });

  final VoidCallback onClose;
  final WidgetRef? hostRef;

  @override
  ConsumerState<CommandPaletteDialog> createState() =>
      _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends ConsumerState<CommandPaletteDialog> {
  final TextEditingController _ctrl = TextEditingController();
  late final FocusNode _searchFocusNode;
  final List<GlobalKey> _itemKeys = <GlobalKey>[];
  Timer? _debounce;
  int _requestSeq = 0;
  bool _loading = false;
  String? _error;
  SearchResult? _results;
  int _highlightedIndex = 0;

  List<VoidCallback> _activeActions = const [];
  String _activeQuery = '';
  GoRouter? _activeRouter;

  @override
  void initState() {
    super.initState();
    _searchFocusNode = FocusNode(onKeyEvent: _onKeyEvent);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocusNode.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  GlobalKey _itemKey(int index) {
    while (_itemKeys.length <= index) {
      _itemKeys.add(GlobalKey());
    }
    return _itemKeys[index];
  }

  void _scrollToHighlighted({required bool movingDown}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_highlightedIndex < 0 || _highlightedIndex >= _itemKeys.length) {
        return;
      }
      final ctx = _itemKeys[_highlightedIndex].currentContext;
      if (ctx != null) {
        unawaited(
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            alignmentPolicy: movingDown
                ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
                : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          ),
        );
      }
    });
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_ctrl.value.isComposingRangeValid && !_ctrl.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (event is KeyDownEvent &&
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed) &&
        key == LogicalKeyboardKey.keyK) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      if (_activeActions.isNotEmpty) {
        final next = (_highlightedIndex + 1) % _activeActions.length;
        setState(() => _highlightedIndex = next);
        _scrollToHighlighted(movingDown: next != 0);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      if (_activeActions.isNotEmpty) {
        final next =
            (_highlightedIndex - 1 + _activeActions.length) %
            _activeActions.length;
        setState(() => _highlightedIndex = next);
        _scrollToHighlighted(movingDown: next == _activeActions.length - 1);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_activeActions.isNotEmpty) {
        final idx = _highlightedIndex.clamp(0, _activeActions.length - 1);
        _activeActions[idx]();
        return KeyEventResult.handled;
      }
      if (_activeQuery.isNotEmpty && _activeRouter != null) {
        _runAndClose(
          () => _activeRouter!.go(
            '/search?q=${Uri.encodeQueryComponent(_activeQuery)}',
          ),
        );
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      ++_requestSeq;
      setState(() {
        _loading = false;
        _error = null;
        _results = null;
        _highlightedIndex = 0;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _highlightedIndex = 0;
    });
    final seq = ++_requestSeq;
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      final client = ref.read(subsonicClientProvider);
      if (client == null) {
        if (!mounted || seq != _requestSeq) return;
        setState(() {
          _loading = false;
          _results = null;
          _error = null;
        });
        return;
      }
      try {
        final musicFolderId = ref.read(selectedMusicFolderIdProvider);
        final res = await client.search3(
          q,
          artistCount: 5,
          albumCount: 5,
          songCount: 6,
          musicFolderId: musicFolderId,
        );
        if (!mounted || seq != _requestSeq) return;
        setState(() {
          _loading = false;
          _results = res;
          _highlightedIndex = 0;
        });
      } catch (e) {
        if (!mounted || seq != _requestSeq) return;
        setState(() {
          _loading = false;
          _error = context.l10n.brwSearchFailed('$e');
        });
      }
    });
  }

  void _runAndClose(VoidCallback action) {
    widget.onClose();
    action();
  }

  Future<List<Track>> _resolveAlbumTracks(
    ProviderContainer container,
    Album album,
  ) async {
    if (album.songs.isNotEmpty) return album.songs;
    try {
      final bundle = await container.read(albumDetailProvider(album.id).future);
      return bundle.album.songs;
    } catch (_) {
      return const <Track>[];
    }
  }

  Future<List<Track>> _resolveArtistTracks(
    ProviderContainer container,
    Artist artist,
  ) async {
    try {
      final bundle = await container.read(
        artistDetailProvider(artist.id).future,
      );
      final albums = bundle.artist.albums;
      final topSongs = bundle.topSongs;
      final expectedAlbumSongs = albums.fold<int>(
        0,
        (sum, a) => sum + (a.songCount > 0 ? a.songCount : a.songs.length),
      );
      if (albums.isEmpty ||
          (expectedAlbumSongs > 0 && topSongs.length >= expectedAlbumSongs)) {
        return topSongs;
      }
      final fetched = await Future.wait(
        albums.map((album) async {
          if (album.songs.isNotEmpty) return album.songs;
          try {
            final detail = await container.read(
              albumDetailProvider(album.id).future,
            );
            return detail.album.songs;
          } catch (_) {
            return const <Track>[];
          }
        }),
      );
      final seen = <String>{};
      final merged = <Track>[];
      for (final track in topSongs) {
        if (seen.add(track.id)) merged.add(track);
      }
      for (final albumTracks in fetched) {
        for (final track in albumTracks) {
          if (seen.add(track.id)) merged.add(track);
        }
      }
      return merged;
    } catch (_) {
      return const <Track>[];
    }
  }

  List<_PaletteAction> _buildQuickActions({
    required BuildContext context,
    required GoRouter router,
    required bool rightPanelOpen,
    required DesktopRightPanelTab rightPanelTab,
    required String query,
  }) {
    final l10n = context.l10n;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          hasTrack: s.hasTrack,
          currentTrack: s.currentTrack,
          playing: s.playing,
          shuffled: s.queue.shuffled,
          repeatMode: s.queue.repeatMode,
          sleepTimer: s.sleepTimer,
          playbackSpeed: s.playbackSpeed,
        ),
      ),
    );
    final srv = ref.watch(activeServerProvider);
    final isLocal = srv?.isLocal == true;
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          themeMode: s.themeMode,
          lightThemeMode: s.lightThemeMode,
          darkThemeMode: s.darkThemeMode,
          expandedPlayerLayout: s.expandedPlayerLayout,
          offlineMode: s.offlineMode,
        ),
      ),
    );
    final savedPresets = ref.watch(
      workspaceLayoutProvider.select((w) => w.savedPresets),
    );
    final ctrl = ref.read(playbackControllerProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final workspaceNotifier = ref.read(workspaceLayoutProvider.notifier);
    final rightPanelTabNotifier = ref.read(
      desktopRightPanelTabProvider.notifier,
    );
    final localScanner = ref.read(localLibraryScannerProvider);
    final modalRef = widget.hostRef ?? ref;
    final container = ProviderScope.containerOf(context, listen: false);
    final qLower = query.toLowerCase();
    final layoutChoices = <String>[
      for (final id in kAllPlayerLayoutIds)
        if (id != 'custom') id,
      for (final preset in savedPresets) preset.id,
    ];
    final currentLayoutLabel = playerLayoutLabel(
      settings.expandedPlayerLayout,
      savedPresets: savedPresets,
    );

    return <_PaletteAction>[
      _PaletteAction(
        icon: pb.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        title: l10n.palettePlayPause,
        subtitle: pb.hasTrack
            ? (pb.playing
                  ? l10n.brwPalettePauseSub
                  : l10n.brwPaletteResumeSub)
            : l10n.brwPaletteTogglePlaybackSub,
        shortcutHint: 'Space',
        keywords: 'toggle playback resume stop',
        onTap: () => _runAndClose(() => unawaited(ctrl.togglePlayPause())),
      ),
      _PaletteAction(
        icon: LucideIcons.skipForward,
        title: l10n.paletteNextTrack,
        subtitle: l10n.brwPaletteNextTrackSub,
        shortcutHint: 'Shift+→',
        keywords: 'skip forward song',
        onTap: () => _runAndClose(() => unawaited(ctrl.next())),
      ),
      _PaletteAction(
        icon: LucideIcons.skipBack,
        title: l10n.palettePreviousTrack,
        subtitle: l10n.brwPalettePrevTrackSub,
        shortcutHint: 'Shift+←',
        keywords: 'back song',
        onTap: () => _runAndClose(() => unawaited(ctrl.previous())),
      ),
      _PaletteAction(
        icon: LucideIcons.shuffle,
        title: l10n.paletteToggleShuffle,
        subtitle: pb.shuffled
            ? l10n.brwPaletteShuffleOnSub
            : l10n.brwPaletteShuffleOffSub,
        shortcutHint: 'S',
        keywords: 'random mix order',
        onTap: () => _runAndClose(() => unawaited(ctrl.toggleShuffle())),
      ),
      _PaletteAction(
        icon: LucideIcons.repeat,
        title: l10n.paletteCycleRepeat,
        subtitle: l10n.brwPaletteCurrentValue(pb.repeatMode.label),
        shortcutHint: 'R',
        keywords: 'loop repeat one all',
        onTap: () => _runAndClose(() => unawaited(ctrl.cycleRepeatMode())),
      ),
      if (pb.sleepTimer.isActive)
        _PaletteAction(
          icon: LucideIcons.timerOff,
          title: l10n.paletteCancelSleepTimer,
          subtitle: l10n.brwPaletteActiveValue(
            pb.sleepTimer.formattedRemaining,
          ),
          keywords: 'sleep timer off stop',
          onTap: () => _runAndClose(ctrl.cancelSleepTimer),
        )
      else
        _PaletteAction(
          icon: LucideIcons.moon,
          title: l10n.brwPaletteSleepTimer30m,
          subtitle: l10n.brwPaletteSleepTimer30mSub,
          keywords: 'bedtime sleep timer countdown',
          onTap: () => _runAndClose(
            () => ctrl.setSleepTimer(const Duration(minutes: 30)),
          ),
        ),
      _PaletteAction(
        icon: LucideIcons.gauge,
        title: l10n.brwPaletteSleepAndSpeed,
        subtitle: l10n.brwPaletteSpeedAndSleepSub(
          formatPlaybackSpeed(pb.playbackSpeed),
          pb.sleepTimer.isActive
              ? pb.sleepTimer.formattedRemaining
              : l10n.ambienceOff,
        ),
        keywords: 'rate tempo speed sleep timer bedtime',
        onTap: () => _runAndClose(() {
          final navCtx = rootNavigatorKey.currentContext;
          if (navCtx != null && navCtx.mounted) {
            unawaited(showSleepAndSpeedSheet(navCtx, modalRef));
          }
        }),
      ),
      _PaletteAction(
        icon: LucideIcons.slidersHorizontal,
        title: l10n.playerEqualizer,
        subtitle: l10n.brwPaletteEqSub,
        keywords: 'eq audio sound bass treble frequencies',
        onTap: () => _runAndClose(() {
          final navCtx = rootNavigatorKey.currentContext;
          if (navCtx != null && navCtx.mounted) {
            unawaited(showWorkspaceEqualizerSheet(navCtx, modalRef));
          }
        }),
      ),
      if (srv != null && !isLocal)
        _PaletteAction(
          icon: LucideIcons.radio,
          title: l10n.brwPaletteListeningSessions,
          subtitle: l10n.brwPaletteListeningSessionsSub,
          keywords: 'listen along party group session sync',
          onTap: () => _runAndClose(() {
            final navCtx = rootNavigatorKey.currentContext;
            if (navCtx != null && navCtx.mounted) {
              unawaited(showSessionsSheet(navCtx, modalRef));
            }
          }),
        ),
      if (srv?.isOnzoku == true)
        _PaletteAction(
          icon: LucideIcons.route,
          title: l10n.brwPaletteSonicPath,
          subtitle: l10n.brwPaletteSonicPathSub,
          keywords: 'sonic path acoustic bridge transition dj mix',
          onTap: () => _runAndClose(() {
            final navCtx = rootNavigatorKey.currentContext;
            if (navCtx != null && navCtx.mounted) {
              unawaited(
                showSonicPathDialog(
                  navCtx,
                  modalRef,
                  startTrack: pb.currentTrack,
                ),
              );
            }
          }),
        ),
      _PaletteAction(
        icon: LucideIcons.house,
        title: l10n.paletteGoHome,
        subtitle: l10n.brwPaletteGoHomeSub,
        keywords: 'home feed dashboard',
        onTap: () => _runAndClose(() => router.go('/')),
      ),
      _PaletteAction(
        icon: LucideIcons.library,
        title: l10n.paletteGoLibrary,
        subtitle: l10n.brwPaletteGoLibrarySub,
        keywords: 'albums artists tracks genres decades folders music',
        onTap: () => _runAndClose(() => router.go('/library')),
      ),
      _PaletteAction(
        icon: LucideIcons.listMusic,
        title: l10n.paletteGoPlaylists,
        subtitle: l10n.brwPaletteGoPlaylistsSub,
        keywords: 'playlists collections',
        onTap: () => _runAndClose(() => router.go('/library?tab=playlists')),
      ),
      _PaletteAction(
        icon: LucideIcons.download,
        title: l10n.paletteGoDownloads,
        subtitle: l10n.brwPaletteGoDownloadsSub,
        keywords: 'offline cached downloads',
        onTap: () => _runAndClose(() => router.go('/downloads')),
      ),
      _PaletteAction(
        icon: settings.offlineMode ? LucideIcons.cloud : LucideIcons.cloudOff,
        title: settings.offlineMode
            ? l10n.brwPaletteDisableOfflineMode
            : l10n.brwPaletteEnableOfflineMode,
        subtitle: settings.offlineMode
            ? l10n.brwPaletteDisableOfflineSub
            : l10n.brwPaletteEnableOfflineSub,
        keywords: 'offline mode toggle airplane disconnect local cache',
        onTap: () => _runAndClose(() {
          unawaited(settingsNotifier.setOfflineMode(!settings.offlineMode));
        }),
      ),
      if (!kIsWeb)
        _PaletteAction(
          icon: LucideIcons.fileAudio,
          title: l10n.brwPaletteOpenLocalAudio,
          subtitle: l10n.brwPaletteOpenLocalAudioSub,
          keywords: 'open local file audio disk play mp3 flac opus wav',
          onTap: () => _runAndClose(() {
            unawaited(() async {
              final files = await openFiles(
                acceptedTypeGroups: [
                  XTypeGroup(
                    label: l10n.brwAudioFilesType,
                    extensions: PlaybackController
                        .supportedLocalAudioExtensions
                        .toList(),
                  ),
                ],
              );
              final paths = [
                for (final f in files)
                  if (f.path.trim().isNotEmpty) f.path.trim(),
              ];
              if (paths.isNotEmpty) {
                await ctrl.playLocalFiles(paths);
              }
            }());
          }),
        ),
      _PaletteAction(
        icon: LucideIcons.chartColumn,
        title: l10n.navListeningStats,
        subtitle: l10n.brwPaletteStatsSub,
        keywords: 'stats analytics recap wrapped history plays',
        onTap: () => _runAndClose(() => unawaited(router.push('/stats'))),
      ),
      _PaletteAction(
        icon: LucideIcons.history,
        title: l10n.brwPalettePlayHistory,
        subtitle: l10n.brwPalettePlayHistorySub,
        keywords: 'history scrobbles played recent timeline log',
        onTap: () => _runAndClose(() => unawaited(router.push('/history'))),
      ),
      if (isLocal && !kIsWeb) ...[
        _PaletteAction(
          icon: LucideIcons.refreshCw,
          title: l10n.brwPaletteRescanLocalLibrary,
          subtitle: l10n.brwPaletteRescanLocalLibrarySub,
          keywords: 'rescan scan local library folders refresh index',
          onTap: () => _runAndClose(() => unawaited(localScanner.scanAll())),
        ),
        _PaletteAction(
          icon: LucideIcons.folderOpen,
          title: l10n.brwPaletteLocalMusicFolders,
          subtitle: l10n.brwPaletteLocalMusicFoldersSub,
          keywords: 'local music folders settings directory manage',
          onTap: () => _runAndClose(() => unawaited(router.push('/settings'))),
        ),
      ],
      if (!isLocal) ...[
        _PaletteAction(
          icon: LucideIcons.activity,
          title: l10n.brwPaletteLiveServerActivity,
          subtitle: l10n.brwPaletteLiveServerActivitySub,
          keywords: 'live activity now playing listeners server stream',
          onTap: () => _runAndClose(() => unawaited(router.push('/activity'))),
        ),
        _PaletteAction(
          icon: LucideIcons.bookmark,
          title: l10n.paletteBookmarks,
          subtitle: l10n.brwPaletteBookmarksSub,
          keywords: 'bookmarks saved positions resume timestamps',
          onTap: () => _runAndClose(() => unawaited(router.push('/bookmarks'))),
        ),
        if (srv != null &&
            pb.currentTrack != null &&
            !pb.currentTrack!.id.startsWith('radio:'))
          _PaletteAction(
            icon: LucideIcons.bookmarkPlus,
            title: l10n.brwPaletteSaveBookmark,
            subtitle: l10n.brwPaletteSaveBookmarkSub(pb.currentTrack!.title),
            keywords: 'save bookmark position timestamp note',
            onTap: () => _runAndClose(() {
              final navCtx = rootNavigatorKey.currentContext;
              final current = container.read(playbackProvider);
              final activeTrack = current.currentTrack;
              if (navCtx != null && navCtx.mounted && activeTrack != null) {
                unawaited(
                  showSaveBookmarkDialog(
                    navCtx,
                    modalRef,
                    track: activeTrack,
                    position: current.position,
                  ),
                );
              }
            }),
          ),
        _PaletteAction(
          icon: LucideIcons.radio,
          title: l10n.radioTitle,
          subtitle: l10n.brwPaletteRadioSub,
          keywords: 'radio stations live streams broadcast',
          onTap: () => _runAndClose(() => unawaited(router.push('/radio'))),
        ),
        _PaletteAction(
          icon: LucideIcons.podcast,
          title: l10n.podcastsTitle,
          subtitle: l10n.brwPalettePodcastsSub,
          keywords: 'podcasts episodes rss channels feeds',
          onTap: () => _runAndClose(() => unawaited(router.push('/podcasts'))),
        ),
      ],
      if (srv?.isOnzoku == true)
        _PaletteAction(
          icon: LucideIcons.server,
          title: l10n.settingsOnzokuManager,
          subtitle: l10n.brwPaletteOnzokuManagerSub,
          keywords: 'onzoku manager keys shares federation',
          onTap: () => _runAndClose(() => unawaited(router.push('/onzoku'))),
        ),
      if (srv?.canOpenAdmin == true)
        _PaletteAction(
          icon: LucideIcons.shieldCheck,
          title: l10n.brwPaletteServerAdmin,
          subtitle: l10n.brwPaletteServerAdminSub,
          keywords: 'admin server settings management transcode',
          onTap: () => _runAndClose(() => unawaited(router.push('/admin'))),
        ),
      _PaletteAction(
        icon: LucideIcons.layoutTemplate,
        title: l10n.brwPalettePlayerLayoutEditor,
        subtitle: l10n.brwPalettePlayerLayoutEditorSub,
        keywords: 'player layout editor modular workspace customize',
        onTap: () =>
            _runAndClose(() => unawaited(router.push('/player-layout'))),
      ),
      _PaletteAction(
        icon: LucideIcons.settings,
        title: l10n.paletteGoSettings,
        subtitle: l10n.brwPaletteGoSettingsSub,
        keywords: 'preferences config options',
        onTap: () => _runAndClose(() => unawaited(router.push('/settings'))),
      ),
      _PaletteAction(
        icon: LucideIcons.sunMoon,
        title: l10n.brwPaletteToggleLightDark,
        subtitle: l10n.brwPaletteCurrentValue(settings.themeMode.label),
        keywords: 'theme appearance light dark mode',
        onTap: () => _runAndClose(() {
          final isLight = settings.themeMode == AppThemeMode.light ||
              settings.themeMode == AppThemeMode.materialYou;
          final next = isLight
              ? settings.darkThemeMode
              : settings.lightThemeMode;
          unawaited(settingsNotifier.setTheme(next));
        }),
      ),
      _PaletteAction(
        icon: LucideIcons.palette,
        title: l10n.paletteCycleTheme,
        subtitle: l10n.brwPaletteCurrentValue(settings.themeMode.label),
        keywords: 'theme palette color scheme',
        onTap: () => _runAndClose(() {
          final modes = AppThemeMode.values;
          final nextIdx = (modes.indexOf(settings.themeMode) + 1) % modes.length;
          unawaited(settingsNotifier.setTheme(modes[nextIdx]));
        }),
      ),
      if (qLower.contains('theme'))
        for (final mode in AppThemeMode.values)
          _PaletteAction(
            icon: LucideIcons.palette,
            title: l10n.brwPaletteThemePrefix(mode.label),
            subtitle: mode.id == settings.themeMode.id
                ? l10n.brwPaletteActiveTheme
                : (mode.subtitle ?? l10n.brwPaletteSwitchColorTheme),
            keywords: 'theme appearance ${mode.id}',
            onTap: () =>
                _runAndClose(() => unawaited(settingsNotifier.setTheme(mode))),
          ),
      _PaletteAction(
        icon: LucideIcons.layers,
        title: l10n.paletteCycleLayout,
        subtitle: l10n.brwPaletteCurrentValue(currentLayoutLabel),
        keywords: 'layout player preset switch workspace',
        onTap: () => _runAndClose(() {
          final curIdx = layoutChoices.indexOf(settings.expandedPlayerLayout);
          final nextId =
              layoutChoices[(curIdx + 1) % layoutChoices.length];
          if (isSavedPlayerLayoutId(nextId)) {
            workspaceNotifier.applySavedPreset(nextId);
          }
          unawaited(settingsNotifier.setExpandedPlayerLayout(nextId));
        }),
      ),
      if (qLower.contains('layout'))
        for (final id in layoutChoices)
          _PaletteAction(
            icon: LucideIcons.layers,
            title: l10n.brwPaletteLayoutPrefix(
              playerLayoutLabel(id, savedPresets: savedPresets),
            ),
            subtitle: id == settings.expandedPlayerLayout
                ? l10n.brwPaletteActiveLayout
                : l10n.brwPaletteSwitchNowPlayingLayout,
            keywords: 'layout player preset',
            onTap: () => _runAndClose(() {
              if (isSavedPlayerLayoutId(id)) {
                workspaceNotifier.applySavedPreset(id);
              }
              unawaited(settingsNotifier.setExpandedPlayerLayout(id));
            }),
          ),
      _PaletteAction(
        icon: LucideIcons.listVideo,
        title: l10n.brwPaletteOpenQueue,
        subtitle: l10n.brwPaletteOpenQueueSub,
        shortcutHint: 'Q',
        keywords: 'up next queue panel',
        onTap: () => _runAndClose(() {
          rightPanelTabNotifier.select(DesktopRightPanelTab.queue);
          unawaited(settingsNotifier.setRightPanelOpen(true));
        }),
      ),
      _PaletteAction(
        icon: LucideIcons.micVocal,
        title: l10n.brwPaletteToggleLyrics,
        subtitle:
            rightPanelOpen && rightPanelTab == DesktopRightPanelTab.lyrics
            ? l10n.brwPaletteHideLyricsSub
            : l10n.brwPaletteOpenLyricsSub,
        keywords: 'synced lyrics panel',
        onTap: () => _runAndClose(() {
          if (rightPanelOpen && rightPanelTab == DesktopRightPanelTab.lyrics) {
            unawaited(settingsNotifier.setRightPanelOpen(false));
          } else {
            rightPanelTabNotifier.select(DesktopRightPanelTab.lyrics);
            unawaited(settingsNotifier.setRightPanelOpen(true));
          }
        }),
      ),
      _PaletteAction(
        icon: LucideIcons.keyboard,
        title: l10n.paletteKeyboardShortcuts,
        subtitle: l10n.brwPaletteShortcutsSub,
        shortcutHint: '?',
        keywords: 'hotkeys keybindings help',
        onTap: () => _runAndClose(() {
          final navCtx = rootNavigatorKey.currentContext;
          if (navCtx != null && navCtx.mounted) {
            unawaited(showKeyboardShortcutsDialog(navCtx));
          }
        }),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final query = _ctrl.text.trim();
    final router = ref.read(routerProvider);
    final rightPanelOpen = ref.watch(
      settingsProvider.select((s) => s.rightPanelOpen),
    );
    final rightPanelTab = ref.watch(desktopRightPanelTabProvider);

    final actions = <VoidCallback>[];
    final body = _buildBody(
      context: context,
      query: query,
      router: router,
      rightPanelOpen: rightPanelOpen,
      rightPanelTab: rightPanelTab,
      actionsOut: actions,
    );
    _activeActions = actions;
    _activeQuery = query;
    _activeRouter = router;

    return Focus(
      onKeyEvent: _onKeyEvent,
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Material(
            color: c.elevated,
            elevation: 24,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              side: BorderSide(color: c.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                    child: Row(
                      children: [
                        Icon(LucideIcons.search, size: 18, color: c.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _ctrl,
                            focusNode: _searchFocusNode,
                            autofocus: true,
                            onChanged: _onQueryChanged,
                            onSubmitted: (v) {
                              if (_activeActions.isNotEmpty) {
                                final idx = _highlightedIndex.clamp(
                                  0,
                                  _activeActions.length - 1,
                                );
                                _activeActions[idx]();
                                return;
                              }
                              final q = v.trim();
                              if (q.isEmpty) return;
                              _runAndClose(
                                () => router.go(
                                  '/search?q=${Uri.encodeQueryComponent(q)}',
                                ),
                              );
                            },
                            style: TextStyle(fontSize: 15, color: c.text),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: l10n.brwPaletteSearchHint,
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: c.faint,
                              ),
                            ),
                          ),
                        ),
                        if (query.isNotEmpty)
                          IconButton(
                            tooltip: l10n.commonClear,
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              _ctrl.clear();
                              _onQueryChanged('');
                            },
                            icon: Icon(LucideIcons.x, size: 15, color: c.dim),
                          ),
                        _KeycapBadge(
                          label: 'ESC',
                          tooltip: l10n.brwCloseEsc,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                  ),
                  Divider(color: c.line, height: 1),
                  Flexible(child: body),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required String query,
    required GoRouter router,
    required bool rightPanelOpen,
    required DesktopRightPanelTab rightPanelTab,
    required List<VoidCallback> actionsOut,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final allQuickActions = _buildQuickActions(
      context: context,
      router: router,
      rightPanelOpen: rightPanelOpen,
      rightPanelTab: rightPanelTab,
      query: query,
    );

    final matchedActions = query.isEmpty
        ? allQuickActions
        : ([
              for (final a in allQuickActions)
                (action: a, score: a.matchScore(query)),
            ]
                .where((e) => e.score > 0)
                .toList()
              ..sort((a, b) => b.score.compareTo(a.score)))
            .map((e) => e.action)
            .toList(growable: false);

    final res = query.length >= 2 ? _results : null;
    final hasSearchResults = res != null && !res.isEmpty;
    final showViewAll = query.length >= 2;

    final totalCount =
        matchedActions.length +
        (res?.songs.length ?? 0) +
        (res?.albums.length ?? 0) +
        (res?.artists.length ?? 0) +
        (showViewAll ? 1 : 0);

    if (query.isNotEmpty &&
        matchedActions.isEmpty &&
        !hasSearchResults &&
        !_loading &&
        _error == null &&
        !showViewAll) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Text(
          l10n.brwNoMatchingActionsFor(query),
          style: TextStyle(color: c.dim, fontSize: 13),
        ),
      );
    }

    final activeIdx = totalCount > 0
        ? _highlightedIndex.clamp(0, totalCount - 1)
        : 0;
    final children = <Widget>[];
    var itemIndex = 0;

    if (matchedActions.isNotEmpty) {
      children.add(_PaletteSectionLabel(l10n.brwSectionQuickActions));
      for (final action in matchedActions) {
        final idx = itemIndex++;
        actionsOut.add(action.onTap);
        children.add(
          _PaletteActionTile(
            key: _itemKey(idx),
            icon: action.icon,
            title: action.title,
            subtitle: action.subtitle,
            shortcutHint: action.shortcutHint,
            highlighted: idx == activeIdx,
            onTap: action.onTap,
          ),
        );
      }
    }

    if (query.length >= 2) {
      if (_loading) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ),
          ),
        );
      } else if (_error != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              _error!,
              style: TextStyle(color: c.err, fontSize: 12.5),
            ),
          ),
        );
      } else if (res != null && !res.isEmpty) {
        if (res.songs.isNotEmpty) {
          children.add(_PaletteSectionLabel(l10n.brwSectionTracks));
          final ctrl = ref.read(playbackControllerProvider);
          for (var songIdx = 0; songIdx < res.songs.length; songIdx++) {
            final track = res.songs[songIdx];
            final idx = itemIndex++;
            void onTap() => _runAndClose(
              () => unawaited(ctrl.playTrack(track)),
            );
            Future<void> openTrackMenu(Offset globalPos) =>
                showTrackContextMenuAt(
                  context: context,
                  ref: ref,
                  track: track,
                  globalPos: globalPos,
                  trackList: res.songs,
                  listIndex: songIdx,
                  includeAlbumAction: true,
                  onNavigateAway: widget.onClose,
                );
            actionsOut.add(onTap);
            children.add(
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onSecondaryTapDown: (d) =>
                    unawaited(openTrackMenu(d.globalPosition)),
                onLongPressStart: (d) =>
                    unawaited(openTrackMenu(d.globalPosition)),
                child: ListTile(
                  key: _itemKey(idx),
                  dense: true,
                  selected: idx == activeIdx,
                  selectedTileColor: c.accentDim,
                  leading: CoverArtView(
                    coverIdOrUrl: trackCoverId(track),
                    size: 36,
                    radius: 6,
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: c.text,
                          ),
                        ),
                      ),
                      if (track.isExplicit) ...[
                        const SizedBox(width: 5),
                        const ExplicitBadge(compact: true),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    track.formattedArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PaletteQuickIconButton(
                        icon: LucideIcons.listStart,
                        tooltip: l10n.actionPlayNext,
                        flashCheck: true,
                        onPressed: () => unawaited(ctrl.playNext([track])),
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.listPlus,
                        tooltip: l10n.actionAddToQueue,
                        flashCheck: true,
                        onPressed: () => unawaited(ctrl.addToQueue([track])),
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.radio,
                        tooltip: l10n.actionStartRadio,
                        onPressed: () => _runAndClose(
                          () => unawaited(
                            ctrl.startRadio(track, fallbackPool: res.songs),
                          ),
                        ),
                      ),
                      Builder(
                        builder: (btnCtx) => _PaletteQuickIconButton(
                          icon: LucideIcons.ellipsisVertical,
                          tooltip: l10n.brwMoreOptions,
                          onPressed: () {
                            final box =
                                btnCtx.findRenderObject() as RenderBox?;
                            final pos = box != null
                                ? box.localToGlobal(
                                    box.size.center(Offset.zero),
                                  )
                                : Offset.zero;
                            unawaited(openTrackMenu(pos));
                          },
                        ),
                      ),
                    ],
                  ),
                  onTap: onTap,
                ),
              ),
            );
          }
        }

        if (res.albums.isNotEmpty) {
          children.add(_PaletteSectionLabel(l10n.searchAlbums.toUpperCase()));
          final ctrl = ref.read(playbackControllerProvider);
          final container = ProviderScope.containerOf(context, listen: false);
          for (final album in res.albums) {
            final idx = itemIndex++;
            void onTap() => _runAndClose(
              () => unawaited(
                router.push('/album/${Uri.encodeComponent(album.id)}'),
              ),
            );
            Future<void> openAlbumMenu(Offset globalPos) =>
                showAlbumContextMenu(
                  context,
                  ref,
                  album,
                  globalPos,
                  onNavigateAway: widget.onClose,
                );
            actionsOut.add(onTap);
            children.add(
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onSecondaryTapDown: (d) =>
                    unawaited(openAlbumMenu(d.globalPosition)),
                onLongPressStart: (d) =>
                    unawaited(openAlbumMenu(d.globalPosition)),
                child: ListTile(
                  key: _itemKey(idx),
                  dense: true,
                  selected: idx == activeIdx,
                  selectedTileColor: c.accentDim,
                  leading: CoverArtView(
                    coverIdOrUrl: album.coverArt,
                    size: 36,
                    radius: 6,
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          album.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: c.text,
                          ),
                        ),
                      ),
                      if (album.isExplicit) ...[
                        const SizedBox(width: 5),
                        const ExplicitBadge(compact: true),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    album.formattedArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PaletteQuickIconButton(
                        icon: LucideIcons.play,
                        tooltip: l10n.brwPlayAlbum,
                        onPressed: () {
                          final tracksFuture = _resolveAlbumTracks(
                            container,
                            album,
                          );
                          _runAndClose(() {
                            unawaited(() async {
                              final tracks = await tracksFuture;
                              if (tracks.isNotEmpty) {
                                await ctrl.playTracks(tracks, startIndex: 0);
                              }
                            }());
                          });
                        },
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.listStart,
                        tooltip: l10n.actionPlayNext,
                        flashCheck: true,
                        onPressed: () {
                          unawaited(() async {
                            final tracks = await _resolveAlbumTracks(
                              container,
                              album,
                            );
                            if (tracks.isNotEmpty) {
                              await ctrl.playNext(tracks);
                            }
                          }());
                        },
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.listPlus,
                        tooltip: l10n.actionAddToQueue,
                        flashCheck: true,
                        onPressed: () {
                          unawaited(() async {
                            final tracks = await _resolveAlbumTracks(
                              container,
                              album,
                            );
                            if (tracks.isNotEmpty) {
                              await ctrl.addToQueue(tracks);
                            }
                          }());
                        },
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.radio,
                        tooltip: l10n.actionStartRadio,
                        onPressed: () {
                          final tracksFuture = _resolveAlbumTracks(
                            container,
                            album,
                          );
                          _runAndClose(() {
                            unawaited(() async {
                              final tracks = await tracksFuture;
                              if (tracks.isNotEmpty) {
                                await ctrl.startRadio(
                                  tracks.first,
                                  fallbackPool: tracks,
                                );
                              }
                            }());
                          });
                        },
                      ),
                      Builder(
                        builder: (btnCtx) => _PaletteQuickIconButton(
                          icon: LucideIcons.ellipsisVertical,
                          tooltip: l10n.brwMoreOptions,
                          onPressed: () {
                            final box =
                                btnCtx.findRenderObject() as RenderBox?;
                            final pos = box != null
                                ? box.localToGlobal(
                                    box.size.center(Offset.zero),
                                  )
                                : Offset.zero;
                            unawaited(openAlbumMenu(pos));
                          },
                        ),
                      ),
                    ],
                  ),
                  onTap: onTap,
                ),
              ),
            );
          }
        }

        if (res.artists.isNotEmpty) {
          children.add(_PaletteSectionLabel(l10n.searchArtists.toUpperCase()));
          final ctrl = ref.read(playbackControllerProvider);
          final container = ProviderScope.containerOf(context, listen: false);
          for (final artist in res.artists) {
            final idx = itemIndex++;
            void onTap() => _runAndClose(
              () => unawaited(
                router.push('/artist/${Uri.encodeComponent(artist.id)}'),
              ),
            );
            Future<void> openArtistMenu(Offset globalPos) =>
                showArtistContextMenu(
                  context,
                  ref,
                  artist,
                  globalPos,
                  onNavigateAway: widget.onClose,
                );
            actionsOut.add(onTap);
            children.add(
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onSecondaryTapDown: (d) =>
                    unawaited(openArtistMenu(d.globalPosition)),
                onLongPressStart: (d) =>
                    unawaited(openArtistMenu(d.globalPosition)),
                child: ListTile(
                  key: _itemKey(idx),
                  dense: true,
                  selected: idx == activeIdx,
                  selectedTileColor: c.accentDim,
                  leading: CoverArtView(
                    coverIdOrUrl: artist.preferredCoverId,
                    size: 36,
                    radius: 18,
                  ),
                  title: Text(
                    artist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.text,
                    ),
                  ),
                  subtitle: Text(
                    artist.albumCount > 0
                        ? l10n.albumCountLabel(artist.albumCount)
                        : l10n.librarySortArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PaletteQuickIconButton(
                        icon: LucideIcons.play,
                        tooltip: l10n.brwPlayTopSongs,
                        onPressed: () {
                          final tracksFuture = _resolveArtistTracks(
                            container,
                            artist,
                          );
                          _runAndClose(() {
                            unawaited(() async {
                              final tracks = await tracksFuture;
                              if (tracks.isNotEmpty) {
                                await ctrl.playTracks(tracks, startIndex: 0);
                              }
                            }());
                          });
                        },
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.listPlus,
                        tooltip: l10n.brwAddTopSongsToQueue,
                        flashCheck: true,
                        onPressed: () {
                          unawaited(() async {
                            final tracks = await _resolveArtistTracks(
                              container,
                              artist,
                            );
                            if (tracks.isNotEmpty) {
                              await ctrl.addToQueue(tracks);
                            }
                          }());
                        },
                      ),
                      _PaletteQuickIconButton(
                        icon: LucideIcons.radio,
                        tooltip: l10n.brwStartArtistRadio,
                        onPressed: () {
                          final tracksFuture = _resolveArtistTracks(
                            container,
                            artist,
                          );
                          _runAndClose(() {
                            unawaited(() async {
                              final tracks = await tracksFuture;
                              if (tracks.isNotEmpty) {
                                await ctrl.startRadio(
                                  tracks.first,
                                  fallbackPool: tracks,
                                );
                              }
                            }());
                          });
                        },
                      ),
                      Builder(
                        builder: (btnCtx) => _PaletteQuickIconButton(
                          icon: LucideIcons.ellipsisVertical,
                          tooltip: l10n.brwMoreOptions,
                          onPressed: () {
                            final box =
                                btnCtx.findRenderObject() as RenderBox?;
                            final pos = box != null
                                ? box.localToGlobal(
                                    box.size.center(Offset.zero),
                                  )
                                : Offset.zero;
                            unawaited(openArtistMenu(pos));
                          },
                        ),
                      ),
                    ],
                  ),
                  onTap: onTap,
                ),
              ),
            );
          }
        }
      } else if (matchedActions.isEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Text(
              l10n.brwNoMatchesFor(query),
              style: TextStyle(color: c.dim, fontSize: 13),
            ),
          ),
        );
      }

      if (showViewAll) {
        if (children.isNotEmpty) {
          children.add(Divider(color: c.line, height: 12));
        }
        final viewAllIdx = itemIndex++;
        void onViewAll() => _runAndClose(
          () => router.go('/search?q=${Uri.encodeQueryComponent(query)}'),
        );
        actionsOut.add(onViewAll);
        children.add(
          ListTile(
            key: _itemKey(viewAllIdx),
            dense: true,
            selected: viewAllIdx == activeIdx,
            selectedTileColor: c.accentDim,
            leading: Icon(LucideIcons.search, size: 16, color: c.accent),
            title: Text(
              l10n.brwViewAllResultsFor(query),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: c.accent,
              ),
            ),
            onTap: onViewAll,
          ),
        );
      }
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: children,
    );
  }
}

class _PaletteSectionLabel extends StatelessWidget {
  const _PaletteSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _PaletteQuickIconButton extends StatefulWidget {
  const _PaletteQuickIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.flashCheck = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool flashCheck;

  @override
  State<_PaletteQuickIconButton> createState() =>
      _PaletteQuickIconButtonState();
}

class _PaletteQuickIconButtonState extends State<_PaletteQuickIconButton> {
  bool _confirmed = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    widget.onPressed();
    if (!widget.flashCheck) return;
    _resetTimer?.cancel();
    setState(() => _confirmed = true);
    _resetTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _confirmed = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: widget.tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 28, height: 28),
      iconSize: 15,
      color: _confirmed ? c.accent : c.dim,
      hoverColor: c.accentDim,
      onPressed: _handleTap,
      icon: Icon(_confirmed ? LucideIcons.check : widget.icon, size: 15),
    );
  }
}

class _PaletteActionTile extends StatelessWidget {
  const _PaletteActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.shortcutHint,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? shortcutHint;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      dense: true,
      selected: highlighted,
      selectedTileColor: c.accentDim,
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: highlighted ? c.accentLine : c.line),
        ),
        child: Icon(icon, size: 15, color: c.accent),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11.5, color: c.dim),
      ),
      trailing: shortcutHint == null
          ? null
          : _KeycapBadge(label: shortcutHint!),
      onTap: onTap,
    );
  }
}

class _KeycapBadge extends StatelessWidget {
  const _KeycapBadge({required this.label, this.tooltip, this.onTap});

  final String label;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final badge = Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(5),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: c.dim,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
    if (tooltip == null) return badge;
    return Tooltip(message: tooltip!, child: badge);
  }
}

class _ShortcutRowData {
  const _ShortcutRowData(this.keys, this.description);

  final String keys;
  final String description;
}

/// Modal overlay listing all Kikite desktop keyboard shortcuts (`?`).
class KeyboardShortcutsDialog extends ConsumerStatefulWidget {
  const KeyboardShortcutsDialog({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  ConsumerState<KeyboardShortcutsDialog> createState() =>
      _KeyboardShortcutsDialogState();
}

class _KeyboardShortcutsDialogState
    extends ConsumerState<KeyboardShortcutsDialog> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.question ||
        event.character == '?' ||
        (key == LogicalKeyboardKey.slash &&
            HardwareKeyboard.instance.isShiftPressed)) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final bindings = ref.watch(
      settingsProvider.select((s) => s.shortcutBindings),
    );
    String label(ShortcutAction a) => bindings.comboFor(a).displayLabel;

    final playbackShortcuts = <_ShortcutRowData>[
      _ShortcutRowData(label(ShortcutAction.playPause), l10n.palettePlayPause),
      _ShortcutRowData(
        '${label(ShortcutAction.seekBackward)} / ${label(ShortcutAction.seekForward)}',
        l10n.brwShortcutSeek5s,
      ),
      _ShortcutRowData(
        '${label(ShortcutAction.seekBackwardLong)} / ${label(ShortcutAction.seekForwardLong)}',
        l10n.brwShortcutSeek10s,
      ),
      _ShortcutRowData(
        '${label(ShortcutAction.previousTrack)} / ${label(ShortcutAction.nextTrack)}',
        l10n.brwShortcutPrevNextTrack,
      ),
      _ShortcutRowData(
        '${label(ShortcutAction.volumeUp)} / ${label(ShortcutAction.volumeDown)}',
        l10n.brwShortcutVolume5,
      ),
      _ShortcutRowData(
        label(ShortcutAction.toggleMute),
        l10n.brwShortcutMuteUnmute,
      ),
      _ShortcutRowData(
        label(ShortcutAction.toggleShuffle),
        l10n.brwShortcutToggleShuffle,
      ),
      _ShortcutRowData(
        label(ShortcutAction.cycleRepeat),
        l10n.brwShortcutCycleRepeat,
      ),
      _ShortcutRowData(
        label(ShortcutAction.toggleStar),
        l10n.brwShortcutStarTrack,
      ),
      _ShortcutRowData(
        label(ShortcutAction.toggleLyrics),
        l10n.brwShortcutToggleLyrics,
      ),
      _ShortcutRowData(
        label(ShortcutAction.openTrackInfo),
        l10n.brwShortcutTrackInfo,
      ),
    ];

    final navigationShortcuts = <_ShortcutRowData>[
      _ShortcutRowData(
        label(ShortcutAction.commandPalette),
        l10n.brwShortcutOpenPalette,
      ),
      _ShortcutRowData(
        label(ShortcutAction.focusSearch),
        l10n.brwShortcutFocusSearch,
      ),
      _ShortcutRowData('/', l10n.brwShortcutGoToSearch),
      _ShortcutRowData(
        label(ShortcutAction.toggleQueue),
        l10n.brwShortcutToggleQueueLyrics,
      ),
      _ShortcutRowData(
        label(ShortcutAction.toggleExpandedPlayer),
        l10n.brwShortcutToggleExpandedPlayer,
      ),
      _ShortcutRowData('Alt + ← / →', l10n.brwShortcutNavBackForward),
      _ShortcutRowData('Esc', l10n.brwShortcutCloseOverlay),
      _ShortcutRowData('?', l10n.brwShortcutShowShortcuts),
    ];

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Material(
            color: c.elevated,
            elevation: 24,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              side: BorderSide(color: c.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 580),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                    child: Row(
                      children: [
                        Icon(LucideIcons.keyboard, size: 18, color: c.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.paletteKeyboardShortcuts,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.text,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            widget.onClose();
                            final navCtx = rootNavigatorKey.currentContext;
                            if (navCtx != null && navCtx.mounted) {
                              unawaited(
                                desktop_shortcuts_settings
                                    .showKeyboardShortcutsDialog(navCtx),
                              );
                            }
                          },
                          icon: const Icon(LucideIcons.slidersHorizontal, size: 14),
                          label: Text(l10n.brwCustomize),
                        ),
                        const SizedBox(width: 6),
                        _KeycapBadge(
                          label: 'ESC',
                          tooltip: l10n.brwCloseEsc,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                  ),
                  Divider(color: c.line, height: 1),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                      children: [
                        _ShortcutGroup(
                          title: l10n.brwSectionPlayback,
                          items: playbackShortcuts,
                        ),
                        const SizedBox(height: 16),
                        _ShortcutGroup(
                          title: l10n.brwSectionNavigationView,
                          items: navigationShortcuts,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutGroup extends StatelessWidget {
  const _ShortcutGroup({required this.title, required this.items});

  final String title;
  final List<_ShortcutRowData> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.labelSmall),
        ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.description,
                    style: TextStyle(fontSize: 13, color: c.text),
                  ),
                ),
                const SizedBox(width: 12),
                _KeycapBadge(label: item.keys),
              ],
            ),
          ),
      ],
    );
  }
}
