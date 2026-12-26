import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/subsonic_models.dart';
import '../core/logging/app_logger.dart';
import '../core/mix/mix_engine.dart';
import '../core/routing/deep_link.dart';
import '../features/admin/admin_screen.dart';
import '../features/auth/auth_screens.dart';
import '../features/auth/invite_accept_screen.dart';
import '../features/detail/detail_screens.dart';
import '../features/downloads/downloads_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/library_screen.dart';
import '../features/logs/app_logs_screen.dart';
import '../features/lyrics/lyrics_editor_screen.dart';
import '../features/media/bookmarks_screen.dart';
import '../features/media/internet_radio_screen.dart';
import '../features/media/podcasts_screen.dart';
import '../features/onzoku/onzoku_manager_screen.dart';
import '../features/search/search_screen.dart';
import '../features/sessions/guest_join_dialog.dart';
import '../features/settings/player_layouts_settings_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shares/public_share_screen.dart';
import '../features/stats/listening_history_screen.dart';
import '../features/stats/stats_screen.dart';
import '../features/tv/tv_pair_screen.dart';
import '../features/workspace/modular_workspace_screen.dart';
import '../features/workspace/workspace_layout.dart';
import '../l10n/l10n.dart';
import '../shared/desktop_window_chrome.dart';
import 'providers.dart';
import 'shell.dart';

/// Validates an optional `server` query parameter from an invite deep link.
/// Returns the trimmed URL only when it parses as an `http` or `https` URI
/// with a non-empty host and empty `userInfo`; otherwise returns `null`.
String? sanitizeInviteServerParam(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  if (uri.host.isEmpty) return null;
  if (uri.userInfo.isNotEmpty) return null;
  return trimmed;
}

