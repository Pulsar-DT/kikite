import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse, PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'app/providers.dart';
import 'app/router.dart';
import 'app/shell.dart';
import 'app/splash.dart';
import 'core/audio/media_kit_player_service.dart';
import 'core/audio/mobile_audio_player_service.dart';
import 'core/audio/playback_controller.dart';
import 'core/desktop/desktop_shortcuts.dart';
import 'core/desktop/linux_portal_plugins.dart';
import 'core/desktop/window_controls.dart';
import 'core/lifecycle/power_lifecycle.dart';
import 'core/logging/global_error_hooks.dart';
import 'core/persistence/app_database.dart';
import 'core/persistence/theme_bootstrap_cache.dart';
import 'core/routing/deep_link.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/linux_portal_brightness.dart';
import 'core/theme/linux_portal_brightness_provider.dart';
import 'core/theme/system_material_theme_provider.dart';
import 'core/theme/tokens.dart';
import 'features/auth/auth_screens.dart';
import 'features/lyrics/lrclib_publisher.dart';
import 'features/sessions/guest_join_dialog.dart';
import 'features/player/expanded_player_screen.dart';
import 'features/player/player_widgets.dart';
import 'l10n/l10n.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerLinuxPortalPluginsIfNeeded();
  if (kIsWeb) {
    unawaited(BrowserContextMenu.disableContextMenu());
  }
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    await MobileAudioPlayerService.ensureInitialized();
  } else if (!kIsWeb && Platform.isLinux) {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final shimPath = '$exeDir/lib/libkikite_mpv_shim.so';
    if (File(shimPath).existsSync()) {
      try {
        MediaKit.ensureInitialized(libmpv: shimPath);
        MediaKitPlayerService.markInitialized();
      } catch (e) {
        debugPrint('[media_kit] mpv shim init failed ($shimPath): $e');
        MediaKitPlayerService.ensureInitialized();
      }
    } else {
      MediaKitPlayerService.ensureInitialized();
    }
  } else {
    MediaKitPlayerService.ensureInitialized();
  }
  if (!kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows)) {
    PaintingBinding.instance.imageCache.maximumSizeBytes = 256 << 20;
    PaintingBinding.instance.imageCache.maximumSize = 2000;
  } else {
    PaintingBinding.instance.imageCache.maximumSizeBytes = 128 << 20;
  }
  AppDatabase? preloadedDb;
  var preloadedBootCache = const BootAppearanceCache();
  if (!kIsWeb) {
    final db = AppDatabase();
    preloadedDb = db;
    try {
      final map = await db
          .loadAllSettings()
          .timeout(const Duration(milliseconds: 300));
      String? pick(String primary, String fallback) {
        final a = (map[primary] ?? '').trim();
        if (a.isNotEmpty) return a;
        final b = (map[fallback] ?? '').trim();
        return b.isEmpty ? null : b;
      }

      final rawViz = pick(
        'boot.showVisualizer',
        'player.expandedShowVisualizer',
      );
      final rawFollowSystem = pick(
        'boot.followSystemTheme',
        'appearance.followSystemTheme',
      );
      final rawLocale = map.containsKey('boot.locale')
          ? (map['boot.locale'] ?? '').trim()
          : (map['appearance.locale'] ?? '').trim();
      preloadedBootCache = BootAppearanceCache(
        themeId: pick('boot.theme', 'appearance.theme'),
        followSystemTheme: rawFollowSystem == null
            ? null
            : rawFollowSystem == 'true',
        lightThemeId: pick('boot.lightTheme', 'appearance.lightTheme'),
        darkThemeId: pick('boot.darkTheme', 'appearance.darkTheme'),
        accentId: pick('boot.accent', 'appearance.accent'),
        ambienceId: pick('boot.ambience', 'appearance.ambience'),
        showVisualizer: rawViz == null ? null : rawViz == 'true',
        localeCode: rawLocale.isEmpty ? null : rawLocale,
      );
    } catch (_) {
      // Never stall startup if local SQLite read times out or fails.
    }
  }
  Brightness? initialLinuxBrightness;
  if (!kIsWeb && Platform.isLinux) {
    try {
      initialLinuxBrightness = await const LinuxPortalBrightnessService()
          .readCurrent()
          .timeout(const Duration(milliseconds: 150));
    } catch (_) {}
  }

  final container = ProviderContainer(
    overrides: [
      externalLyricsPublisherOverride,
      if (initialLinuxBrightness != null)
        linuxPortalInitialBrightnessProvider.overrideWithValue(
          initialLinuxBrightness,
        ),
      if (preloadedDb != null) ...[
        appDatabaseProvider.overrideWith((ref) {
          ref.onDispose(preloadedDb!.close);
          return preloadedDb;
        }),
        initialBootAppearanceProvider.overrideWithValue(preloadedBootCache),
      ],
    ],
  );
  final logger = container.read(appLoggerProvider);
  attachLoggerErrorHooks(logger);
  final audioInitErr = MobileAudioPlayerService.lastInitError;
  if (audioInitErr != null) {
    logger.warn('[audio] AudioService init fallback: $audioInitErr');
  }
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: KikiteApp(initialLinks: args),
    ),
  );
}

