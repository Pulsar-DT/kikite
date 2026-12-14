import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/subsonic_auth.dart';
import '../core/api/subsonic_models.dart';
import '../core/logging/app_logger.dart';
import '../core/mix/mix_engine.dart';
import '../core/routing/deep_link.dart';
import '../features/admin/admin_screen.dart';
import '../features/auth/auth_screens.dart';
import '../features/detail/detail_screens.dart';
import '../features/downloads/downloads_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/library_screen.dart';
import '../features/logs/app_logs_screen.dart';
import '../features/lyrics/lyrics_editor_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shares/public_share_screen.dart';
import '../features/stats/stats_screen.dart';
import '../features/workspace/modular_workspace_screen.dart';
import 'providers.dart';
import 'shell.dart';

/// Resolves the initial router location from [base] when Web opens `/share/<id>`.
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
  return '/';
}

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final _shellNavKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.onDispose(refreshNotifier.dispose);
  ref.listen<ServersState>(serversProvider, (_, _) => refreshNotifier.value++);
  String? pendingAuthRoute;
  String? lastLoggedLocation;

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

  final router = GoRouter(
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
      final isAuthRoute =
          loc == '/onboarding' ||
          loc.startsWith('/auth') ||
          loc == '/settings' ||
          loc == '/logs';

      if (srvState.servers.isEmpty && !isAuthRoute && !isShareRoute) {
        if (loc != '/' && !state.uri.hasScheme) {
          pendingAuthRoute = fullUri;
        }
        logNav('Redirect -> /onboarding (no server configured)');
        return '/onboarding';
      }
      if (srvState.servers.isNotEmpty && loc == '/onboarding') {
        final target = pendingAuthRoute;
        pendingAuthRoute = null;
        logNav(
          'Redirect -> ${target == null ? '/' : redactRoute(target)} (authenticated)',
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
          router.go('/');
          unawaited(() async {
            final srvState = ref.read(serversProvider);
            final snackCtx = rootNavigatorKey.currentContext ?? context;
            if (srvState.servers.isEmpty) {
              if (snackCtx.mounted) {
                ScaffoldMessenger.maybeOf(snackCtx)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Sign in to a server first to join session ${action.code}.',
                    ),
                  ),
                );
              }
              return;
            }
            var matchedLocalServer = false;
            if (action.server != null && action.server!.isNotEmpty) {
              final targetNorm = normalizeServerUrl(action.server!);
              for (final s in srvState.servers) {
                if (normalizeServerUrl(s.baseUrl) == targetNorm) {
                  matchedLocalServer = true;
                  if (s.id != srvState.activeServer?.id) {
                    await ref.read(serversProvider.notifier).switchServer(s.id);
                  }
                  break;
                }
              }
            }
            final activeServer = ref.read(activeServerProvider);
            final remoteServer = (!matchedLocalServer &&
                    action.server != null &&
                    action.server!.isNotEmpty &&
                    (activeServer?.supportsFederatedSessions ?? false))
                ? normalizeServerUrl(action.server!)
                : null;
            final ok = await ref
                .read(sharedSessionControllerProvider)
                .joinByCode(action.code, remoteServer: remoteServer);
            final postCtx = rootNavigatorKey.currentContext;
            if (postCtx != null && postCtx.mounted) {
              final err = ref.read(sharedSessionProvider).lastError;
              ScaffoldMessenger.maybeOf(postCtx)?.showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Joined listening session ${action.code}'
                        : (err ?? 'Could not join session ${action.code}.'),
                  ),
                ),
              );
            }
          }());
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
            builder: (_, _) => const StatsScreen(),
          ),
          GoRoute(
            path: '/workspace',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: ModularWorkspaceScreen()),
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
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/onboarding',
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/auth',
        builder: (_, _) => const ServerListScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/auth/add',
        builder: (_, state) => AddServerScreen(
          existing:
              state.extra is ServerConfig ? state.extra as ServerConfig : null,
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/settings',
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/logs',
        builder: (_, _) => const AppLogsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/admin',
        builder: (_, _) => const ServerAdminScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/lyrics-editor/:trackId',
        builder: (_, state) => LyricsEditorScreen(
          trackId: state.pathParameters['trackId']!,
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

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