/// Resolves the initial router location from [base] when Web opens `/share/<id>`
/// or `/session/<code>`.
String initialLocationForUri(Uri base, {required bool isWeb}) {
  if (!isWeb) return '/';
  final segs = base.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segs.length >= 2 && segs.first == 'share') {
    final shareId = segs[1];
    if (shareId == '.' ||
        shareId == '..' ||
        shareId.contains('/') ||
        shareId.contains(r'\')) {
      return '/';
    }
    final loc = Uri(
      pathSegments: ['share', shareId],
      queryParameters: base.queryParameters.isEmpty ? null : base.queryParameters,
    ).toString();
    return loc.startsWith('/') ? loc : '/$loc';
  }
  if (segs.length >= 2 && segs.first == 'session') {
    final code = segs[1].trim().toUpperCase();
    if (code.isEmpty || !RegExp(r'^[A-Z0-9]{4,16}$').hasMatch(code)) {
      return '/';
    }
    final loc = Uri(
      pathSegments: ['session', code],
      queryParameters: base.queryParameters.isEmpty ? null : base.queryParameters,
    ).toString();
    return loc.startsWith('/') ? loc : '/$loc';
  }
  if (segs.length >= 2 && segs.first == 'invite') {
    final token = segs[1].trim();
    if (token.isEmpty ||
        token == '.' ||
        token == '..' ||
        token.contains('/') ||
        token.contains(r'\')) {
      return '/';
    }
    final loc = Uri(
      pathSegments: ['invite', token],
      queryParameters: base.queryParameters.isEmpty ? null : base.queryParameters,
    ).toString();
    return loc.startsWith('/') ? loc : '/$loc';
  }
  return '/';
}

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final _shellNavKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.onDispose(refreshNotifier.dispose);
  ref.listen<(bool, bool)>(
    serversProvider.select((s) => (s.loaded, s.servers.isEmpty)),
    (_, _) => refreshNotifier.value++,
  );
  ref.listen<bool>(
    sharedSessionProvider.select((s) => s.isGuestSession),
    (_, _) => refreshNotifier.value++,
  );
  String? pendingAuthRoute;
  String? lastLoggedLocation;

  Future<void> waitForServersLoaded() async {
    if (ref.read(serversProvider).loaded) return;
    final completer = Completer<void>();
    final sub = ref.listen<bool>(
      serversProvider.select((s) => s.loaded),
      (_, loaded) {
        if (loaded && !completer.isCompleted) {
          completer.complete();
        }
      },
    );
    try {
      await completer.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
    } finally {
      sub.close();
    }
  }

  late final GoRouter router;

  Future<void> handleJoinSession(
    BuildContext fallbackContext,
    JoinSessionDeepLink action,
  ) async {
    await waitForServersLoaded();
    if (!ref.mounted) return;
    await executeListenAlongJoin(
      getContext: () => rootNavigatorKey.currentContext ?? fallbackContext,
      widgetRef: null,
      providerRef: ref,
      code: action.code,
      serverUrl: action.server,
      onJoinedNavigate: () => router.go('/'),
    );
  }

  String redactRoute(String route) {
    final parsed = Uri.tryParse(route);
    return parsed == null
        ? AppLogger.redactText(route)
        : AppLogger.redactUri(parsed);
  }

  void logNav(String message, {Uri? uri}) {
    final suffix = uri == null ? '' : ' ${AppLogger.redactUri(uri)}';
    ref.read(appLoggerProvider).info('[nav] $message$suffix');
  }

  router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocationForUri(Uri.base, isWeb: kIsWeb),
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      if (state.uri.hasScheme) {
        final action = parseDeepLinkUri(state.uri);
        if (action is NavigateRouteDeepLink) {
          logNav('Deep link -> ${redactRoute(action.route)}');
          return action.route;
        }
        if (action is AcceptInviteDeepLink) {
          final target = inviteRouteForDeepLink(action);
          logNav('Deep link invite -> ${redactRoute(target)}');
          return target;
        }
        if (action is AddServerDeepLink) {
          return null;
        }
      }
      final loc = state.uri.path;
      final fullUri = state.uri.toString();
      if (loc == '/home') {
        logNav('Redirect /home -> /');
        return '/';
      }
      final srvState = ref.read(serversProvider);
      if (!srvState.loaded) return null;
      final isShareRoute = loc.startsWith('/share/');
      final isInviteRoute = loc.startsWith('/invite/');
      final isSessionRoute = loc.startsWith('/session/');
      final isGuestSession = ref.read(sharedSessionProvider).isGuestSession;
      final isAuthRoute =
          loc == '/onboarding' ||
          loc.startsWith('/auth') ||
          loc == '/settings' ||
          loc == '/player-layout' ||
          loc == '/player-layouts' ||
          loc == '/logs';

      if (srvState.servers.isEmpty &&
          !isGuestSession &&
          !isAuthRoute &&
          !isShareRoute &&
          !isInviteRoute &&
          !isSessionRoute) {
        if (loc != '/' && !state.uri.hasScheme) {
          pendingAuthRoute = fullUri;
        }
        logNav('Redirect -> /onboarding (no server configured)');
        return '/onboarding';
      }
      if ((srvState.servers.isNotEmpty || isGuestSession) &&
          loc == '/onboarding') {
        final target = srvState.servers.isNotEmpty ? pendingAuthRoute : null;
        if (srvState.servers.isNotEmpty) {
          pendingAuthRoute = null;
        }
        logNav(
          'Redirect -> ${target == null ? '/' : redactRoute(target)} (${isGuestSession && srvState.servers.isEmpty ? 'guest session' : 'authenticated'})',
        );
        return target ?? '/';
      }
      if (srvState.servers.isNotEmpty &&
          pendingAuthRoute != null &&
          loc == '/') {
        final target = pendingAuthRoute;
        pendingAuthRoute = null;
        logNav('Redirect -> ${redactRoute(target!)} (pending route)');
        return target;
      }
      if (fullUri != lastLoggedLocation) {
        lastLoggedLocation = fullUri;
        logNav('Route ->', uri: state.uri);
      }
      return null;
    },
    onException: (context, state, router) {
      final action = parseDeepLinkUri(state.uri);
      switch (action) {
        case NavigateRouteDeepLink(:final route):
          logNav('Deep link fallback -> ${redactRoute(route)}');
          router.go(route);
          return;
        case AddServerDeepLink():
          final locked = ref.read(webSettingsProvider).serverLock;
          if (!locked) {
            if (action.hasApiKey) {
              logNav('Deep link add-server (apiKey confirm)');
              final dialogCtx = rootNavigatorKey.currentContext ?? context;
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
            logNav('Deep link add-server -> /auth/add');
            unawaited(
              router.push('/auth/add', extra: serverPrefillFromDeepLink(action)),
            );
            return;
          }
        case JoinSessionDeepLink():
          logNav('Deep link join-session -> ${action.code}');
          if (ref.read(serversProvider).servers.isNotEmpty) {
            router.go('/');
          } else {
            router.go('/onboarding');
          }
          unawaited(handleJoinSession(context, action));
          return;
        case PlayTrackDeepLink():
          logNav('Deep link play-track -> ${action.trackId}');
          router.go('/');
          unawaited(() async {
            final client = ref.read(subsonicClientProvider);
            if (client == null) return;
            try {
              final track = await client.getSong(action.trackId);
              final playback = ref.read(playbackControllerProvider);
              await playback.playTrack(track, autoPlay: action.autoPlay);
              if (action.positionMs != null && action.positionMs! > 0) {
                await playback.seek(Duration(milliseconds: action.positionMs!));
              }
            } catch (_) {}
          }());
          return;
        case AcceptInviteDeepLink():
          final target = inviteRouteForDeepLink(action);
          logNav('Deep link invite -> ${redactRoute(target)}');
          router.go(target);
          return;
        case null:
          break;
      }
      logNav('Unmatched route ${AppLogger.redactUri(state.uri)} -> /');
      router.go('/');
    },
    routes: [
      ShellRoute(
        navigatorKey: _shellNavKey,
        builder: (context, state, child) =>
            AppShell(location: state.uri.toString(), child: child),
        routes: [
          StatefulShellRoute(
            builder: (context, state, navigationShell) => navigationShell,
            navigatorContainerBuilder: (context, navigationShell, children) =>
                _AnimatedBranchContainer(
                  currentIndex: navigationShell.currentIndex,
                  children: children,
                ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    pageBuilder: (_, _) =>
                        const NoTransitionPage(child: HomeScreen()),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/search',
                    pageBuilder: (_, state) => NoTransitionPage(
                      child: SearchScreen(
                        initialQuery: state.uri.queryParameters['q'],
                      ),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/library',
                    pageBuilder: (_, state) => NoTransitionPage(
                      child: LibraryScreen(
                        initialTab: state.uri.queryParameters['tab'],
                      ),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/downloads',
                    pageBuilder: (_, _) =>
                        const NoTransitionPage(child: DownloadsScreen()),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/album/:id',
            builder: (_, state) =>
                AlbumDetailScreen(albumId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/artist/:id',
            builder: (_, state) =>
                ArtistDetailScreen(artistId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/playlist/:id',
            builder: (_, state) =>
                PlaylistDetailScreen(playlistId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/quick-pick/:id',
            builder: (_, state) => QuickPickDetailScreen(
              pickId: state.pathParameters['id']!,
              initialPick: state.extra is QuickPick
                  ? state.extra as QuickPick
                  : null,
            ),
          ),
          GoRoute(
            path: '/stats',
            builder: (_, state) => StatsScreen(
              initialSection: StatsSection.fromId(
                state.uri.queryParameters['tab'],
              ),
            ),
          ),
          GoRoute(
            path: '/history',
            builder: (_, _) => const ListeningHistoryScreen(),
          ),
          GoRoute(
            path: '/activity',
            builder: (_, _) => const LiveActivityScreen(),
          ),
          GoRoute(
            path: '/bookmarks',
            builder: (_, _) => const BookmarksScreen(),
          ),
          GoRoute(
            path: '/radio',
            builder: (_, _) => const InternetRadioScreen(),
          ),
          GoRoute(
            path: '/podcasts',
            builder: (_, _) => const PodcastsScreen(),
          ),
          GoRoute(
            path: '/share/:id',
            builder: (_, state) => PublicShareScreen(
              shareId: state.pathParameters['id']!,
              kindHint: state.uri.queryParameters['kind'],
              initialPassword: state.uri.queryParameters['pass'],
              serverUrl: state.uri.queryParameters['server'],
            ),
          ),
          GoRoute(
            path: '/session/:code',
            redirect: (context, state) {
              final srvState = ref.read(serversProvider);
              if (!srvState.loaded) return null;
              final rawCode = (state.pathParameters['code'] ?? '')
                  .trim()
                  .toUpperCase();
              if (rawCode.isEmpty ||
                  !RegExp(r'^[A-Z0-9]{4,16}$').hasMatch(rawCode)) {
                return '/';
              }
              final rawServer = state.uri.queryParameters['server']?.trim();
              final server = (rawServer != null && rawServer.isNotEmpty)
                  ? rawServer
                  : (kIsWeb ? Uri.base.origin : null);
              unawaited(
                handleJoinSession(
                  context,
                  JoinSessionDeepLink(
                    code: rawCode,
                    server: server,
                  ),
                ),
              );
              return '/';
            },
            builder: (_, _) => const Center(child: CircularProgressIndicator()),
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/invite/:token',
        builder: (context, state) => DesktopStandaloneWindowFrame(
          title: context.l10n.miscAcceptInvite,
          child: InviteAcceptScreen(
            token: state.pathParameters['token']!,
            serverUrl: sanitizeInviteServerParam(
              state.uri.queryParameters['server'],
            ),
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/onboarding',
        builder: (context, _) => Consumer(
          builder: (context, ref, _) {
            if (ref.watch(isTvModeProvider)) {
              return Scaffold(
                body: TvPairScreen(
                  onPaired: () => router.go('/'),
                  onManualLogin: () => router.push('/auth/add'),
                ),
              );
            }
            return DesktopStandaloneWindowFrame(
              title: context.l10n.appTitle,
              child: const OnboardingScreen(),
            );
          },
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/tv/pair',
        builder: (context, _) => DesktopStandaloneWindowFrame(
          title: context.l10n.miscPairTv,
          child: Scaffold(
            body: TvPairScreen(
              onPaired: () => router.go('/'),
              onManualLogin: () => router.push('/auth/add'),
            ),
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/pair/:code',
        builder: (context, state) => DesktopStandaloneWindowFrame(
          title: context.l10n.miscApproveTvPairing,
          child: _PairApproveScreen(
            code: state.pathParameters['code'] ?? '',
            onDone: () => router.go('/'),
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/auth',
        builder: (context, _) => DesktopStandaloneWindowFrame(
          title: context.l10n.authServers,
          child: const ServerListScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/auth/add',
        builder: (context, state) => DesktopStandaloneWindowFrame(
          title: context.l10n.miscConnectServer,
          child: AddServerScreen(
            existing: state.extra is ServerConfig
                ? state.extra as ServerConfig
                : null,
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/settings',
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/player-layout',
        builder: (_, state) => ModularWorkspaceScreen(
          initialEditMode: true,
          editingPresetId: state.uri.queryParameters['id'],
          initialBucket: WorkspaceAspectBucket.fromId(
            state.uri.queryParameters['bucket'],
          ),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/workspace',
        redirect: (_, _) => '/player-layout',
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/logs',
        builder: (context, _) => DesktopStandaloneWindowFrame(
          title: context.l10n.miscAppLogsTitle,
          child: const AppLogsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/onzoku',
        builder: (_, state) => OnzokuManagerScreen(
          initialTab: state.uri.queryParameters['tab'],
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/admin',
        builder: (_, _) => const ServerAdminScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/player-layouts',
        builder: (_, _) => const PlayerLayoutsSettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/lyrics-editor/:trackId',
        builder: (context, state) {
          final trackId = state.pathParameters['trackId']!;
          return DesktopStandaloneWindowFrame(
            title: context.l10n.miscLyricsEditor,
            child: LyricsEditorScreen(
              key: ValueKey(trackId),
              trackId: trackId,
            ),
          );
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _PairApproveScreen extends ConsumerStatefulWidget {
  const _PairApproveScreen({required this.code, required this.onDone});

  final String code;
  final VoidCallback onDone;

  @override
  ConsumerState<_PairApproveScreen> createState() => _PairApproveScreenState();
}

class _PairApproveScreenState extends ConsumerState<_PairApproveScreen> {
  bool _submitting = false;
  String? _status;
  bool _approved = false;

  Future<void> _approve() async {
    final l10n = context.l10n;
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() => _status = l10n.miscPairApproveSignInFirst);
      return;
    }
    setState(() {
      _submitting = true;
      _status = null;
    });
    try {
      await client.approveDevicePair(widget.code);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _approved = true;
        _status = l10n.miscPairApproveSuccess;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _status = l10n.miscPairApproveError('$e');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formatted = widget.code.trim().toUpperCase();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.miscPairTvDeviceTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.miscApproveTvPairing,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  formatted,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontFamily: 'monospace',
                    letterSpacing: 3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                if (_status != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(_status!, textAlign: TextAlign.center),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: widget.onDone,
                      child: Text(
                        _approved ? l10n.commonDone : l10n.commonCancel,
                      ),
                    ),
                    if (!_approved) ...[
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: _submitting ? null : _approve,
                        child: Text(
                          _submitting
                              ? l10n.miscApproving
                              : l10n.miscApproveTv,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedBranchContainer extends StatelessWidget {
  const _AnimatedBranchContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (var i = 0; i < children.length; i++)
          _BranchSlide(
            active: i == currentIndex,
            child: children[i],
          ),
      ],
    );
  }
}

class _BranchSlide extends StatefulWidget {
  const _BranchSlide({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_BranchSlide> createState() => _BranchSlideState();
}

class _BranchSlideState extends State<_BranchSlide> {
  late bool _settledOffstage = !widget.active;

  @override
  void didUpdateWidget(covariant _BranchSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && _settledOffstage) {
      _settledOffstage = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.active,
      child: ExcludeSemantics(
        excluding: !widget.active,
        child: AnimatedOpacity(
          opacity: widget.active ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          onEnd: () {
            if (!widget.active && !_settledOffstage && mounted) {
              setState(() => _settledOffstage = true);
            }
          },
          // Keep TickerMode + Offstage inside AnimatedOpacity so faded-out branches never re-layout during window resizes.
          child: TickerMode(
            enabled: widget.active,
            child: Offstage(
              offstage: _settledOffstage && !widget.active,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