class KikiteApp extends ConsumerStatefulWidget {
  const KikiteApp({
    super.key,
    this.enableSplash = true,
    this.initialLinks = const [],
  });

  final bool enableSplash;
  final List<String> initialLinks;

  @override
  ConsumerState<KikiteApp> createState() => _KikiteAppState();
}

class _KikiteAppState extends ConsumerState<KikiteApp>
    with WidgetsBindingObserver {
  static const _deepLinkChannel = MethodChannel('kikite/deeplink');

  late bool _showSplash = widget.enableSplash;
  Route<void>? _playerRoute;
  double _preMuteVolume = 1.0;
  bool _syncedInitialFrameless = false;
  late final AppLifecycleListener _lifecycle;
  GoRouter? _observedRouter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initialLifecycle = WidgetsBinding.instance.lifecycleState;
    if (initialLifecycle != null) {
      AppPowerLifecycle.instance.updateState(initialLifecycle);
    }
    _lifecycle = AppLifecycleListener(
      onResume: () {
        AppPowerLifecycle.instance.updateState(AppLifecycleState.resumed);
        if (!mounted) return;
        final currentSettings = ref.read(settingsProvider);
        final activeMode = currentSettings.effectiveThemeModeFor(
          resolvePlatformBrightness(ref.read(linuxPortalBrightnessProvider)),
        );
        if (activeMode.isMaterialYou) {
          unawaited(ref.read(systemMaterialThemeProvider.notifier).refresh());
        }
        if (currentSettings.offlineMode) return;
        unawaited(
          ref
              .read(serversProvider.notifier)
              .refreshActiveStatus()
              .then((_) {
                if (!mounted) return;
                // Only force-reconnect SSE on mobile resume (where OS Doze/suspend
                // can leave TCP sockets silently half-open). On desktop, window
                // focus/blur triggers onResume repeatedly; keep healthy SSE alive
                // and only reconnect if actually disconnected.
                final isMobile =
                    !kIsWeb && (Platform.isAndroid || Platform.isIOS);
                ref
                    .read(sharedSessionControllerProvider)
                    .ensureConnected(forceReconnect: isMobile);
                if (ref.read(settingsProvider).prioritizeServerQueue) {
                  unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .syncFromServerQueueOnResume(),
                  );
                }
              })
              .catchError((_) {}),
        );
      },
      onPause: () {
        AppPowerLifecycle.instance.updateState(AppLifecycleState.paused);
        _flushQueueOnLifecycle();
      },
      onInactive: () {
        AppPowerLifecycle.instance.updateState(AppLifecycleState.inactive);
        _flushQueueOnLifecycle();
      },
      onHide: () {
        AppPowerLifecycle.instance.updateState(AppLifecycleState.hidden);
        _flushQueueOnLifecycle();
      },
      onDetach: () {
        AppPowerLifecycle.instance.updateState(AppLifecycleState.detached);
        _flushQueueOnLifecycle();
      },
      onExitRequested: () async {
        await Future.wait([
          ref
              .read(settingsProvider.notifier)
              .flushPendingSync()
              .timeout(const Duration(seconds: 2), onTimeout: () {}),
          ref
              .read(playbackControllerProvider)
              .syncQueueToServer()
              .timeout(const Duration(seconds: 2), onTimeout: () => false),
          if (ref.read(enableDesktopIntegrationsProvider))
            ref
                .read(desktopCoordinatorProvider)
                .dispose()
                .timeout(const Duration(seconds: 2), onTimeout: () {}),
        ]);
        return AppExitResponse.exit;
      },
    );
    _bindDeepLinks();
    if (DesktopWindow.isSupported) {
      unawaited(DesktopWindow.syncSystemBottomInset());
    }
  }

  String? _pendingDeepLinkRoute;
  JoinSessionDeepLink? _pendingSessionDeepLink;
  AddServerDeepLink? _pendingApiKeyDeepLink;
  PlayTrackDeepLink? _pendingPlayTrackDeepLink;
  String? _pendingVoiceSearchQuery;

  void _bindDeepLinks() {
    if (kIsWeb) {
      final base = Uri.base;
      final hasEmbeddedDeepLink =
          base.queryParameters['deeplink']?.trim().isNotEmpty ?? false;
      if (!hasEmbeddedDeepLink &&
          initialLocationForUri(base, isWeb: true).startsWith('/session/')) {
        return;
      }
      final action = parseDeepLinkUri(base);
      if (action != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _applyDeepLinkAction(action);
        });
      }
      return;
    }

    final localAudioPaths = <String>[];
    var handledDeepLink = false;
    for (final raw in widget.initialLinks) {
      if (!handledDeepLink) {
        final action = parseDeepLinkString(raw);
        if (action != null) {
          handledDeepLink = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _applyDeepLinkAction(action);
          });
          continue;
        }
      }
      final trimmed = raw.trim();
      if (trimmed.isEmpty || trimmed.startsWith('-')) continue;
      if (PlaybackController.isSupportedLocalAudioPath(trimmed)) {
        final path = PlaybackController.normalizeLocalFilePath(trimmed);
        try {
          if (File(path).existsSync()) {
            localAudioPaths.add(path);
          }
        } catch (_) {}
      }
    }
    if (localAudioPaths.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(playbackControllerProvider).playLocalFiles(localAudioPaths),
        );
      });
    }

    _deepLinkChannel.setMethodCallHandler((call) async {
      if (call.method == 'onLink' && call.arguments is String) {
        _handleDeepLinkString(call.arguments as String);
      } else if (call.method == 'onVoiceSearch' && call.arguments is String) {
        _handleVoiceSearchQuery(call.arguments as String);
      }
    });
    if (Platform.isAndroid ||
        Platform.isIOS ||
        Platform.isMacOS ||
        Platform.isWindows) {
      unawaited(
        _deepLinkChannel
            .invokeMethod<String>('getInitialLink')
            .then((link) {
              if (link != null && link.isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _handleDeepLinkString(link);
                });
              }
            })
            .catchError((_) {}),
      );
    }
    if (Platform.isAndroid) {
      unawaited(
        _deepLinkChannel
            .invokeMethod<String>('getPendingVoiceSearch')
            .then((query) {
              if (query != null && query.trim().isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _handleVoiceSearchQuery(query);
                });
              }
            })
            .catchError((_) {}),
      );
    }
  }

  void _handleVoiceSearchQuery(String rawQuery) {
    final query = rawQuery.trim();
    if (query.isEmpty || !mounted) return;
    final srvState = ref.read(serversProvider);
    if (!srvState.loaded) {
      _pendingVoiceSearchQuery = query;
      return;
    }
    _pendingVoiceSearchQuery = null;
    final delegate = MobileAudioPlayerService.sharedBrowseDelegate;
    if (delegate != null) {
      unawaited(delegate.playFromSearch(query));
      return;
    }
    if (srvState.servers.isNotEmpty) {
      ref
          .read(routerProvider)
          .go('/search?q=${Uri.encodeQueryComponent(query)}');
    }
  }

  void _handleDeepLinkString(String raw) {
    final action = parseDeepLinkString(raw);
    if (action != null) {
      if (!mounted) return;
      _applyDeepLinkAction(action);
      return;
    }
    if (!kIsWeb && mounted && PlaybackController.isSupportedLocalAudioPath(raw)) {
      final path = PlaybackController.normalizeLocalFilePath(raw);
      try {
        if (File(path).existsSync()) {
          unawaited(
            ref.read(playbackControllerProvider).playLocalFiles([path]),
          );
        }
      } catch (_) {}
    }
  }

  void _applyDeepLinkAction(DeepLinkAction action) {
    if (!mounted) return;
    final router = ref.read(routerProvider);
    final srvState = ref.read(serversProvider);
    switch (action) {
      case NavigateRouteDeepLink(:final route):
        final isPublic =
            route.startsWith('/share/') || route.startsWith('/invite/');
        if (!srvState.loaded || (srvState.servers.isEmpty && !isPublic)) {
          _pendingDeepLinkRoute = route;
          return;
        }
        _pendingDeepLinkRoute = null;
        router.go(route);
      case AddServerDeepLink():
        final locked = ref.read(webSettingsProvider).serverLock;
        if (!locked) {
          if (action.hasApiKey) {
            final dialogCtx = rootNavigatorKey.currentContext;
            if (!srvState.loaded || dialogCtx == null || !dialogCtx.mounted) {
              _pendingApiKeyDeepLink = action;
              return;
            }
            _pendingApiKeyDeepLink = null;
            unawaited(
              showConfirmApiKeyServerDialog(
                dialogCtx,
                link: action,
                onConfirmSave: (draft) =>
                    ref.read(serversProvider.notifier).saveAndConnect(draft),
                onSuccess: () => router.go('/'),
              ),
            );
            return;
          }
          unawaited(
            router.push('/auth/add', extra: serverPrefillFromDeepLink(action)),
          );
        }
      case JoinSessionDeepLink():
        if (!srvState.loaded) {
          _pendingSessionDeepLink = action;
          return;
        }
        _pendingSessionDeepLink = null;
        unawaited(_handleJoinSessionDeepLink(action));
      case PlayTrackDeepLink():
        if (!srvState.loaded) {
          _pendingPlayTrackDeepLink = action;
          return;
        }
        _pendingPlayTrackDeepLink = null;
        unawaited(_handlePlayTrackDeepLink(action));
      case AcceptInviteDeepLink():
        final route = inviteRouteForDeepLink(action);
        _pendingDeepLinkRoute = null;
        router.go(route);
    }
  }

  Future<void> _handlePlayTrackDeepLink(PlayTrackDeepLink action) async {
    if (!mounted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          SnackBar(
            content: Text(ctx.l10n.miscSignInToPlayTrack),
          ),
        );
      }
      return;
    }
    try {
      final track = await client.getSong(action.trackId);
      if (!mounted) return;
      final playback = ref.read(playbackControllerProvider);
      await playback.playTrack(track, autoPlay: action.autoPlay);
      if (action.positionMs != null && action.positionMs! > 0) {
        await playback.seek(Duration(milliseconds: action.positionMs!));
      }
    } catch (_) {
      if (!mounted) return;
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          SnackBar(
            content: Text(ctx.l10n.miscCouldNotLoadHandoffTrack),
          ),
        );
      }
    }
  }

  Future<void> _handleJoinSessionDeepLink(JoinSessionDeepLink action) async {
    if (!mounted) return;
    final router = ref.read(routerProvider);
    await executeListenAlongJoin(
      getContext: () => rootNavigatorKey.currentContext,
      widgetRef: ref,
      providerRef: null,
      code: action.code,
      serverUrl: action.server,
      onJoinedNavigate: () => router.go('/'),
    );
  }

  void _flushQueueOnLifecycle() {
    unawaited(ref.read(settingsProvider.notifier).flushPendingSync());
    unawaited(ref.read(playbackControllerProvider).syncQueueToServer());
  }

  void _syncRouterHistoryObserver(GoRouter router) {
    if (_observedRouter == router) return;
    _observedRouter?.routerDelegate.removeListener(_onRouterLocationChanged);
    _observedRouter = router;
    router.routerDelegate.addListener(_onRouterLocationChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _observedRouter == router) {
        _recordCurrentLocation(router);
      }
    });
  }

  void _onRouterLocationChanged() {
    final router = _observedRouter;
    if (router == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _observedRouter == router) {
        _recordCurrentLocation(router);
      }
    });
  }

  void _recordCurrentLocation(GoRouter router) {
    final loc = router.routerDelegate.currentConfiguration.uri.toString();
    if (loc.isEmpty) return;
    ref.read(desktopNavHistoryProvider.notifier).recordLocation(loc);
  }

  bool _navigateHistoryBack() {
    final router = _observedRouter;
    if (router == null) return false;
    final target = ref.read(desktopNavHistoryProvider.notifier).goBack();
    if (target == null) return false;
    router.go(target);
    return true;
  }

  bool _navigateHistoryForward() {
    final router = _observedRouter;
    if (router == null) return false;
    final target = ref.read(desktopNavHistoryProvider.notifier).goForward();
    if (target == null) return false;
    router.go(target);
    return true;
  }

  @override
  void didChangePlatformBrightness() {
    super.didChangePlatformBrightness();
    if (!mounted) return;
    final settings = ref.read(settingsProvider);
    if (settings.followSystemTheme &&
        (settings.lightThemeMode.isMaterialYou ||
            settings.darkThemeMode.isMaterialYou)) {
      ref.invalidate(systemMaterialThemeProvider);
    } else if (settings.effectiveThemeMode.isMaterialYou) {
      unawaited(ref.read(systemMaterialThemeProvider.notifier).refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _observedRouter?.routerDelegate.removeListener(_onRouterLocationChanged);
    _observedRouter = null;
    if (!kIsWeb) {
      _deepLinkChannel.setMethodCallHandler(null);
    }
    _lifecycle.dispose();
    super.dispose();
  }

  void _syncPlayerRoute(PlayerSurfaceMode? prev, PlayerSurfaceMode next) {
    final nav = rootNavigatorKey.currentState;
    if (nav == null) return;

    if ((prev == null || prev == PlayerSurfaceMode.mini) &&
        next != PlayerSurfaceMode.mini) {
      if (_playerRoute != null) return;
      final ctxWidth = rootNavigatorKey.currentContext != null
          ? MediaQuery.sizeOf(rootNavigatorKey.currentContext!).width
          : 800.0;
      final isCompact = ctxWidth < AppLayoutClass.compactMax;
      final isTransparentWindow =
          DesktopWindow.isSupported &&
          ref.read(settingsProvider).desktopWindowTransparent;
      final route = PageRouteBuilder<void>(
        opaque: isTransparentWindow,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) =>
            const RepaintBoundary(child: ExpandedPlayerOverlay()),
        transitionsBuilder: (_, anim, _, child) {
          final slideAnim = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: isCompact ? const Offset(0, 1.0) : const Offset(0, 0.14),
              end: Offset.zero,
            ).animate(slideAnim),
            child: isCompact ? child : FadeTransition(opacity: anim, child: child),
          );
        },
      );
      _playerRoute = route;
      unawaited(
        nav.push(route).whenComplete(() {
          if (_playerRoute == route) {
            _playerRoute = null;
            if (mounted &&
                ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
              ref.read(playerSurfaceProvider.notifier).collapseToMini();
            }
          }
        }),
      );
    } else if (prev != null &&
        prev != PlayerSurfaceMode.mini &&
        next == PlayerSurfaceMode.mini) {
      final active = _playerRoute;
      if (active != null && active.isCurrent) {
        nav.pop();
      } else if (active != null && active.isActive) {
        nav.removeRoute(active);
      }
      _playerRoute = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themePrefs = ref.watch(
      settingsProvider.select(
        (s) => (
          s.themeMode,
          s.followSystemTheme,
          s.lightThemeMode,
          s.darkThemeMode,
          s.accent,
          s.desktopWindowTransparent,
          s.desktopWindowOpacity,
          s.appLocale,
        ),
      ),
    );
    final router = ref.watch(routerProvider);
    _syncRouterHistoryObserver(router);
    final hasTrack = ref.watch(playbackProvider.select((s) => s.hasTrack));
    ref.watch(desktopCoordinatorProvider);
    ref.watch(mobileWakeLockProvider);
    ref.watch(networkMonitorProvider);
    ref.watch(automotiveCoordinatorProvider);
    ref.watch(lyricsPreloaderProvider);
    final portalBrightness = ref.watch(linuxPortalBrightnessProvider);
    final followSystem = themePrefs.$2;
    final needsSystemPalette = followSystem
        ? (themePrefs.$3.isMaterialYou || themePrefs.$4.isMaterialYou)
        : themePrefs.$1.isMaterialYou;
    final systemPalette = needsSystemPalette
        ? ref.watch(systemMaterialThemeProvider)
        : null;
    final windowOpacity = DesktopWindow.isSupported && themePrefs.$6
        ? themePrefs.$7
        : null;

    ThemeData buildResolvedTheme(
      AppThemeMode mode, {
      Brightness? brightnessOverride,
    }) {
      final usePalette =
          mode.isMaterialYou &&
          systemPalette != null &&
          (brightnessOverride == null ||
              systemPalette.brightness == brightnessOverride ||
              mode == AppThemeMode.materialYouAmoled);
      return buildAppTheme(
        mode,
        themePrefs.$5,
        overrideColors: usePalette ? systemPalette.colors : null,
        overrideColorScheme: usePalette ? systemPalette.colorScheme : null,
        windowOpacity: windowOpacity,
        brightnessOverride: brightnessOverride,
      );
    }

    final theme = followSystem
        ? buildResolvedTheme(
            themePrefs.$3,
            brightnessOverride: Brightness.light,
          )
        : buildResolvedTheme(
            themePrefs.$1,
            brightnessOverride: themePrefs.$1 == AppThemeMode.materialYou
                ? portalBrightness
                : null,
          );
    final darkTheme = followSystem
        ? buildResolvedTheme(
            themePrefs.$4,
            brightnessOverride: Brightness.dark,
          )
        : null;

    ref.listen<PlayerSurfaceMode>(playerSurfaceProvider, _syncPlayerRoute);
    ref.listen<bool>(playbackProvider.select((s) => s.hasTrack), (
      _,
      hasTrack,
    ) {
      if (!hasTrack &&
          ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
        ref.read(playerSurfaceProvider.notifier).collapseToMini();
      }
    });
    final settingsLoaded = ref.watch(
      settingsProvider.select((s) => s.loaded),
    );
    if (DesktopWindow.isSupported &&
        settingsLoaded &&
        !_syncedInitialFrameless) {
      _syncedInitialFrameless = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(settingsProvider.notifier).syncInitialDesktopCustomTitleBar(),
        );
      });
    }
    ref.listen<ServersState>(serversProvider, (_, next) {
      final pending = _pendingDeepLinkRoute;
      if (pending != null &&
          next.loaded &&
          (next.servers.isNotEmpty ||
              pending.startsWith('/share/') ||
              pending.startsWith('/invite/'))) {
        _pendingDeepLinkRoute = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(routerProvider).go(pending);
          }
        });
      }
      final pendingSession = _pendingSessionDeepLink;
      if (pendingSession != null && next.loaded) {
        _pendingSessionDeepLink = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_handleJoinSessionDeepLink(pendingSession));
          }
        });
      }
      final pendingApiKey = _pendingApiKeyDeepLink;
      if (pendingApiKey != null && next.loaded) {
        _pendingApiKeyDeepLink = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _applyDeepLinkAction(pendingApiKey);
          }
        });
      }
      final pendingPlayTrack = _pendingPlayTrackDeepLink;
      if (pendingPlayTrack != null && next.loaded) {
        _pendingPlayTrackDeepLink = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_handlePlayTrackDeepLink(pendingPlayTrack));
          }
        });
      }
      final pendingVoiceSearch = _pendingVoiceSearchQuery;
      if (pendingVoiceSearch != null && next.loaded) {
        _pendingVoiceSearchQuery = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _handleVoiceSearchQuery(pendingVoiceSearch);
          }
        });
      }
    });

    return MaterialApp.router(
      title: 'Kikite',
      debugShowCheckedModeBanner: false,
      locale: parseAppLocaleCode(themePrefs.$8),
      localizationsDelegates: kKikiteLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveKikiteLocale,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
          PointerDeviceKind.unknown,
        },
      ),
      themeMode: resolveAppThemeMode(
        followSystem: followSystem,
        portalBrightness: portalBrightness,
      ),
      theme: theme,
      darkTheme: darkTheme,
      themeAnimationDuration: Duration.zero,
      routerConfig: router,
      builder: (context, child) {
        return ValueListenableBuilder<double>(
          valueListenable: DesktopWindow.systemBottomInsetNotifier,
          builder: (context, systemBottomInset, _) {
            final baseMq = applySystemBottomInset(
              MediaQuery.of(context),
              systemBottomInset,
            );
            final w = baseMq.size.width;
            final desktopScale = w >= 1650
                ? 1.14
                : w >= 1360
                    ? 1.07
                    : 1.0;
            final scaledData = desktopScale == 1.0
                ? baseMq
                : baseMq.copyWith(
                    textScaler: TextScaler.linear(
                      baseMq.textScaler.scale(1.0) * desktopScale,
                    ),
                  );

            return MediaQuery(
              data: scaledData,
              child: Focus(
                autofocus: true,
                skipTraversal: true,
                onKeyEvent: (_, event) => handleDesktopKeyEvent(
                  event: event,
                  context: context,
                  ref: ref,
                  hasTrack: hasTrack,
                  isTextInputFocused: isTextInputFocused,
                  getPreMuteVolume: () => _preMuteVolume,
                  setPreMuteVolume: (v) => _preMuteVolume = v,
                  onNavigateBack: _navigateHistoryBack,
                  onNavigateForward: _navigateHistoryForward,
                ),
                child: Stack(
                  children: [
                    if (child != null) RepaintBoundary(child: child),
                    if (_showSplash)
                      Positioned.fill(
                        child: ColdStartSplashOverlay(
                          onFinished: () => setState(() => _showSplash = false),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
