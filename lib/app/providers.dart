import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/api/server_http_client.dart';
import '../core/api/server_url_resolver.dart';
import '../core/api/subsonic_auth.dart';
import '../core/api/subsonic_client.dart';
import '../core/api/subsonic_models.dart';
import '../core/audio/equalizer.dart';
import '../core/audio/media_kit_player_service.dart';
import '../core/audio/mobile_audio_player_service.dart';
import '../core/audio/playback_controller.dart';
import '../core/audio/playback_quality.dart';
import '../core/audio/player_service.dart';
import '../core/audio/queue_engine.dart';
import '../core/audio/visualizer_config.dart';
import '../core/cache/audio_stream_cache.dart';
import '../core/cache/cover_disk_cache.dart';
import '../core/cache/server_cache.dart';
import '../core/cache/swr_notifier.dart';
import '../core/cast/cast_bridge.dart';
import '../core/cast/cast_controller.dart';
import '../core/desktop/desktop_coordinator.dart';
import '../core/desktop/discord_rpc_service.dart';
import '../core/desktop/shortcut_bindings.dart';
import '../core/desktop/update_service.dart';
import '../core/desktop/window_controls.dart';
import '../core/downloads/download_folder_service.dart';
import '../core/downloads/download_manager.dart';
import '../core/downloads/download_storage.dart';
import '../core/local_library/local_library_client.dart';
import '../core/local_library/local_library_index.dart';
import '../core/local_library/local_library_scanner.dart';
import '../core/logging/app_logger.dart';
import '../core/mix/mix_engine.dart';
import '../core/mobile/android_auto_service.dart';
import '../core/mobile/carplay_service.dart';
import '../core/mobile/mobile_wake_lock_service.dart';
import '../core/tagger/musicbrainz_oauth_service.dart';
import '../core/persistence/app_database.dart';
import '../core/persistence/secure_credential_store.dart';
import '../core/persistence/theme_bootstrap_cache.dart';
import '../core/platform/app_icon_service.dart';
import '../core/platform/tv_mode.dart';
import '../core/sessions/shared_session_controller.dart';
import '../core/sessions/shared_session_models.dart';
import '../features/workspace/workspace_layout.dart'
    show normalizeExpandedPlayerLayout, normalizeSecondaryPlayerLayout;
import '../core/theme/ambience.dart';
import '../core/theme/tokens.dart';
import '../core/updates/update_checker.dart' hide compareSemver;
import '../core/web/web_settings.dart';
import '../l10n/l10n.dart';

export '../core/local_library/local_library_index.dart' show LocalLibraryIndex;
export '../core/local_library/local_library_scanner.dart'
    show LocalLibraryScanner, LocalScanProgress;
export '../core/platform/tv_mode.dart' show TvModePreference;

/// Core singletons initialized before runApp or overridden in widget tests.
final webSettingsProvider = Provider<WebRuntimeSettings>(
  (_) => loadWebRuntimeSettings(),
);

final initialBootAppearanceProvider = Provider<BootAppearanceCache>(
  (ref) => readBootAppearanceSync(),
);

final secureCredentialStoreProvider = Provider<SecureCredentialStore>(
  (_) => createDefaultSecureCredentialStore(),
);

String _effectiveAppLocaleCode(String? appLocale) =>
    appLocale ??
    resolveKikiteLocale(
      PlatformDispatcher.instance.locales,
      AppLocalizations.supportedLocales,
    ).toString();

AppLocalizations _resolveAppL10n(String? appLocale) => lookupAppLocalizations(
  parseAppLocaleCode(appLocale) ??
      resolveKikiteLocale(
        PlatformDispatcher.instance.locales,
        AppLocalizations.supportedLocales,
      ),
);

final musicBrainzOAuthServiceProvider = Provider<MusicBrainzOAuthService>((
  ref,
) {
  final credStore = ref.read(secureCredentialStoreProvider);
  final svc = MusicBrainzOAuthService(
    credentialStore: credStore,
    l10nProvider: () => _resolveAppL10n(ref.read(settingsProvider).appLocale),
  );
  ref.onDispose(() => unawaited(svc.dispose()));
  return svc;
});

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) {
    final credStore = ref.read(secureCredentialStoreProvider);
    final db = AppDatabase(null, credStore);
    ref.onDispose(db.close);
    return db;
  },
);

class _L2InvalidationTracker {
  final Map<String, DateTime> _keys = <String, DateTime>{};
  final Map<String, DateTime> _prefixes = <String, DateTime>{};

  void markKey(String cacheKey) => _keys[cacheKey] = DateTime.now();
  void markPrefix(String prefix) => _prefixes[prefix] = DateTime.now();

  bool isInvalidated(String cacheKey, DateTime entryUpdatedAt) {
    final keyTs = _keys[cacheKey];
    if (keyTs != null && !entryUpdatedAt.isAfter(keyTs)) return true;
    for (final e in _prefixes.entries) {
      if (cacheKey.startsWith(e.key) && !entryUpdatedAt.isAfter(e.value)) {
        return true;
      }
    }
    return false;
  }
}

final _l2InvalidationTrackerProvider = Provider<_L2InvalidationTracker>(
  (ref) => _L2InvalidationTracker(),
);

final serverCacheProvider = Provider<ServerCache>((ref) {
  final tracker = ref.read(_l2InvalidationTrackerProvider);
  final db = ref.read(appDatabaseProvider);
  return ServerCache(
    onInvalidate: (serverId, key) {
      String? l2Key;
      if (key.startsWith('album::')) {
        l2Key = 'album::$serverId::${key.substring(7)}';
      } else if (key.startsWith('artist::')) {
        l2Key = 'artist::$serverId::${key.substring(8)}';
      } else if (key.startsWith('playlist::')) {
        l2Key = 'playlist::$serverId::${key.substring(10)}';
      }
      if (l2Key != null) {
        tracker.markKey(l2Key);
        unawaited(db.deleteUiCache(serverId, l2Key).catchError((_) {}));
      }
    },
    onInvalidatePrefix: (serverId, keyPrefix) {
      if (keyPrefix == 'lyrics::') {
        final prefix = 'lyrics::$serverId::';
        tracker.markPrefix(prefix);
        unawaited(
          db.deleteUiCacheByPrefix(serverId, prefix).catchError((_) {}),
        );
      } else if (keyPrefix.startsWith('lyrics::')) {
        final rest = keyPrefix.substring(8);
        final sep = rest.indexOf('::');
        final trackId = sep >= 0 ? rest.substring(0, sep) : rest;
        if (trackId.isNotEmpty) {
          final legacyKey = 'lyrics::$serverId::$trackId';
          final prefix = '$legacyKey::';
          tracker.markKey(legacyKey);
          tracker.markPrefix(prefix);
          unawaited(db.deleteUiCache(serverId, legacyKey).catchError((_) {}));
          unawaited(
            db.deleteUiCacheByPrefix(serverId, prefix).catchError((_) {}),
          );
        }
      } else if (keyPrefix == 'album::' ||
          keyPrefix == 'artist::' ||
          keyPrefix == 'playlist::') {
        final prefix = '$keyPrefix$serverId::';
        tracker.markPrefix(prefix);
        unawaited(
          db.deleteUiCacheByPrefix(serverId, prefix).catchError((_) {}),
        );
      }
    },
  );
});

/// Dynamic [http.Client] for [coverDiskCacheProvider] that resolves the
/// matching [ServerConfig] for each request host so server-scoped
/// `customHeaders` and `allowSelfSignedCert` are honored without leaking
/// credentials or headers to third-party hosts.
class _ServerScopedCoverHttpClient extends http.BaseClient {
  _ServerScopedCoverHttpClient(this._readServers);

  final List<ServerConfig> Function() _readServers;
  final Map<String, ({String signature, http.Client client})> _serverClients =
      {};
  http.Client? _fallbackClient;
  bool _closed = false;

  static String _serverSignature(ServerConfig s) {
    final headers = sanitizeCustomHeaders(s.customHeaders);
    final sortedKeys = headers.keys.toList()..sort();
    final headerPart = [
      for (final k in sortedKeys) '$k=${headers[k]}',
    ].join('\u0000');
    final hosts = allowedHostsForServer(s).toList()..sort();
    return '${s.allowSelfSignedCert}|${hosts.join(',')}|$headerPart';
  }

  http.Client _clientForUri(Uri uri) {
    final host = uri.host.trim().toLowerCase();
    if (host.isNotEmpty) {
      for (final srv in _readServers()) {
        if (allowedHostsForServer(srv).contains(host)) {
          final sig = _serverSignature(srv);
          final cached = _serverClients[srv.id];
          if (cached != null && cached.signature == sig) {
            return cached.client;
          }
          cached?.client.close();
          final created = createServerHttpClient(srv);
          _serverClients[srv.id] = (signature: sig, client: created);
          return created;
        }
      }
    }
    return _fallbackClient ??= http.Client();
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (_closed) {
      throw http.ClientException('Cover HTTP client is closed', request.url);
    }
    return _clientForUri(request.url).send(request);
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    for (final entry in _serverClients.values) {
      entry.client.close();
    }
    _serverClients.clear();
    _fallbackClient?.close();
    _fallbackClient = null;
    super.close();
  }
}

final coverDiskCacheProvider = Provider<CoverDiskCache>((ref) {
  final disabledInTest =
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  if (disabledInTest) {
    final cache = CoverDiskCache.disabled();
    ref.onDispose(cache.dispose);
    return cache;
  }
  final httpClient = _ServerScopedCoverHttpClient(() {
    if (!ref.mounted) return const [];
    final srvState = ref.read(serversProvider);
    final active = srvState.activeServer;
    return [
      ?active,
      for (final s in srvState.servers)
        if (active == null || s.id != active.id) s,
    ];
  });
  final cache = CoverDiskCache(httpClient: httpClient);
  ref.onDispose(() {
    cache.dispose();
    httpClient.close();
  });
  return cache;
});

final audioStreamCacheProvider = Provider<AudioStreamCache>((ref) {
  final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  final cache = isTest ? AudioStreamCache.disabled() : AudioStreamCache();
  ref.onDispose(cache.dispose);
  return cache;
});

final ambienceExtractorProvider = Provider<AmbienceExtractor>((ref) {
  final extractor = AmbienceExtractor();
  ref.onDispose(extractor.dispose);
  return extractor;
});

class AppLogsNotifier extends Notifier<List<AppLog>> {
  @override
  List<AppLog> build() {
    final logger = ref.watch(appLoggerProvider);
    void onEntry(AppLog entry) {
      if (!ref.mounted) return;
      Future.microtask(() {
        if (!ref.mounted) return;
        final next = <AppLog>[entry, ...state];
        if (next.length > AppDatabase.maxAppLogEntries) {
          state = next.sublist(0, AppDatabase.maxAppLogEntries);
        } else {
          state = next;
        }
      });
    }

    logger.addEntryListener(onEntry);
    ref.onDispose(() => logger.removeEntryListener(onEntry));
    unawaited(refresh());
    return const [];
  }

  Future<void> refresh() async {
    final rows = await ref.read(appDatabaseProvider).loadAppLogs();
    if (!ref.mounted) return;
    state = rows;
  }

  void setLogs(List<AppLog> rows) {
    if (!ref.mounted) return;
    state = rows;
  }

  Future<void> clear() async {
    await ref.read(appDatabaseProvider).clearAppLogs();
    if (!ref.mounted) return;
    state = const [];
  }
}

final appLogsProvider =
    NotifierProvider.autoDispose<AppLogsNotifier, List<AppLog>>(
      AppLogsNotifier.new,
    );

final appLoggerProvider = Provider<AppLogger>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final logger = AppLogger(db);
  ref.onDispose(logger.dispose);
  return logger;
});

enum SearchSongTapBehavior {
  singleTrack('single'),
  songMix('mix'),
  searchResults('results');

  const SearchSongTapBehavior(this.id);

  final String id;

  static SearchSongTapBehavior fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return SearchSongTapBehavior.singleTrack;
  }
}

@immutable
class SettingsState {
  const SettingsState({
    this.themeMode = AppThemeMode.dark,
    this.followSystemTheme = false,
    this.lightThemeMode = AppThemeMode.light,
    this.darkThemeMode = AppThemeMode.dark,
    this.accent = AppAccent.teal,
    this.appLocale,
    this.dynamicAppIcon = false,
    this.ambienceStyle = AmbienceStyle.blur,
    this.audioQuality = AudioQualityPreset.max,
    this.mobileAudioQuality = AudioQualityPreset.opus192,
    this.serverTranscodeProfile,
    this.mobileServerTranscodeProfile,
    this.replayGainMode = ReplayGainMode.auto,
    this.replayGainPreAmpDb = 0.0,
    this.gaplessEnabled = true,
    this.searchSongTapBehavior = SearchSongTapBehavior.singleTrack,
    this.audioDeviceId = 'auto',
    this.equalizerConfig = const EqualizerConfig.flat(),
    this.customEqualizerPresets = const <EqualizerPreset>[],
    this.audioExclusiveMode = false,
    this.skipSilence = false,
    this.monoDownmix = false,
    this.stereoBalance = 0.0,
    this.pitchSemitones = 0.0,
    this.crossfadeSeconds = 0,
    this.adaptiveQuality = false,
    this.networkCondition = NetworkCondition.wifi,
    this.autoExtendEnabled = false,
    this.prioritizeServerQueue = false,
    this.miniPlayerSwipeDownToDismiss = true,
    this.volume = 1.0,
    this.downloadFormat = DownloadFormatPreset.sameAsStreaming,
    this.downloadServerTranscodeProfile,
    this.downloadCapMb = 4096,
    this.offlineMaxStorageBytes = 0,
    this.coverCacheMaxBytes = defaultCoverCacheMaxBytes,
    this.audioCacheMaxBytes = AudioStreamCache.defaultMaxBytes,
    this.wifiOnlyDownloads = false,
    this.autoDownloadStarred = false,
    this.offlineMode = false,
    this.autoSyncDownloads = false,
    this.shortcutBindings = ShortcutBindings.defaults,
    this.downloadsCustomRootUri,
    this.downloadsCustomRootLabel,
    this.keepScreenOnWhilePlaying = false,
    this.checkUpdatesEnabled = true,
    this.dismissedUpdateVersion,
    this.lastUpdateCheckMs,
    this.wakeLockEnabled = false,
    this.desktopCustomTitleBar = false,
    this.liveDesktopCustomTitleBar,
    this.desktopCustomTitleBarRestartPending = false,
    this.desktopWindowTransparent = false,
    this.desktopWindowOpacity = 0.82,
    this.minimizeToTray = false,
    this.discordRpcEnabled = false,
    this.discordShowWhenPaused = true,
    this.discordDisplayType = 0,
    this.discordClientId = DiscordRpcConfig.defaultClientId,
    this.discordActivityType = 2,
    this.discordShowTimestamps = true,
    this.discordImagePriority = DiscordImagePriority.server,
    this.extFormPost = true,
    this.extSongLyrics = true,
    this.extSongLyricsV2 = true,
    this.extSonicSimilarity = true,
    this.extIndexBasedQueue = true,
    this.extPlaybackReport = true,
    this.extTranscodeOffset = true,
    this.showDesktopTopSearchBar = true,
    this.libraryTableView = false,
    this.rightPanelOpen = false,
    this.rightPanelWidth = 340.0,
    this.expandedPlayerLayout = 'immersive',
    this.expandedSecondaryLayout = 'lyrics_focus',
    this.expandedShowAudioSpecs = true,
    this.expandedShowBottomBar = false,
    this.expandedShowSidePanel = true,
    this.expandedDefaultPanelTab = 'lyrics',
    this.expandedShowVisualizer = false,
    this.visualizerBarCount = kDefaultVisualizerBarCount,
    this.visualizerSensitivity = kDefaultVisualizerSensitivity,
    this.visualizerSmoothing = kDefaultVisualizerSmoothing,
    this.visualizerBarGap = kDefaultVisualizerBarGap,
    this.visualizerStyle = kDefaultVisualizerStyle,
    this.visualizerPeakHold = kDefaultVisualizerPeakHold,
    this.sessionDeviceId = '',
    this.sessionDeviceName = '',
    this.guestDisplayName = '',
    this.tvModePreference = TvModePreference.auto,
    this.tvScreensaverSeconds = 20,
    this.tvOledBurnInShift = true,
    this.tvAutoAdvertiseSession = true,
    this.loaded = false,
  });

  final AppThemeMode themeMode;
  final bool followSystemTheme;
  final AppThemeMode lightThemeMode;
  final AppThemeMode darkThemeMode;
  final AppAccent accent;
  /// Persisted UI locale code (e.g. `'en'`, `'zh'`, `'zh_TW'`, `'ja'`, ...),
  /// or `null` to follow the operating system locale.
  final String? appLocale;
  final bool dynamicAppIcon;
  final AmbienceStyle ambienceStyle;
  final AudioQualityPreset audioQuality;
  final AudioQualityPreset mobileAudioQuality;
  final TranscodeProfileSelection? serverTranscodeProfile;
  final TranscodeProfileSelection? mobileServerTranscodeProfile;
  final ReplayGainMode replayGainMode;
  final double replayGainPreAmpDb;
  final bool gaplessEnabled;
  final SearchSongTapBehavior searchSongTapBehavior;
  final String audioDeviceId;
  final EqualizerConfig equalizerConfig;
  final List<EqualizerPreset> customEqualizerPresets;
  final bool audioExclusiveMode;
  final bool skipSilence;
  final bool monoDownmix;
  final double stereoBalance;
  final double pitchSemitones;
  final int crossfadeSeconds;

  AudioDspConfig get audioDspConfig => AudioDspConfig(
    audioExclusiveMode: audioExclusiveMode,
    skipSilence: skipSilence,
    monoDownmix: monoDownmix,
    stereoBalance: stereoBalance,
    pitchSemitones: pitchSemitones,
  );
  final bool adaptiveQuality;
  final NetworkCondition networkCondition;
  final bool autoExtendEnabled;
  final bool prioritizeServerQueue;
  final bool miniPlayerSwipeDownToDismiss;
  final double volume;
  static const int defaultCoverCacheMaxBytes = 500 * 1024 * 1024;

  final DownloadFormatPreset downloadFormat;
  final TranscodeProfileSelection? downloadServerTranscodeProfile;
  final int downloadCapMb;
  final int offlineMaxStorageBytes;
  final int coverCacheMaxBytes;
  final int audioCacheMaxBytes;
  final bool wifiOnlyDownloads;
  final bool autoDownloadStarred;
  final bool offlineMode;
  final bool autoSyncDownloads;
  final ShortcutBindings shortcutBindings;
  final String? downloadsCustomRootUri;
  final String? downloadsCustomRootLabel;
  final bool keepScreenOnWhilePlaying;
  final bool checkUpdatesEnabled;
  final String? dismissedUpdateVersion;
  final int? lastUpdateCheckMs;
  final bool wakeLockEnabled;
  final bool desktopCustomTitleBar;
  final bool? liveDesktopCustomTitleBar;
  final bool desktopCustomTitleBarRestartPending;
  final bool desktopWindowTransparent;
  final double desktopWindowOpacity;
  final bool minimizeToTray;
  final bool discordRpcEnabled;
  final bool discordShowWhenPaused;
  final int discordDisplayType;
  final String discordClientId;
  final int discordActivityType;
  final bool discordShowTimestamps;
  final DiscordImagePriority discordImagePriority;
  final bool extFormPost;
  final bool extSongLyrics;
  final bool extSongLyricsV2;
  final bool extSonicSimilarity;
  final bool extIndexBasedQueue;
  final bool extPlaybackReport;
  final bool extTranscodeOffset;
  final bool showDesktopTopSearchBar;
  final bool libraryTableView;
  final bool rightPanelOpen;
  final double rightPanelWidth;
  final String expandedPlayerLayout;
  final String expandedSecondaryLayout;
  final bool expandedShowAudioSpecs;
  final bool expandedShowBottomBar;
  final bool expandedShowSidePanel;
  final String expandedDefaultPanelTab;
  final bool expandedShowVisualizer;
  final int visualizerBarCount;
  final double visualizerSensitivity;
  final double visualizerSmoothing;
  final double visualizerBarGap;
  final String visualizerStyle;
  final bool visualizerPeakHold;
  final String sessionDeviceId;
  final String sessionDeviceName;
  final String guestDisplayName;
  final TvModePreference tvModePreference;
  final int tvScreensaverSeconds;
  final bool tvOledBurnInShift;
  final bool tvAutoAdvertiseSession;
  final bool loaded;

  bool get effectiveDesktopCustomTitleBar =>
      liveDesktopCustomTitleBar ?? desktopCustomTitleBar;

  AppThemeMode effectiveThemeModeFor(Brightness brightness) {
    if (!followSystemTheme) return themeMode;
    return brightness == Brightness.light ? lightThemeMode : darkThemeMode;
  }

  AppThemeMode get effectiveThemeMode =>
      effectiveThemeModeFor(PlatformDispatcher.instance.platformBrightness);

  DiscordRpcConfig get discordRpcConfig => DiscordRpcConfig(
    enabled: discordRpcEnabled,
    showWhenPaused: discordShowWhenPaused,
    displayType: discordDisplayType,
    clientId: discordClientId,
    activityType: discordActivityType,
    showTimestamps: discordShowTimestamps,
    imagePriority: discordImagePriority,
  );

  SettingsState copyWith({
    AppThemeMode? themeMode,
    bool? followSystemTheme,
    AppThemeMode? lightThemeMode,
    AppThemeMode? darkThemeMode,
    AppAccent? accent,
    String? appLocale,
    bool clearAppLocale = false,
    bool? dynamicAppIcon,
    AmbienceStyle? ambienceStyle,
    AudioQualityPreset? audioQuality,
    AudioQualityPreset? mobileAudioQuality,
    TranscodeProfileSelection? serverTranscodeProfile,
    bool clearServerTranscodeProfile = false,
    TranscodeProfileSelection? mobileServerTranscodeProfile,
    bool clearMobileServerTranscodeProfile = false,
    ReplayGainMode? replayGainMode,
    double? replayGainPreAmpDb,
    bool? gaplessEnabled,
    SearchSongTapBehavior? searchSongTapBehavior,
    String? audioDeviceId,
    EqualizerConfig? equalizerConfig,
    List<EqualizerPreset>? customEqualizerPresets,
    bool? audioExclusiveMode,
    bool? skipSilence,
    bool? monoDownmix,
    double? stereoBalance,
    double? pitchSemitones,
    int? crossfadeSeconds,
    bool? adaptiveQuality,
    NetworkCondition? networkCondition,
    bool? autoExtendEnabled,
    bool? prioritizeServerQueue,
    bool? miniPlayerSwipeDownToDismiss,
    double? volume,
    DownloadFormatPreset? downloadFormat,
    TranscodeProfileSelection? downloadServerTranscodeProfile,
    bool clearDownloadServerTranscodeProfile = false,
    int? downloadCapMb,
    int? offlineMaxStorageBytes,
    int? coverCacheMaxBytes,
    int? audioCacheMaxBytes,
    bool? wifiOnlyDownloads,
    bool? autoDownloadStarred,
    bool? offlineMode,
    bool? autoSyncDownloads,
    ShortcutBindings? shortcutBindings,
    String? downloadsCustomRootUri,
    bool clearDownloadsCustomRoot = false,
    String? downloadsCustomRootLabel,
    bool? keepScreenOnWhilePlaying,
    bool? checkUpdatesEnabled,
    String? dismissedUpdateVersion,
    bool clearDismissedUpdateVersion = false,
    int? lastUpdateCheckMs,
    bool clearLastUpdateCheckMs = false,
    bool? wakeLockEnabled,
    bool? desktopCustomTitleBar,
    bool? liveDesktopCustomTitleBar,
    bool? desktopCustomTitleBarRestartPending,
    bool? desktopWindowTransparent,
    double? desktopWindowOpacity,
    bool? minimizeToTray,
    bool? discordRpcEnabled,
    bool? discordShowWhenPaused,
    int? discordDisplayType,
    String? discordClientId,
    int? discordActivityType,
    bool? discordShowTimestamps,
    DiscordImagePriority? discordImagePriority,
    bool? extFormPost,
    bool? extSongLyrics,
    bool? extSongLyricsV2,
    bool? extSonicSimilarity,
    bool? extIndexBasedQueue,
    bool? extPlaybackReport,
    bool? extTranscodeOffset,
    bool? showDesktopTopSearchBar,
    bool? libraryTableView,
    bool? rightPanelOpen,
    double? rightPanelWidth,
    String? expandedPlayerLayout,
    String? expandedSecondaryLayout,
    bool? expandedShowAudioSpecs,
    bool? expandedShowBottomBar,
    bool? expandedShowSidePanel,
    String? expandedDefaultPanelTab,
    bool? expandedShowVisualizer,
    int? visualizerBarCount,
    double? visualizerSensitivity,
    double? visualizerSmoothing,
    double? visualizerBarGap,
    String? visualizerStyle,
    bool? visualizerPeakHold,
    String? sessionDeviceId,
    String? sessionDeviceName,
    String? guestDisplayName,
    TvModePreference? tvModePreference,
    int? tvScreensaverSeconds,
    bool? tvOledBurnInShift,
    bool? tvAutoAdvertiseSession,
    bool? loaded,
  }) => SettingsState(
    themeMode: themeMode ?? this.themeMode,
    followSystemTheme: followSystemTheme ?? this.followSystemTheme,
    lightThemeMode: lightThemeMode ?? this.lightThemeMode,
    darkThemeMode: darkThemeMode ?? this.darkThemeMode,
    accent: accent ?? this.accent,
    appLocale: clearAppLocale ? null : (appLocale ?? this.appLocale),
    dynamicAppIcon: dynamicAppIcon ?? this.dynamicAppIcon,
    ambienceStyle: ambienceStyle ?? this.ambienceStyle,
    audioQuality: audioQuality ?? this.audioQuality,
    mobileAudioQuality: mobileAudioQuality ?? this.mobileAudioQuality,
    serverTranscodeProfile: clearServerTranscodeProfile
        ? null
        : (serverTranscodeProfile ?? this.serverTranscodeProfile),
    mobileServerTranscodeProfile: clearMobileServerTranscodeProfile
        ? null
        : (mobileServerTranscodeProfile ?? this.mobileServerTranscodeProfile),
    replayGainMode: replayGainMode ?? this.replayGainMode,
    replayGainPreAmpDb: replayGainPreAmpDb ?? this.replayGainPreAmpDb,
    gaplessEnabled: gaplessEnabled ?? this.gaplessEnabled,
    searchSongTapBehavior:
        searchSongTapBehavior ?? this.searchSongTapBehavior,
    audioDeviceId: audioDeviceId ?? this.audioDeviceId,
    equalizerConfig: equalizerConfig ?? this.equalizerConfig,
    customEqualizerPresets:
        customEqualizerPresets ?? this.customEqualizerPresets,
    audioExclusiveMode: audioExclusiveMode ?? this.audioExclusiveMode,
    skipSilence: skipSilence ?? this.skipSilence,
    monoDownmix: monoDownmix ?? this.monoDownmix,
    stereoBalance: stereoBalance ?? this.stereoBalance,
    pitchSemitones: pitchSemitones ?? this.pitchSemitones,
    crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
    adaptiveQuality: adaptiveQuality ?? this.adaptiveQuality,
    networkCondition: networkCondition ?? this.networkCondition,
    autoExtendEnabled: autoExtendEnabled ?? this.autoExtendEnabled,
    prioritizeServerQueue:
        prioritizeServerQueue ?? this.prioritizeServerQueue,
    miniPlayerSwipeDownToDismiss:
        miniPlayerSwipeDownToDismiss ?? this.miniPlayerSwipeDownToDismiss,
    volume: volume ?? this.volume,
    downloadFormat: downloadFormat ?? this.downloadFormat,
    downloadServerTranscodeProfile: clearDownloadServerTranscodeProfile
        ? null
        : (downloadServerTranscodeProfile ??
              this.downloadServerTranscodeProfile),
    downloadCapMb: downloadCapMb ?? this.downloadCapMb,
    offlineMaxStorageBytes:
        offlineMaxStorageBytes ?? this.offlineMaxStorageBytes,
    coverCacheMaxBytes: coverCacheMaxBytes ?? this.coverCacheMaxBytes,
    audioCacheMaxBytes: audioCacheMaxBytes ?? this.audioCacheMaxBytes,
    wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
    autoDownloadStarred: autoDownloadStarred ?? this.autoDownloadStarred,
    offlineMode: offlineMode ?? this.offlineMode,
    autoSyncDownloads: autoSyncDownloads ?? this.autoSyncDownloads,
    shortcutBindings: shortcutBindings ?? this.shortcutBindings,
    downloadsCustomRootUri: clearDownloadsCustomRoot
        ? null
        : (downloadsCustomRootUri ?? this.downloadsCustomRootUri),
    downloadsCustomRootLabel: clearDownloadsCustomRoot
        ? null
        : (downloadsCustomRootLabel ?? this.downloadsCustomRootLabel),
    keepScreenOnWhilePlaying:
        keepScreenOnWhilePlaying ?? this.keepScreenOnWhilePlaying,
    checkUpdatesEnabled: checkUpdatesEnabled ?? this.checkUpdatesEnabled,
    dismissedUpdateVersion: clearDismissedUpdateVersion
        ? null
        : (dismissedUpdateVersion ?? this.dismissedUpdateVersion),
    lastUpdateCheckMs: clearLastUpdateCheckMs
        ? null
        : (lastUpdateCheckMs ?? this.lastUpdateCheckMs),
    wakeLockEnabled: wakeLockEnabled ?? this.wakeLockEnabled,
    desktopCustomTitleBar: desktopCustomTitleBar ?? this.desktopCustomTitleBar,
    liveDesktopCustomTitleBar:
        liveDesktopCustomTitleBar ?? this.liveDesktopCustomTitleBar,
    desktopCustomTitleBarRestartPending:
        desktopCustomTitleBarRestartPending ??
        this.desktopCustomTitleBarRestartPending,
    desktopWindowTransparent:
        desktopWindowTransparent ?? this.desktopWindowTransparent,
    desktopWindowOpacity: desktopWindowOpacity ?? this.desktopWindowOpacity,
    minimizeToTray: minimizeToTray ?? this.minimizeToTray,
    discordRpcEnabled: discordRpcEnabled ?? this.discordRpcEnabled,
    discordShowWhenPaused: discordShowWhenPaused ?? this.discordShowWhenPaused,
    discordDisplayType: discordDisplayType ?? this.discordDisplayType,
    discordClientId: discordClientId ?? this.discordClientId,
    discordActivityType: discordActivityType ?? this.discordActivityType,
    discordShowTimestamps: discordShowTimestamps ?? this.discordShowTimestamps,
    discordImagePriority: discordImagePriority ?? this.discordImagePriority,
    extFormPost: extFormPost ?? this.extFormPost,
    extSongLyrics: extSongLyrics ?? this.extSongLyrics,
    extSongLyricsV2: extSongLyricsV2 ?? this.extSongLyricsV2,
    extSonicSimilarity: extSonicSimilarity ?? this.extSonicSimilarity,
    extIndexBasedQueue: extIndexBasedQueue ?? this.extIndexBasedQueue,
    extPlaybackReport: extPlaybackReport ?? this.extPlaybackReport,
    extTranscodeOffset: extTranscodeOffset ?? this.extTranscodeOffset,
    showDesktopTopSearchBar:
        showDesktopTopSearchBar ?? this.showDesktopTopSearchBar,
    libraryTableView: libraryTableView ?? this.libraryTableView,
    rightPanelOpen: rightPanelOpen ?? this.rightPanelOpen,
    rightPanelWidth: rightPanelWidth ?? this.rightPanelWidth,
    expandedPlayerLayout: expandedPlayerLayout ?? this.expandedPlayerLayout,
    expandedSecondaryLayout:
        expandedSecondaryLayout ?? this.expandedSecondaryLayout,
    expandedShowAudioSpecs:
        expandedShowAudioSpecs ?? this.expandedShowAudioSpecs,
    expandedShowBottomBar: expandedShowBottomBar ?? this.expandedShowBottomBar,
    expandedShowSidePanel: expandedShowSidePanel ?? this.expandedShowSidePanel,
    expandedDefaultPanelTab:
        expandedDefaultPanelTab ?? this.expandedDefaultPanelTab,
    expandedShowVisualizer:
        expandedShowVisualizer ?? this.expandedShowVisualizer,
    visualizerBarCount: visualizerBarCount ?? this.visualizerBarCount,
    visualizerSensitivity: visualizerSensitivity ?? this.visualizerSensitivity,
    visualizerSmoothing: visualizerSmoothing ?? this.visualizerSmoothing,
    visualizerBarGap: visualizerBarGap ?? this.visualizerBarGap,
    visualizerStyle: visualizerStyle ?? this.visualizerStyle,
    visualizerPeakHold: visualizerPeakHold ?? this.visualizerPeakHold,
    sessionDeviceId: sessionDeviceId ?? this.sessionDeviceId,
    sessionDeviceName: sessionDeviceName ?? this.sessionDeviceName,
    guestDisplayName: guestDisplayName ?? this.guestDisplayName,
    tvModePreference: tvModePreference ?? this.tvModePreference,
    tvScreensaverSeconds: tvScreensaverSeconds ?? this.tvScreensaverSeconds,
    tvOledBurnInShift: tvOledBurnInShift ?? this.tvOledBurnInShift,
    tvAutoAdvertiseSession:
        tvAutoAdvertiseSession ?? this.tvAutoAdvertiseSession,
    loaded: loaded ?? this.loaded,
  );
}

/// Marker stored in KvSettings once legacy unscoped per-user keys have been
/// migrated into the first signed-in user's scope.
const String kLegacyUserPrefsMigratedKey = '__legacy_user_prefs_migrated';

/// KvSettings key for modular workspace layouts (shared with
/// `lib/features/workspace/workspace_layout.dart`).
const String kWorkspaceLayoutsSettingKey = 'workspace.layoutsByAspect';

/// Builds a locally scoped KvSettings key for a user on a specific server:
/// `u.<serverId>.<username>.<key>`.
/// Falls back to unscoped [key] when no server/user is active.
String scopedUserSettingKey(String? serverId, String? username, String key) {
  final sid = serverId?.trim() ?? '';
  final user = username?.trim() ?? '';
  if (sid.isEmpty || user.isEmpty) return key;
  return 'u.$sid.$user.$key';
}

/// Prefix for all locally scoped KvSettings keys belonging to a user on a
/// specific server (`u.<serverId>.<username>.`).
String userSettingScopePrefix(String serverId, String username) =>
    'u.${serverId.trim()}.${username.trim()}.';

/// Migrates all locally scoped per-user settings (including workspace layouts)
/// from [oldUsername] to [newUsername] on [serverId] directly in [db].
Future<void> migrateUserSettingsScope(
  AppDatabase db,
  String serverId,
  String oldUsername,
  String newUsername,
) async {
  final sid = serverId.trim();
  final oldU = oldUsername.trim();
  final newU = newUsername.trim();
  if (sid.isEmpty || oldU.isEmpty || newU.isEmpty || oldU == newU) return;
  final all = await db.loadAllSettings();
  final oldPrefix = userSettingScopePrefix(sid, oldU);
  final newPrefix = userSettingScopePrefix(sid, newU);
  for (final entry in all.entries) {
    if (!entry.key.startsWith(oldPrefix)) continue;
    final suffix = entry.key.substring(oldPrefix.length);
    await db.setSetting('$newPrefix$suffix', entry.value);
    await db.deleteSetting(entry.key);
  }
}

/// Factory for creating short-lived [SubsonicClient] instances used by
/// [SettingsNotifier] for Onzoku user preference sync without introducing a
/// circular dependency with [subsonicClientProvider].
final userPreferencesClientFactoryProvider =
    Provider<SubsonicClient Function(ServerConfig)>(
      (ref) => (srv) => SubsonicClient(srv, logger: ref.read(appLoggerProvider)),
    );

class SettingsNotifier extends Notifier<SettingsState> {
  static const _kBootTheme = 'boot.theme';
  static const _kBootFollowSystemTheme = 'boot.followSystemTheme';
  static const _kBootLightTheme = 'boot.lightTheme';
  static const _kBootDarkTheme = 'boot.darkTheme';
  static const _kBootAccent = 'boot.accent';
  static const _kBootAmbience = 'boot.ambience';
  static const _kBootShowVisualizer = 'boot.showVisualizer';
  static const _kBootLocale = 'boot.locale';

  static const _kTheme = 'appearance.theme';
  static const _kFollowSystemTheme = 'appearance.followSystemTheme';
  static const _kLightTheme = 'appearance.lightTheme';
  static const _kDarkTheme = 'appearance.darkTheme';
  static const _kSessionDeviceId = 'sessions.deviceId';
  static const _kSessionDeviceName = 'sessions.deviceName';
  static const _kGuestDisplayName = 'sessions.guestDisplayName';
  static const _kAccent = 'appearance.accent';
  static const _kLocale = 'appearance.locale';
  static const _kDynamicAppIcon = 'appearance.dynamicAppIcon';
  static const _kAmbience = 'appearance.ambience';
  static const _kQuality = 'playback.quality';
  static const _kMobileQuality = 'playback.mobileQuality';
  static const _kServerTranscodeProfile = 'server_transcode_profile';
  static const _kMobileServerTranscodeProfile =
      'mobile_server_transcode_profile';
  static const _kReplayGain = 'playback.replayGain';
  static const _kReplayGainPreAmp = 'playback.replayGainPreAmpDb';
  static const _kGapless = 'playback.gapless';
  static const _kSearchSongTapBehavior = 'playback.search_song_tap';
  static const _kAudioDeviceId = 'playback.audioDeviceId';
  static const _kEqualizerConfig = 'playback.equalizerConfig';
  static const _kCustomEqualizerPresets = 'playback.customEqualizerPresets';
  static const _kAudioExclusiveMode = 'playback.audioExclusiveMode';
  static const _kSkipSilence = 'playback.skipSilence';
  static const _kMonoDownmix = 'playback.monoDownmix';
  static const _kStereoBalance = 'playback.stereoBalance';
  static const _kPitchSemitones = 'playback.pitchSemitones';
  static const _kCrossfadeSeconds = 'playback.crossfadeSeconds';
  static const _kAdaptiveQuality = 'playback.adaptiveQuality';
  static const _kNetworkCondition = 'playback.networkCondition';
  static const _kAutoExtend = 'playback.autoExtend';
  static const _kPrioritizeServerQueue = 'playback.prioritizeServerQueue';
  static const _kMiniPlayerSwipeDownToDismiss =
      'playback.miniPlayerSwipeDownToDismiss';
  static const _kVolume = 'playback.volume';
  static const _kDownloadFormat = 'downloads.format';
  static const _kDownloadServerTranscodeProfile =
      'downloads.serverTranscodeProfile';
  static const _kDownloadCapMb = 'downloads.capMb';
  static const _kOfflineMaxStorageBytes = 'downloads.offlineMaxStorageBytes';
  static const _kCoverCacheMaxBytes = 'cache.coverMaxBytes';
  static const _kAudioCacheMaxBytes = 'cache.audioMaxBytes';
  static const _kWifiOnlyDownloads = 'downloads.wifiOnly';
  static const _kAutoDownloadStarred = 'downloads.autoDownloadStarred';
  static const _kOfflineMode = 'downloads.offlineMode';
  static const _kAutoSyncDownloads = 'downloads.autoSyncDownloads';
  static const _kShortcutBindings = 'desktop.shortcutBindings';
  static const _kDownloadsCustomRootUri = 'downloads_custom_root_uri';
  static const _kDownloadsCustomRootLabel = 'downloads_custom_root_label';
  static const _kKeepScreenOnWhilePlaying = 'playback.keepScreenOnWhilePlaying';
  static const _kCheckUpdatesEnabled = 'updates.checkEnabled';
  static const _kDismissedUpdateVersion = 'updates.dismissedVersion';
  static const _kLastUpdateCheckMs = 'updates.lastCheckMs';
  static const _kWakeLock = 'desktop.wakeLock';
  static const _kDesktopCustomTitleBar = 'desktop_custom_title_bar';
  static const _kDesktopWindowTransparent = 'desktop.windowTransparent';
  static const _kDesktopWindowOpacity = 'desktop.windowOpacity';
  static const _kMinimizeToTray = 'desktop.minimizeToTray';
  static const _kDiscordRpc = 'desktop.discordRpc';
  static const _kDiscordPaused = 'desktop.discordShowWhenPaused';
  static const _kDiscordDisplay = 'desktop.discordDisplayType';
  static const _kDiscordClientId = 'desktop.discordClientId';
  static const _kDiscordActivityType = 'desktop.discordActivityType';
  static const _kDiscordShowTime = 'desktop.discordShowTimestamps';
  static const _kDiscordImagePriority = 'desktop.discordImagePriority';
  static const _kExtFormPost = 'ext.formPost';
  static const _kExtSongLyrics = 'ext.songLyrics';
  static const _kExtSongLyricsV2 = 'ext.songLyricsV2';
  static const _kExtSonicSimilarity = 'ext.sonicSimilarity';
  static const _kExtIndexBasedQueue = 'ext.indexBasedQueue';
  static const _kExtPlaybackReport = 'ext.playbackReport';
  static const _kExtTranscodeOffset = 'ext.transcodeOffset';
  static const _kShowDesktopTopSearchBar = 'ui.showDesktopTopSearchBar';
  static const _kLibraryTableView = 'ui.libraryTableView';
  static const _kRightPanelOpen = 'ui.rightPanelOpen';
  static const _kRightPanelWidth = 'ui.rightPanelWidth';
  static const _kExpandedPlayerLayout = 'player.expandedLayout';
  static const _kExpandedSecondaryLayout = 'player.expandedSecondaryLayout';
  static const _kExpandedShowAudioSpecs = 'player.expandedShowAudioSpecs';
  static const _kExpandedShowBottomBar = 'player.expandedShowBottomBar';
  static const _kExpandedShowSidePanel = 'player.expandedShowSidePanel';
  static const _kExpandedDefaultPanelTab = 'player.expandedDefaultPanelTab';
  static const _kExpandedShowVisualizer = 'player.expandedShowVisualizer';
  static const _kVisualizerBarCount = 'player.visualizerBarCount';
  static const _kVisualizerSensitivity = 'player.visualizerSensitivity';
  static const _kVisualizerSmoothing = 'player.visualizerSmoothing';
  static const _kVisualizerBarGap = 'player.visualizerBarGap';
  static const _kVisualizerStyle = 'player.visualizerStyle';
  static const _kVisualizerPeakHold = 'player.visualizerPeakHold';
  static const _kTvMode = 'ui.tvMode';
  static const _kTvScreensaverSeconds = 'tv.screensaverSeconds';
  static const _kTvOledBurnInShift = 'tv.oledShift';
  static const _kTvAutoAdvertiseSession = 'tv.autoAdvertiseSession';

  /// Per-user synced preference keys managed by [SettingsNotifier].
  /// All other keys remain device-local and are never synced across devices.
  static const Set<String> userScopedKeys = <String>{
    _kTheme,
    _kFollowSystemTheme,
    _kLightTheme,
    _kDarkTheme,
    _kAccent,
    _kLocale,
    _kAmbience,
    _kQuality,
    _kReplayGain,
    _kReplayGainPreAmp,
    _kGapless,
    _kSearchSongTapBehavior,
    _kEqualizerConfig,
    _kCrossfadeSeconds,
    _kAutoExtend,
    _kMiniPlayerSwipeDownToDismiss,
    _kShowDesktopTopSearchBar,
    _kLibraryTableView,
    _kRightPanelOpen,
    _kRightPanelWidth,
    _kExpandedPlayerLayout,
    _kExpandedSecondaryLayout,
    _kExpandedShowAudioSpecs,
    _kExpandedShowBottomBar,
    _kExpandedShowSidePanel,
    _kExpandedDefaultPanelTab,
    _kExpandedShowVisualizer,
    _kVisualizerBarCount,
    _kVisualizerSensitivity,
    _kVisualizerSmoothing,
    _kVisualizerBarGap,
    _kVisualizerStyle,
    _kVisualizerPeakHold,
  };

  /// All per-user keys eligible for legacy unscoped migration and Onzoku sync.
  static const Set<String> allSyncedUserKeys = <String>{
    ...userScopedKeys,
    kWorkspaceLayoutsSettingKey,
  };

  /// Debounce window before pushing modified per-user preferences to Onzoku.
  @visibleForTesting
  static Duration syncPushDebounce = const Duration(milliseconds: 600);

  bool _hasLiveNetworkCondition = false;
  bool _hasUserVolume = false;
  BootAppearanceCache _bootAppearance = const BootAppearanceCache();
  BootAppearanceCache? _persistedBootAppearance;
  Timer? _syncPushTimer;
  ServerConfig? _pendingPushServer;
  int _pendingPushGen = 0;
  final Set<String> _dirtyKeys = <String>{};
  int _scopeGeneration = 0;
  ({String id, String username})? _activeScope;
  ({String id, String username})? _lastSyncedScope;
  void Function(double)? _onVolumeLoaded;
  void Function(SettingsState)? _onPlaybackSettingsLoaded;
  void Function(SettingsState)? _onDownloadSettingsLoaded;
  void Function(String)? _onWorkspaceLayoutSynced;

  void registerVolumeSync(void Function(double)? cb) {
    _onVolumeLoaded = cb;
  }

  void registerPlaybackSettingsSync(void Function(SettingsState)? cb) {
    _onPlaybackSettingsLoaded = cb;
  }

  void registerDownloadSettingsSync(void Function(SettingsState)? cb) {
    _onDownloadSettingsLoaded = cb;
  }

  void registerWorkspaceLayoutSync(void Function(String)? cb) {
    _onWorkspaceLayoutSynced = cb;
  }

  @override
  SettingsState build() {
    ref.onDispose(() {
      _syncPushTimer?.cancel();
      _syncPushTimer = null;
      _pendingPushServer = null;
    });
    ref.listen<ServerConfig?>(activeServerProvider, _handleActiveServerChanged);
    ref.listen<bool>(
      serversProvider.select((s) => s.reachable),
      (prev, next) {
        if (prev == false && next == true) {
          final srv = _activeUserServer();
          final scope = _scopeFor(srv);
          if (srv != null && srv.isOnzoku && scope != null) {
            if (_lastSyncedScope != scope) {
              unawaited(_pullFromOnzoku(srv, _scopeGeneration));
            } else if (_dirtyKeys.isNotEmpty) {
              unawaited(_pushToOnzokuNow(srv, _scopeGeneration));
            }
          }
        }
      },
    );
    final boot = ref.read(initialBootAppearanceProvider);
    _bootAppearance = boot;
    unawaited(_load());
    return SettingsState(
      themeMode: AppThemeMode.fromId(boot.themeId),
      followSystemTheme: boot.followSystemTheme ?? false,
      lightThemeMode: AppThemeMode.fromId(
        boot.lightThemeId,
        fallback: AppThemeMode.light,
      ),
      darkThemeMode: AppThemeMode.fromId(
        boot.darkThemeId,
        fallback: AppThemeMode.dark,
      ),
      accent: AppAccent.fromId(boot.accentId),
      ambienceStyle: AmbienceStyle.fromId(boot.ambienceId),
      expandedShowVisualizer: boot.showVisualizer ?? false,
      appLocale: boot.localeCode,
    );
  }

  ServerConfig? _activeUserServer() {
    final srv = ref.read(activeServerProvider);
    if (srv == null) return null;
    if (srv.id.trim().isEmpty || srv.username.trim().isEmpty) return null;
    return srv;
  }

  ({String id, String username})? _scopeFor(ServerConfig? srv) {
    if (srv == null) return null;
    final sid = srv.id.trim();
    final user = srv.username.trim();
    if (sid.isEmpty || user.isEmpty) return null;
    return (id: sid, username: user);
  }

  void _handleActiveServerChanged(ServerConfig? prev, ServerConfig? next) {
    final nextScope = _scopeFor(next);
    if (nextScope != _activeScope) {
      unawaited(flushPendingSync());
      _dirtyKeys.clear();
      _activeScope = nextScope;
      _lastSyncedScope = null;
      final gen = ++_scopeGeneration;
      unawaited(_reloadUserScopeAndSync(next, gen));
      return;
    }
    if (next != null &&
        next.isOnzoku &&
        nextScope != null &&
        _lastSyncedScope != nextScope) {
      unawaited(_pullFromOnzoku(next, _scopeGeneration));
    }
  }

  Future<Map<String, String>> _resolveUserScopedMap(
    AppDatabase db,
    Map<String, String> all,
    ServerConfig? srv,
  ) async {
    final scope = _scopeFor(srv);
    if (scope == null) {
      return <String, String>{
        for (final k in userScopedKeys)
          if (all.containsKey(k)) k: all[k]!,
      };
    }
    final prefix = userSettingScopePrefix(scope.id, scope.username);
    final userMap = <String, String>{};
    for (final entry in all.entries) {
      if (entry.key.startsWith(prefix)) {
        userMap[entry.key.substring(prefix.length)] = entry.value;
      }
    }
    if (userMap.isEmpty && all[kLegacyUserPrefsMigratedKey] != 'true') {
      final legacyPresent = <String, String>{
        for (final k in allSyncedUserKeys)
          if (all.containsKey(k)) k: all[k]!,
      };
      if (legacyPresent.isNotEmpty) {
        for (final entry in legacyPresent.entries) {
          await db.setSetting('$prefix${entry.key}', entry.value);
          await db.deleteSetting(entry.key);
          if (userScopedKeys.contains(entry.key)) {
            userMap[entry.key] = entry.value;
          }
        }
        await db.setSetting(kLegacyUserPrefsMigratedKey, 'true');
      }
    }
    // Migrate legacy device-local or pre-login appearance.locale into the
    // active user's scope when they do not yet have a scoped locale value.
    if (!userMap.containsKey(_kLocale) && all.containsKey(_kLocale)) {
      final legacyLocale = all[_kLocale]!;
      await db.setSetting('$prefix$_kLocale', legacyLocale);
      await db.deleteSetting(_kLocale);
      userMap[_kLocale] = legacyLocale;
    }
    return userMap;
  }

  SettingsState _applyUserSettingsMap(
    SettingsState base,
    Map<String, String> userMap, {
    bool preserveAppearanceWhenUnset = false,
    Map<String, String>? bootFallbackMap,
  }) {
    final rgPreAmpRaw = double.tryParse(userMap[_kReplayGainPreAmp] ?? '') ?? 0.0;
    final crossfadeRaw =
        (int.tryParse(userMap[_kCrossfadeSeconds] ?? '') ?? 0).clamp(0, 12);
    EqualizerConfig parsedEq = const EqualizerConfig.flat();
    final rawEq = userMap[_kEqualizerConfig];
    if (rawEq != null && rawEq.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawEq);
        if (decoded is Map<String, dynamic>) {
          parsedEq = EqualizerConfig.fromJson(decoded);
        }
      } catch (_) {}
    }
    final parsedCustomPresets = decodeCustomEqualizerPresets(
      userMap[_kCustomEqualizerPresets],
    );
    final stereoBalanceRaw =
        double.tryParse(userMap[_kStereoBalance] ?? '') ?? 0.0;
    final pitchSemitonesRaw =
        double.tryParse(userMap[_kPitchSemitones] ?? '') ?? 0.0;
    final panelWidthRaw =
        double.tryParse(userMap[_kRightPanelWidth] ?? '') ?? 340.0;
    final rawExpandedLayout = (userMap[_kExpandedPlayerLayout] ?? '').trim();
    final rawExpandedTab = (userMap[_kExpandedDefaultPanelTab] ?? '').trim();

    final bootTheme = (bootFallbackMap?[_kBootTheme] ?? '').trim();
    final bootFollowSystem = (bootFallbackMap?[_kBootFollowSystemTheme] ?? '')
        .trim();
    final bootLightTheme = (bootFallbackMap?[_kBootLightTheme] ?? '').trim();
    final bootDarkTheme = (bootFallbackMap?[_kBootDarkTheme] ?? '').trim();
    final bootAccent = (bootFallbackMap?[_kBootAccent] ?? '').trim();
    final bootAmbience = (bootFallbackMap?[_kBootAmbience] ?? '').trim();
    final bootViz = (bootFallbackMap?[_kBootShowVisualizer] ?? '').trim();
    final bootLocale = (bootFallbackMap?[_kBootLocale] ?? '').trim();

    final resolvedTheme = userMap.containsKey(_kTheme)
        ? AppThemeMode.fromId(userMap[_kTheme])
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.themeId != null
                    ? base.themeMode
                    : (bootTheme.isNotEmpty
                          ? AppThemeMode.fromId(bootTheme)
                          : base.themeMode))
              : AppThemeMode.fromId(null));
    final resolvedFollowSystem = userMap.containsKey(_kFollowSystemTheme)
        ? userMap[_kFollowSystemTheme] == 'true'
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.followSystemTheme ??
                    (bootFollowSystem.isNotEmpty
                        ? bootFollowSystem == 'true'
                        : base.followSystemTheme))
              : false);
    final resolvedLightTheme = userMap.containsKey(_kLightTheme)
        ? AppThemeMode.fromId(
            userMap[_kLightTheme],
            fallback: AppThemeMode.light,
          )
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.lightThemeId != null
                    ? base.lightThemeMode
                    : (bootLightTheme.isNotEmpty
                          ? AppThemeMode.fromId(
                              bootLightTheme,
                              fallback: AppThemeMode.light,
                            )
                          : base.lightThemeMode))
              : AppThemeMode.light);
    final resolvedDarkTheme = userMap.containsKey(_kDarkTheme)
        ? AppThemeMode.fromId(
            userMap[_kDarkTheme],
            fallback: AppThemeMode.dark,
          )
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.darkThemeId != null
                    ? base.darkThemeMode
                    : (bootDarkTheme.isNotEmpty
                          ? AppThemeMode.fromId(
                              bootDarkTheme,
                              fallback: AppThemeMode.dark,
                            )
                          : base.darkThemeMode))
              : AppThemeMode.dark);
    final resolvedAccent = userMap.containsKey(_kAccent)
        ? AppAccent.fromId(userMap[_kAccent])
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.accentId != null
                    ? base.accent
                    : (bootAccent.isNotEmpty
                          ? AppAccent.fromId(bootAccent)
                          : base.accent))
              : AppAccent.fromId(null));
    final resolvedAmbience = userMap.containsKey(_kAmbience)
        ? AmbienceStyle.fromId(userMap[_kAmbience])
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.ambienceId != null
                    ? base.ambienceStyle
                    : (bootAmbience.isNotEmpty
                          ? AmbienceStyle.fromId(bootAmbience)
                          : base.ambienceStyle))
              : AmbienceStyle.fromId(null));
    final resolvedShowVisualizer = userMap.containsKey(_kExpandedShowVisualizer)
        ? userMap[_kExpandedShowVisualizer] == 'true'
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.showVisualizer != null
                    ? base.expandedShowVisualizer
                    : (bootViz.isNotEmpty
                          ? bootViz == 'true'
                          : base.expandedShowVisualizer))
              : false);
    final rawUserLocale = (userMap[_kLocale] ?? '').trim();
    final String? resolvedLocale = userMap.containsKey(_kLocale)
        ? (rawUserLocale.isEmpty ? null : rawUserLocale)
        : (preserveAppearanceWhenUnset
              ? (_bootAppearance.localeCode != null
                    ? base.appLocale
                    : (bootLocale.isNotEmpty ? bootLocale : base.appLocale))
              : null);
    final vizBarCountRaw =
        int.tryParse(userMap[_kVisualizerBarCount] ?? '') ??
        kDefaultVisualizerBarCount;
    final vizSensitivityRaw =
        double.tryParse(userMap[_kVisualizerSensitivity] ?? '') ??
        kDefaultVisualizerSensitivity;
    final vizSmoothingRaw =
        double.tryParse(userMap[_kVisualizerSmoothing] ?? '') ??
        kDefaultVisualizerSmoothing;
    final vizBarGapRaw =
        double.tryParse(userMap[_kVisualizerBarGap] ?? '') ??
        kDefaultVisualizerBarGap;

    return base.copyWith(
      themeMode: resolvedTheme,
      followSystemTheme: resolvedFollowSystem,
      lightThemeMode: resolvedLightTheme,
      darkThemeMode: resolvedDarkTheme,
      accent: resolvedAccent,
      ambienceStyle: resolvedAmbience,
      appLocale: resolvedLocale,
      clearAppLocale: resolvedLocale == null,
      audioQuality: AudioQualityPreset.fromId(userMap[_kQuality]),
      replayGainMode: ReplayGainMode.fromId(userMap[_kReplayGain]),
      replayGainPreAmpDb: rgPreAmpRaw.isFinite
          ? rgPreAmpRaw
                .clamp(kReplayGainMinPreAmpDb, kReplayGainMaxPreAmpDb)
                .toDouble()
          : 0.0,
      gaplessEnabled: userMap[_kGapless] != 'false',
      searchSongTapBehavior: SearchSongTapBehavior.fromId(
        userMap[_kSearchSongTapBehavior],
      ),
      equalizerConfig: parsedEq,
      customEqualizerPresets: parsedCustomPresets,
      skipSilence: userMap[_kSkipSilence] == 'true',
      monoDownmix: userMap[_kMonoDownmix] == 'true',
      stereoBalance: stereoBalanceRaw.isFinite
          ? stereoBalanceRaw.clamp(-1.0, 1.0).toDouble()
          : 0.0,
      pitchSemitones: pitchSemitonesRaw.isFinite
          ? ((pitchSemitonesRaw * 2.0).round() / 2.0)
              .clamp(kMinPitchSemitones, kMaxPitchSemitones)
              .toDouble()
          : 0.0,
      crossfadeSeconds: crossfadeRaw,
      autoExtendEnabled: userMap[_kAutoExtend] == 'true',
      miniPlayerSwipeDownToDismiss:
          userMap[_kMiniPlayerSwipeDownToDismiss] != 'false',
      showDesktopTopSearchBar: userMap[_kShowDesktopTopSearchBar] != 'false',
      libraryTableView: userMap[_kLibraryTableView] == 'true',
      rightPanelOpen: userMap[_kRightPanelOpen] == 'true',
      rightPanelWidth: panelWidthRaw.isFinite
          ? panelWidthRaw.clamp(200.0, 800.0).toDouble()
          : 340.0,
      expandedPlayerLayout: normalizeExpandedPlayerLayout(rawExpandedLayout),
      expandedSecondaryLayout: userMap.containsKey(_kExpandedSecondaryLayout)
          ? normalizeSecondaryPlayerLayout(userMap[_kExpandedSecondaryLayout])
          : 'lyrics_focus',
      expandedShowAudioSpecs: userMap[_kExpandedShowAudioSpecs] != 'false',
      expandedShowBottomBar: userMap[_kExpandedShowBottomBar] == 'true',
      expandedShowSidePanel: userMap[_kExpandedShowSidePanel] != 'false',
      expandedDefaultPanelTab: rawExpandedTab == 'queue' ? 'queue' : 'lyrics',
      expandedShowVisualizer: resolvedShowVisualizer,
      visualizerBarCount: clampVisualizerBarCount(vizBarCountRaw),
      visualizerSensitivity: clampVisualizerSensitivity(vizSensitivityRaw),
      visualizerSmoothing: clampVisualizerSmoothing(vizSmoothingRaw),
      visualizerBarGap: clampVisualizerBarGap(vizBarGapRaw),
      visualizerStyle: normalizeVisualizerStyle(userMap[_kVisualizerStyle]),
      visualizerPeakHold: userMap[_kVisualizerPeakHold] == 'true',
    );
  }

  Future<void> _load() async {
    final gen = _scopeGeneration;
    final db = ref.read(appDatabaseProvider);
    final map = await db.loadAllSettings();
    if (!ref.mounted) return;
    final srv = _activeUserServer();
    final userMap = await _resolveUserScopedMap(db, map, srv);
    if (!ref.mounted) return;
    if (gen == _scopeGeneration) {
      _activeScope = _scopeFor(srv);
    }

    final volRaw = double.tryParse(map[_kVolume] ?? '') ?? 1.0;
    final capMbRaw = int.tryParse(map[_kDownloadCapMb] ?? '') ?? 4096;
    final offlineMaxBytesRaw =
        int.tryParse(map[_kOfflineMaxStorageBytes] ?? '') ?? 0;
    final coverCacheMaxBytesRaw =
        int.tryParse(map[_kCoverCacheMaxBytes] ?? '') ??
        SettingsState.defaultCoverCacheMaxBytes;
    final audioCacheMaxBytesRaw =
        int.tryParse(map[_kAudioCacheMaxBytes] ?? '') ??
        AudioStreamCache.defaultMaxBytes;
    final rawAudioDeviceId = (map[_kAudioDeviceId] ?? '').trim();
    final rawDismissedUpdate = (map[_kDismissedUpdateVersion] ?? '').trim();
    final lastUpdateCheckRaw = int.tryParse(map[_kLastUpdateCheckMs] ?? '');
    final displayRaw = int.tryParse(map[_kDiscordDisplay] ?? '') ?? 0;
    final activityRaw = int.tryParse(map[_kDiscordActivityType] ?? '') ?? 2;
    final rawClientId = (map[_kDiscordClientId] ?? '').trim();
    final dynamicAppIcon = map[_kDynamicAppIcon] == 'true';
    final rawCustomRootUri = (map[_kDownloadsCustomRootUri] ?? '').trim();
    final rawCustomRootLabel = (map[_kDownloadsCustomRootLabel] ?? '').trim();
    var sessionDeviceId = (map[_kSessionDeviceId] ?? '').trim();
    if (sessionDeviceId.isEmpty) {
      sessionDeviceId = generateSessionDeviceId();
      unawaited(_persistDeviceSetting(_kSessionDeviceId, sessionDeviceId));
    }
    final rawSessionDeviceName = (map[_kSessionDeviceName] ?? '').trim();
    final guestDisplayName = (map[_kGuestDisplayName] ?? '').trim();
    final tvScreensaverRaw =
        int.tryParse(map[_kTvScreensaverSeconds] ?? '') ?? 20;
    final sessionDeviceName = rawSessionDeviceName.isEmpty
        ? defaultSessionDeviceName()
        : rawSessionDeviceName;
    if (rawSessionDeviceName.isEmpty &&
        !kIsWeb &&
        (Platform.isAndroid || Platform.isIOS)) {
      unawaited(_resolveNativeDeviceNameIfUnset(gen));
    }

    final deviceUpdated = state.copyWith(
      dynamicAppIcon: dynamicAppIcon,
      mobileAudioQuality: map.containsKey(_kMobileQuality)
          ? AudioQualityPreset.fromId(map[_kMobileQuality])
          : AudioQualityPreset.opus192,
      serverTranscodeProfile: TranscodeProfileSelection.tryDecode(
        map[_kServerTranscodeProfile],
      ),
      mobileServerTranscodeProfile: TranscodeProfileSelection.tryDecode(
        map[_kMobileServerTranscodeProfile],
      ),
      audioDeviceId: rawAudioDeviceId.isEmpty ? 'auto' : rawAudioDeviceId,
      audioExclusiveMode: map[_kAudioExclusiveMode] == 'true',
      adaptiveQuality: map[_kAdaptiveQuality] == 'true',
      networkCondition: _hasLiveNetworkCondition
          ? state.networkCondition
          : NetworkCondition.fromId(map[_kNetworkCondition]),
      prioritizeServerQueue: map[_kPrioritizeServerQueue] == 'true',
      volume: _hasUserVolume ? state.volume : volRaw.clamp(0.0, 1.0),
      downloadFormat: DownloadFormatPreset.fromId(map[_kDownloadFormat]),
      downloadServerTranscodeProfile: TranscodeProfileSelection.tryDecode(
        map[_kDownloadServerTranscodeProfile],
      ),
      downloadCapMb: capMbRaw < 0 ? 0 : capMbRaw,
      offlineMaxStorageBytes: offlineMaxBytesRaw < 0 ? 0 : offlineMaxBytesRaw,
      coverCacheMaxBytes: coverCacheMaxBytesRaw > 0
          ? coverCacheMaxBytesRaw
          : SettingsState.defaultCoverCacheMaxBytes,
      audioCacheMaxBytes: audioCacheMaxBytesRaw > 0
          ? audioCacheMaxBytesRaw
          : AudioStreamCache.defaultMaxBytes,
      wifiOnlyDownloads: map[_kWifiOnlyDownloads] == 'true',
      autoDownloadStarred: map[_kAutoDownloadStarred] == 'true',
      offlineMode: map[_kOfflineMode] == 'true',
      autoSyncDownloads: map[_kAutoSyncDownloads] == 'true',
      shortcutBindings: ShortcutBindings.decodeJson(map[_kShortcutBindings]),
      downloadsCustomRootUri:
          rawCustomRootUri.isEmpty ? null : rawCustomRootUri,
      downloadsCustomRootLabel: rawCustomRootLabel.isEmpty
          ? (rawCustomRootUri.isEmpty ? null : rawCustomRootUri)
          : rawCustomRootLabel,
      keepScreenOnWhilePlaying: map[_kKeepScreenOnWhilePlaying] == 'true',
      checkUpdatesEnabled: map[_kCheckUpdatesEnabled] != 'false',
      dismissedUpdateVersion:
          rawDismissedUpdate.isEmpty ? null : rawDismissedUpdate,
      lastUpdateCheckMs: lastUpdateCheckRaw,
      wakeLockEnabled: map[_kWakeLock] == 'true',
      desktopCustomTitleBar: map[_kDesktopCustomTitleBar] == 'true',
      desktopWindowTransparent: map[_kDesktopWindowTransparent] == 'true',
      desktopWindowOpacity:
          (double.tryParse(map[_kDesktopWindowOpacity] ?? '') ?? 0.82)
              .clamp(0.20, 0.95),
      minimizeToTray: map[_kMinimizeToTray] == 'true',
      discordRpcEnabled: map[_kDiscordRpc] == 'true',
      discordShowWhenPaused: map[_kDiscordPaused] != 'false',
      discordDisplayType: displayRaw.clamp(0, 2),
      discordClientId: rawClientId.isEmpty
          ? DiscordRpcConfig.defaultClientId
          : rawClientId,
      discordActivityType: activityRaw,
      discordShowTimestamps: map[_kDiscordShowTime] != 'false',
      discordImagePriority: DiscordImagePriority.fromId(
        map[_kDiscordImagePriority],
      ),
      extFormPost: map[_kExtFormPost] != 'false',
      extSongLyrics: map[_kExtSongLyrics] != 'false',
      extSongLyricsV2: map[_kExtSongLyricsV2] != 'false',
      extSonicSimilarity: map[_kExtSonicSimilarity] != 'false',
      extIndexBasedQueue: map[_kExtIndexBasedQueue] != 'false',
      extPlaybackReport: map[_kExtPlaybackReport] != 'false',
      extTranscodeOffset: map[_kExtTranscodeOffset] != 'false',
      sessionDeviceId: sessionDeviceId,
      sessionDeviceName: sessionDeviceName,
      guestDisplayName: guestDisplayName,
      tvModePreference: TvModePreference.fromId(map[_kTvMode]),
      tvScreensaverSeconds: tvScreensaverRaw < 0 ? 0 : tvScreensaverRaw,
      tvOledBurnInShift: map[_kTvOledBurnInShift] != 'false',
      tvAutoAdvertiseSession: map[_kTvAutoAdvertiseSession] != 'false',
      loaded: true,
    );

    state = gen == _scopeGeneration
        ? _applyUserSettingsMap(
            deviceUpdated,
            userMap,
            preserveAppearanceWhenUnset: srv == null,
            bootFallbackMap: map,
          )
        : deviceUpdated;

    if (gen == _scopeGeneration && srv != null) {
      unawaited(_persistBootAppearance(state));
    }

    unawaited(
      AppIconService.syncLauncherIcon(
        enabled: state.dynamicAppIcon,
        accent: state.accent,
      ),
    );
    _onVolumeLoaded?.call(state.volume);
    _onPlaybackSettingsLoaded?.call(state);
    _syncMobilePlayerLocale(state.appLocale);
    _onDownloadSettingsLoaded?.call(state);
    ref.read(coverDiskCacheProvider).setMaxBytes(state.coverCacheMaxBytes);
    ref.read(audioStreamCacheProvider).setMaxBytes(state.audioCacheMaxBytes);
    if (gen == _scopeGeneration && srv != null && srv.isOnzoku) {
      unawaited(_pullFromOnzoku(srv, gen));
    }
    if (!kIsWeb &&
        Platform.isIOS &&
        !Platform.environment.containsKey('FLUTTER_TEST') &&
        rawCustomRootUri.isNotEmpty) {
      unawaited(() async {
        final resolved = await DownloadFolderService.resolveSavedFolder(
          rawCustomRootUri,
        );
        if (!ref.mounted || resolved == null) return;
        if (resolved.uri != state.downloadsCustomRootUri) {
          state = state.copyWith(
            downloadsCustomRootUri: resolved.uri,
            downloadsCustomRootLabel: resolved.label,
          );
          await _persistDeviceSetting(_kDownloadsCustomRootUri, resolved.uri);
          await _persistDeviceSetting(
            _kDownloadsCustomRootLabel,
            resolved.label,
          );
        }
      }());
    }
  }

  Future<void> _reloadUserScopeAndSync(ServerConfig? srv, int gen) async {
    try {
      final db = ref.read(appDatabaseProvider);
      final all = await db.loadAllSettings();
      if (!ref.mounted || gen != _scopeGeneration) return;
      final userMap = await _resolveUserScopedMap(db, all, srv);
      if (!ref.mounted || gen != _scopeGeneration) return;
      state = _applyUserSettingsMap(
        state,
        userMap,
        preserveAppearanceWhenUnset: srv == null,
        bootFallbackMap: all,
      );
      if (srv != null) {
        unawaited(_persistBootAppearance(state));
      }
      if (state.dynamicAppIcon) {
        unawaited(
          AppIconService.syncLauncherIcon(
            enabled: true,
            accent: state.accent,
          ),
        );
      }
      _onPlaybackSettingsLoaded?.call(state);
      if (srv != null && srv.isOnzoku) {
        await _pullFromOnzoku(srv, gen);
      }
    } catch (_) {
      // Ignore errors on ephemeral/closed DBs.
    }
  }

  /// Migrates all locally scoped per-user settings (including workspace
  /// layouts) from [oldUsername] to [newUsername] on [serverId].
  Future<void> migrateUserScope(
    String serverId,
    String oldUsername,
    String newUsername,
  ) => migrateUserSettingsScope(
    ref.read(appDatabaseProvider),
    serverId,
    oldUsername,
    newUsername,
  );

  /// Schedules a debounced Onzoku preferences push (called by per-user
  /// setters and [WorkspaceLayoutNotifier]).
  void notifyUserPreferenceChanged({String? key}) {
    _dirtyKeys.add(key ?? kWorkspaceLayoutsSettingKey);
    _schedulePushToOnzoku();
  }

  /// Flushes any pending debounced Onzoku preferences push immediately.
  Future<void> flushPendingSync() async {
    final timer = _syncPushTimer;
    if (timer == null) return;
    timer.cancel();
    _syncPushTimer = null;
    final srv = _pendingPushServer ?? _activeUserServer();
    final gen = _pendingPushGen;
    final dirtySnapshot = Set<String>.of(_dirtyKeys);
    _pendingPushServer = null;
    if (srv == null || !srv.isOnzoku) return;
    await _pushToOnzokuNow(
      srv,
      gen,
      dirtyKeysOverride: dirtySnapshot,
      ignoreGenerationMismatch: true,
    );
  }

  void _schedulePushToOnzoku() {
    final srv = _activeUserServer();
    if (srv == null || !srv.isOnzoku) return;
    final gen = _scopeGeneration;
    _pendingPushServer = srv;
    _pendingPushGen = gen;
    _syncPushTimer?.cancel();
    _syncPushTimer = Timer(syncPushDebounce, () {
      _syncPushTimer = null;
      _pendingPushServer = null;
      unawaited(_pushToOnzokuNow(srv, gen));
    });
  }

  Future<Map<String, dynamic>> _collectCurrentUserPreferences(
    ServerConfig srv,
  ) async {
    final s = state;
    final prefs = <String, dynamic>{
      _kTheme: s.themeMode.id,
      _kFollowSystemTheme: s.followSystemTheme ? 'true' : 'false',
      _kLightTheme: s.lightThemeMode.id,
      _kDarkTheme: s.darkThemeMode.id,
      _kAccent: s.accent.id,
      _kLocale: s.appLocale ?? '',
      _kAmbience: s.ambienceStyle.id,
      _kQuality: s.audioQuality.id,
      _kReplayGain: s.replayGainMode.id,
      _kReplayGainPreAmp: s.replayGainPreAmpDb.toStringAsFixed(1),
      _kGapless: s.gaplessEnabled ? 'true' : 'false',
      _kSearchSongTapBehavior: s.searchSongTapBehavior.id,
      _kEqualizerConfig: jsonEncode(s.equalizerConfig.toJson()),
      _kCustomEqualizerPresets: encodeCustomEqualizerPresets(
        s.customEqualizerPresets,
      ),
      _kSkipSilence: s.skipSilence ? 'true' : 'false',
      _kMonoDownmix: s.monoDownmix ? 'true' : 'false',
      _kStereoBalance: s.stereoBalance.toStringAsFixed(2),
      _kPitchSemitones: s.pitchSemitones.toStringAsFixed(1),
      _kCrossfadeSeconds: '${s.crossfadeSeconds}',
      _kAutoExtend: s.autoExtendEnabled ? 'true' : 'false',
      _kMiniPlayerSwipeDownToDismiss:
          s.miniPlayerSwipeDownToDismiss ? 'true' : 'false',
      _kShowDesktopTopSearchBar: s.showDesktopTopSearchBar ? 'true' : 'false',
      _kLibraryTableView: s.libraryTableView ? 'true' : 'false',
      _kRightPanelOpen: s.rightPanelOpen ? 'true' : 'false',
      _kRightPanelWidth: s.rightPanelWidth.toStringAsFixed(1),
      _kExpandedPlayerLayout: s.expandedPlayerLayout,
      _kExpandedSecondaryLayout: s.expandedSecondaryLayout,
      _kExpandedShowAudioSpecs: s.expandedShowAudioSpecs ? 'true' : 'false',
      _kExpandedShowBottomBar: s.expandedShowBottomBar ? 'true' : 'false',
      _kExpandedShowSidePanel: s.expandedShowSidePanel ? 'true' : 'false',
      _kExpandedDefaultPanelTab: s.expandedDefaultPanelTab,
      _kExpandedShowVisualizer: s.expandedShowVisualizer ? 'true' : 'false',
      _kVisualizerBarCount: '${s.visualizerBarCount}',
      _kVisualizerSensitivity: s.visualizerSensitivity.toStringAsFixed(2),
      _kVisualizerSmoothing: s.visualizerSmoothing.toStringAsFixed(2),
      _kVisualizerBarGap: s.visualizerBarGap.toStringAsFixed(1),
      _kVisualizerStyle: s.visualizerStyle,
      _kVisualizerPeakHold: s.visualizerPeakHold ? 'true' : 'false',
    };
    try {
      final all = await ref.read(appDatabaseProvider).loadAllSettings();
      final wsKey = scopedUserSettingKey(
        srv.id,
        srv.username,
        kWorkspaceLayoutsSettingKey,
      );
      final wsRaw = all[wsKey];
      if (wsRaw != null && wsRaw.isNotEmpty) {
        prefs[kWorkspaceLayoutsSettingKey] = wsRaw;
      }
    } catch (_) {
      // Best-effort workspace layout inclusion.
    }
    return prefs;
  }

  Future<void> _pullFromOnzoku(ServerConfig srv, int gen) async {
    final scope = _scopeFor(srv);
    if (scope == null || !srv.isOnzoku) return;
    final client = ref.read(userPreferencesClientFactoryProvider)(srv);
    try {
      final res = await client.getOnzokuUserPreferences();
      if (!ref.mounted || gen != _scopeGeneration) return;
      _lastSyncedScope = scope;
      if (res.preferences.isNotEmpty) {
        final db = ref.read(appDatabaseProvider);
        final prefix = userSettingScopePrefix(scope.id, scope.username);
        final batchWrites = <String, String>{};
        final appliedStrings = <String, String>{};
        String? syncedWorkspaceJson;
        for (final entry in res.preferences.entries) {
          final key = entry.key;
          if (!allSyncedUserKeys.contains(key)) continue;
          if (_dirtyKeys.contains(key)) continue;
          final rawVal = entry.value;
          if (rawVal == null) continue;
          final strVal = rawVal is String
              ? rawVal
              : (rawVal is Map || rawVal is List)
                  ? jsonEncode(rawVal)
                  : '$rawVal';
          batchWrites['$prefix$key'] = strVal;
          if (key == kWorkspaceLayoutsSettingKey) {
            syncedWorkspaceJson = strVal;
          } else if (userScopedKeys.contains(key)) {
            appliedStrings[key] = strVal;
          }
        }
        if (batchWrites.isNotEmpty) {
          await db.setSettingsBatch(batchWrites);
        }
        if (!ref.mounted || gen != _scopeGeneration) return;
        if (appliedStrings.isNotEmpty) {
          final all = await db.loadAllSettings();
          if (!ref.mounted || gen != _scopeGeneration) return;
          final mergedUserMap = <String, String>{};
          for (final entry in all.entries) {
            if (entry.key.startsWith(prefix)) {
              mergedUserMap[entry.key.substring(prefix.length)] = entry.value;
            }
          }
          state = _applyUserSettingsMap(state, mergedUserMap);
          unawaited(_persistBootAppearance(state));
          if (state.dynamicAppIcon) {
            unawaited(
              AppIconService.syncLauncherIcon(
                enabled: true,
                accent: state.accent,
              ),
            );
          }
          _onPlaybackSettingsLoaded?.call(state);
          _syncMobilePlayerLocale(state.appLocale);
        }
        if (syncedWorkspaceJson != null) {
          _onWorkspaceLayoutSynced?.call(syncedWorkspaceJson);
        }
        // If this user already has other synced preferences on Onzoku from an
        // older version, but has no synced locale yet while a local/pre-login
        // locale is set, push it up so other devices receive it.
        if (!res.preferences.containsKey(_kLocale) &&
            state.appLocale != null &&
            state.appLocale!.isNotEmpty) {
          _dirtyKeys.add(_kLocale);
        }
        if (_dirtyKeys.isNotEmpty) {
          _schedulePushToOnzoku();
        }
      } else {
        // First time on server for this user: seed server with local preferences.
        final localPrefs = await _collectCurrentUserPreferences(srv);
        if (!ref.mounted || gen != _scopeGeneration) return;
        await client.updateOnzokuUserPreferences(localPrefs, merge: true);
        if (ref.mounted && gen == _scopeGeneration) {
          _dirtyKeys.removeAll(localPrefs.keys);
        }
      }
    } catch (_) {
      // Swallow offline/transient sync errors cleanly.
    } finally {
      client.close();
    }
  }

  Future<void> _pushToOnzokuNow(
    ServerConfig srv,
    int gen, {
    Set<String>? dirtyKeysOverride,
    bool ignoreGenerationMismatch = false,
  }) async {
    if (!ref.mounted) return;
    if (!ignoreGenerationMismatch && gen != _scopeGeneration) {
      return;
    }
    final scope = _scopeFor(srv);
    final hasPulled = scope != null && _lastSyncedScope == scope;
    final dirty = dirtyKeysOverride ?? Set<String>.of(_dirtyKeys);
    if (!hasPulled && dirty.isEmpty) return;

    final client = ref.read(userPreferencesClientFactoryProvider)(srv);
    try {
      final allPrefs = await _collectCurrentUserPreferences(srv);
      if (!ref.mounted) return;
      if (!ignoreGenerationMismatch && gen != _scopeGeneration) {
        return;
      }
      final payload = hasPulled
          ? allPrefs
          : <String, dynamic>{
              for (final k in dirty)
                if (allPrefs.containsKey(k)) k: allPrefs[k],
            };
      if (payload.isEmpty) return;
      await client.updateOnzokuUserPreferences(payload, merge: !hasPulled);
      if (ref.mounted && gen == _scopeGeneration) {
        _dirtyKeys.removeAll(payload.keys);
      }
    } catch (_) {
      // Swallow offline/transient sync errors cleanly.
    } finally {
      client.close();
    }
  }

  Future<void> _persistBootAppearance(SettingsState s) async {
    final prev = _persistedBootAppearance;
    if (prev != null &&
        prev.themeId == s.themeMode.id &&
        prev.followSystemTheme == s.followSystemTheme &&
        prev.lightThemeId == s.lightThemeMode.id &&
        prev.darkThemeId == s.darkThemeMode.id &&
        prev.accentId == s.accent.id &&
        prev.ambienceId == s.ambienceStyle.id &&
        prev.showVisualizer == s.expandedShowVisualizer &&
        prev.localeCode == s.appLocale) {
      return;
    }
    final nextBoot = BootAppearanceCache(
      themeId: s.themeMode.id,
      followSystemTheme: s.followSystemTheme,
      lightThemeId: s.lightThemeMode.id,
      darkThemeId: s.darkThemeMode.id,
      accentId: s.accent.id,
      ambienceId: s.ambienceStyle.id,
      showVisualizer: s.expandedShowVisualizer,
      localeCode: s.appLocale,
    );
    _bootAppearance = nextBoot;
    _persistedBootAppearance = nextBoot;
    writeBootAppearanceSync(
      themeId: s.themeMode.id,
      followSystemTheme: s.followSystemTheme,
      lightThemeId: s.lightThemeMode.id,
      darkThemeId: s.darkThemeMode.id,
      accentId: s.accent.id,
      ambienceId: s.ambienceStyle.id,
      showVisualizer: s.expandedShowVisualizer,
      localeCode: s.appLocale ?? '',
    );
    try {
      final db = ref.read(appDatabaseProvider);
      await db.setSettingsBatch({
        _kBootTheme: s.themeMode.id,
        _kBootFollowSystemTheme: s.followSystemTheme ? 'true' : 'false',
        _kBootLightTheme: s.lightThemeMode.id,
        _kBootDarkTheme: s.darkThemeMode.id,
        _kBootAccent: s.accent.id,
        _kBootAmbience: s.ambienceStyle.id,
        _kBootShowVisualizer: s.expandedShowVisualizer ? 'true' : 'false',
        _kBootLocale: s.appLocale ?? '',
      });
    } catch (_) {
      // Best-effort boot mirror persistence.
    }
  }

  Future<void> _persistUserSetting(String key, String value) async {
    final srv = _activeUserServer();
    final scoped = scopedUserSettingKey(srv?.id, srv?.username, key);
    await ref.read(appDatabaseProvider).setSetting(scoped, value);
    _dirtyKeys.add(key);
    _schedulePushToOnzoku();
  }

  Future<void> _persistDeviceSetting(String key, String value) =>
      ref.read(appDatabaseProvider).setSetting(key, value);

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kTheme, mode.id);
  }

  Future<void> setFollowSystemTheme(bool enabled) async {
    state = state.copyWith(followSystemTheme: enabled);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kFollowSystemTheme, enabled ? 'true' : 'false');
  }

  Future<void> setLightThemeMode(AppThemeMode mode) async {
    state = state.copyWith(lightThemeMode: mode);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kLightTheme, mode.id);
  }

  Future<void> setDarkThemeMode(AppThemeMode mode) async {
    state = state.copyWith(darkThemeMode: mode);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kDarkTheme, mode.id);
  }

  Future<void> setAccent(AppAccent accent) async {
    state = state.copyWith(accent: accent);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kAccent, accent.id);
    if (!ref.mounted) return;
    if (state.dynamicAppIcon) {
      await AppIconService.syncLauncherIcon(enabled: true, accent: accent);
    }
  }

  void _syncMobilePlayerLocale(String? locale) {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      MobileAudioPlayerService.setSharedLocaleCode(
        _effectiveAppLocaleCode(locale),
      );
    }
  }

  Future<void> setAppLocale(String? localeCode) async {
    final normalized = localeCode?.trim();
    if (normalized == null || normalized.isEmpty) {
      state = state.copyWith(clearAppLocale: true);
      _syncMobilePlayerLocale(null);
      await _persistBootAppearance(state);
      await _persistUserSetting(_kLocale, '');
    } else {
      state = state.copyWith(appLocale: normalized);
      _syncMobilePlayerLocale(normalized);
      await _persistBootAppearance(state);
      await _persistUserSetting(_kLocale, normalized);
    }
  }

  Future<void> setDynamicAppIcon(bool enabled) async {
    state = state.copyWith(dynamicAppIcon: enabled);
    await _persistDeviceSetting(_kDynamicAppIcon, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await AppIconService.syncLauncherIcon(
      enabled: enabled,
      accent: state.accent,
    );
  }

  Future<void> setAmbienceStyle(AmbienceStyle style) async {
    state = state.copyWith(ambienceStyle: style);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kAmbience, style.id);
  }

  Future<void> setAudioQuality(AudioQualityPreset preset) async {
    state = state.copyWith(
      audioQuality: preset,
      clearServerTranscodeProfile: true,
    );
    await _persistUserSetting(_kQuality, preset.id);
    await ref.read(appDatabaseProvider).deleteSetting(_kServerTranscodeProfile);
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setMobileAudioQuality(AudioQualityPreset preset) async {
    state = state.copyWith(
      mobileAudioQuality: preset,
      clearMobileServerTranscodeProfile: true,
    );
    final db = ref.read(appDatabaseProvider);
    await db.setSetting(_kMobileQuality, preset.id);
    await db.deleteSetting(_kMobileServerTranscodeProfile);
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setServerTranscodeProfile(
    TranscodeProfileSelection? profile,
  ) async {
    state = profile == null
        ? state.copyWith(clearServerTranscodeProfile: true)
        : state.copyWith(serverTranscodeProfile: profile);
    final db = ref.read(appDatabaseProvider);
    if (profile == null) {
      await db.deleteSetting(_kServerTranscodeProfile);
    } else {
      await db.setSetting(_kServerTranscodeProfile, profile.encode());
    }
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setMobileServerTranscodeProfile(
    TranscodeProfileSelection? profile,
  ) async {
    state = profile == null
        ? state.copyWith(clearMobileServerTranscodeProfile: true)
        : state.copyWith(mobileServerTranscodeProfile: profile);
    final db = ref.read(appDatabaseProvider);
    if (profile == null) {
      await db.deleteSetting(_kMobileServerTranscodeProfile);
    } else {
      await db.setSetting(_kMobileServerTranscodeProfile, profile.encode());
    }
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setReplayGainMode(ReplayGainMode mode) async {
    state = state.copyWith(replayGainMode: mode);
    await _persistUserSetting(_kReplayGain, mode.id);
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).applyPlaybackPreferences();
  }

  Future<void> setReplayGainPreAmpDb(double db) async {
    final clamped = db.isFinite
        ? db.clamp(kReplayGainMinPreAmpDb, kReplayGainMaxPreAmpDb).toDouble()
        : 0.0;
    state = state.copyWith(replayGainPreAmpDb: clamped);
    await _persistUserSetting(_kReplayGainPreAmp, clamped.toStringAsFixed(1));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).applyPlaybackPreferences();
  }

  Future<void> setGaplessEnabled(bool enabled) async {
    state = state.copyWith(gaplessEnabled: enabled);
    await _persistUserSetting(_kGapless, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).applyPlaybackPreferences();
  }

  Future<void> setSearchSongTapBehavior(SearchSongTapBehavior behavior) async {
    state = state.copyWith(searchSongTapBehavior: behavior);
    await _persistUserSetting(_kSearchSongTapBehavior, behavior.id);
  }

  Future<void> setAudioDeviceId(String deviceId) async {
    final normalized = deviceId.trim().isEmpty ? 'auto' : deviceId.trim();
    state = state.copyWith(audioDeviceId: normalized);
    await _persistDeviceSetting(_kAudioDeviceId, normalized);
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setAudioDevice(normalized);
  }

  Future<void> _resolveNativeDeviceNameIfUnset(int gen) async {
    final resolved = await resolvePlatformDeviceName();
    if (!ref.mounted || gen != _scopeGeneration) return;
    final map = await ref.read(appDatabaseProvider).loadAllSettings();
    final stored = (map[_kSessionDeviceName] ?? '').trim();
    if (!ref.mounted || gen != _scopeGeneration || stored.isNotEmpty) return;
    if (resolved != state.sessionDeviceName) {
      state = state.copyWith(sessionDeviceName: resolved);
    }
  }

  Future<void> setSessionDeviceName(String name) async {
    final trimmed = name.trim();
    final effective = trimmed.isEmpty
        ? await resolvePlatformDeviceName()
        : trimmed;
    if (!ref.mounted) return;
    state = state.copyWith(sessionDeviceName: effective);
    await _persistDeviceSetting(_kSessionDeviceName, trimmed);
  }

  Future<void> setGuestDisplayName(String name) async {
    final trimmed = name.trim();
    if (!ref.mounted) return;
    state = state.copyWith(guestDisplayName: trimmed);
    await _persistDeviceSetting(_kGuestDisplayName, trimmed);
  }

  Future<void> setEqualizerConfig(EqualizerConfig config) async {
    state = state.copyWith(equalizerConfig: config);
    await _persistUserSetting(_kEqualizerConfig, jsonEncode(config.toJson()));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setEqualizer(config);
  }

  Future<void> saveCustomEqualizerPreset(
    String name, {
    List<double>? bandGainsDb,
    double? preampDb,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final gains = EqualizerConfig.normalizeGains(
      bandGainsDb ?? state.equalizerConfig.bandGainsDb,
    );
    final preamp = EqualizerConfig.normalizePreampDb(
      preampDb ?? state.equalizerConfig.preampDb,
    );
    final preset = EqualizerPreset(
      name: trimmed,
      bandGainsDb: gains,
      preampDb: preamp,
    );
    final nextPresets = <EqualizerPreset>[
      for (final existing in state.customEqualizerPresets)
        if (existing.name.toLowerCase() != trimmed.toLowerCase()) existing,
      preset,
    ];
    final nextEq = state.equalizerConfig.copyWith(
      presetName: trimmed,
      bandGainsDb: gains,
      preampDb: preamp,
    );
    state = state.copyWith(
      customEqualizerPresets: List<EqualizerPreset>.unmodifiable(nextPresets),
      equalizerConfig: nextEq,
    );
    await _persistUserSetting(
      _kCustomEqualizerPresets,
      encodeCustomEqualizerPresets(nextPresets),
    );
    await _persistUserSetting(_kEqualizerConfig, jsonEncode(nextEq.toJson()));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setEqualizer(nextEq);
  }

  Future<void> deleteCustomEqualizerPreset(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final nextPresets = <EqualizerPreset>[
      for (final existing in state.customEqualizerPresets)
        if (existing.name.toLowerCase() != trimmed.toLowerCase()) existing,
    ];
    final wasSelected =
        state.equalizerConfig.presetName.toLowerCase() == trimmed.toLowerCase();
    final nextEq = wasSelected
        ? state.equalizerConfig.copyWith(presetName: 'Custom')
        : state.equalizerConfig;
    state = state.copyWith(
      customEqualizerPresets: List<EqualizerPreset>.unmodifiable(nextPresets),
      equalizerConfig: nextEq,
    );
    await _persistUserSetting(
      _kCustomEqualizerPresets,
      encodeCustomEqualizerPresets(nextPresets),
    );
    if (wasSelected) {
      await _persistUserSetting(_kEqualizerConfig, jsonEncode(nextEq.toJson()));
    }
  }

  Future<void> setAudioExclusiveMode(bool enabled) async {
    state = state.copyWith(audioExclusiveMode: enabled);
    await _persistDeviceSetting(
      _kAudioExclusiveMode,
      enabled ? 'true' : 'false',
    );
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setDspConfig(state.audioDspConfig);
  }

  Future<void> setSkipSilence(bool enabled) async {
    state = state.copyWith(skipSilence: enabled);
    await _persistUserSetting(_kSkipSilence, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setDspConfig(state.audioDspConfig);
  }

  Future<void> setMonoDownmix(bool enabled) async {
    state = state.copyWith(monoDownmix: enabled);
    await _persistUserSetting(_kMonoDownmix, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setDspConfig(state.audioDspConfig);
  }

  Future<void> setStereoBalance(double balance) async {
    final clamped = balance.isFinite
        ? balance.clamp(-1.0, 1.0).toDouble()
        : 0.0;
    final snapped = clamped.abs() < 0.02 ? 0.0 : clamped;
    state = state.copyWith(stereoBalance: snapped);
    await _persistUserSetting(_kStereoBalance, snapped.toStringAsFixed(2));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setDspConfig(state.audioDspConfig);
  }

  Future<void> setPitchSemitones(double semitones) async {
    final clamped = semitones.isFinite
        ? ((semitones * 2.0).round() / 2.0)
            .clamp(kMinPitchSemitones, kMaxPitchSemitones)
            .toDouble()
        : 0.0;
    state = state.copyWith(pitchSemitones: clamped);
    await _persistUserSetting(_kPitchSemitones, clamped.toStringAsFixed(1));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setDspConfig(state.audioDspConfig);
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final clamped = seconds.clamp(0, 12);
    state = state.copyWith(crossfadeSeconds: clamped);
    await _persistUserSetting(_kCrossfadeSeconds, '$clamped');
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setCrossfadeSeconds(clamped);
  }

  Future<void> setAdaptiveQuality(bool enabled) async {
    state = state.copyWith(adaptiveQuality: enabled);
    await _persistDeviceSetting(_kAdaptiveQuality, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setNetworkCondition(NetworkCondition condition) async {
    final wasOffline = state.networkCondition == NetworkCondition.offline;
    _hasLiveNetworkCondition = true;
    state = state.copyWith(networkCondition: condition);
    if (condition != NetworkCondition.offline) {
      await _persistDeviceSetting(_kNetworkCondition, condition.id);
    }
    if (!ref.mounted) return;
    final ctrl = ref.read(playbackControllerProvider);
    await ctrl.applyPlaybackPreferences(qualityChanged: true);
    if (wasOffline && condition != NetworkCondition.offline) {
      unawaited(ctrl.flushPendingScrobbles());
    }
  }

  Future<void> setAutoExtendEnabled(bool enabled) async {
    state = state.copyWith(autoExtendEnabled: enabled);
    await _persistUserSetting(_kAutoExtend, enabled ? 'true' : 'false');
  }

  Future<void> setPrioritizeServerQueue(bool enabled) async {
    state = state.copyWith(prioritizeServerQueue: enabled);
    await _persistDeviceSetting(
      _kPrioritizeServerQueue,
      enabled ? 'true' : 'false',
    );
  }

  Future<void> setMiniPlayerSwipeDownToDismiss(bool enabled) async {
    state = state.copyWith(miniPlayerSwipeDownToDismiss: enabled);
    await _persistUserSetting(
      _kMiniPlayerSwipeDownToDismiss,
      enabled ? 'true' : 'false',
    );
  }

  Future<void> setDownloadFormat(DownloadFormatPreset preset) async {
    state = state.copyWith(
      downloadFormat: preset,
      clearDownloadServerTranscodeProfile: true,
    );
    final db = ref.read(appDatabaseProvider);
    await db.setSetting(_kDownloadFormat, preset.id);
    await db.deleteSetting(_kDownloadServerTranscodeProfile);
  }

  Future<void> setDownloadServerTranscodeProfile(
    TranscodeProfileSelection? profile,
  ) async {
    state = profile == null
        ? state.copyWith(clearDownloadServerTranscodeProfile: true)
        : state.copyWith(
            downloadFormat: DownloadFormatPreset.sameAsStreaming,
            downloadServerTranscodeProfile: profile,
          );
    final db = ref.read(appDatabaseProvider);
    if (profile == null) {
      await db.deleteSetting(_kDownloadServerTranscodeProfile);
    } else {
      await db.setSetting(
        _kDownloadFormat,
        DownloadFormatPreset.sameAsStreaming.id,
      );
      await db.setSetting(_kDownloadServerTranscodeProfile, profile.encode());
    }
  }

  Future<void> setVolume(double volume01) async {
    _hasUserVolume = true;
    final clamped = volume01.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    await _persistDeviceSetting(_kVolume, clamped.toStringAsFixed(2));
  }

  Future<void> setDownloadCapMb(int mb) async {
    final normalized = mb < 0 ? 0 : mb;
    final bytes = normalized > 0 ? normalized * 1024 * 1024 : 0;
    state = state.copyWith(
      downloadCapMb: normalized,
      offlineMaxStorageBytes: bytes,
    );
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kDownloadCapMb, '$normalized');
    await _persistSetting(_kOfflineMaxStorageBytes, '$bytes');
    if (!ref.mounted) return;
    await ref
        .read(downloadManagerProvider)
        .updatePolicy(maxStorageBytes: bytes);
  }

  Future<void> setOfflineMaxStorageBytes(int bytes) async {
    final normalized = bytes < 0 ? 0 : bytes;
    final capMb = normalized > 0 ? normalized ~/ (1024 * 1024) : 0;
    state = state.copyWith(
      offlineMaxStorageBytes: normalized,
      downloadCapMb: capMb,
    );
    await _persistSetting(_kOfflineMaxStorageBytes, '$normalized');
    await _persistSetting(_kDownloadCapMb, '$capMb');
    if (!ref.mounted) return;
    await ref
        .read(downloadManagerProvider)
        .updatePolicy(maxStorageBytes: normalized);
  }

  Future<void> setCoverCacheMaxBytes(int bytes) async {
    final normalized = bytes > 0
        ? bytes
        : SettingsState.defaultCoverCacheMaxBytes;
    state = state.copyWith(coverCacheMaxBytes: normalized);
    ref.read(coverDiskCacheProvider).setMaxBytes(normalized);
    await _persistDeviceSetting(_kCoverCacheMaxBytes, '$normalized');
  }

  Future<void> setAudioCacheMaxBytes(int bytes) async {
    final clamped = bytes > 0 ? bytes : AudioStreamCache.defaultMaxBytes;
    state = state.copyWith(audioCacheMaxBytes: clamped);
    ref.read(audioStreamCacheProvider).setMaxBytes(clamped);
    await _persistDeviceSetting(_kAudioCacheMaxBytes, '$clamped');
  }

  Future<void> setWifiOnlyDownloads(bool enabled) async {
    state = state.copyWith(wifiOnlyDownloads: enabled);
    await _persistSetting(_kWifiOnlyDownloads, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref
        .read(downloadManagerProvider)
        .updatePolicy(wifiOnlyDownloads: enabled);
  }

  Future<void> setAutoDownloadStarred(bool enabled) async {
    state = state.copyWith(autoDownloadStarred: enabled);
    await _persistSetting(_kAutoDownloadStarred, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref
        .read(downloadManagerProvider)
        .updatePolicy(autoDownloadStarred: enabled);
  }

  Future<void> setOfflineMode(bool enabled) async {
    final wasOffline = state.offlineMode;
    state = state.copyWith(offlineMode: enabled);
    await _persistDeviceSetting(_kOfflineMode, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    if (wasOffline && !enabled) {
      unawaited(ref.read(serversProvider.notifier).refreshActiveStatus());
      unawaited(ref.read(playbackControllerProvider).flushPendingScrobbles());
      if (state.autoSyncDownloads) {
        unawaited(
          ref.read(downloadManagerProvider).syncAllDownloadedCollections(),
        );
      }
    }
  }

  Future<void> setAutoSyncDownloads(bool enabled) async {
    state = state.copyWith(autoSyncDownloads: enabled);
    await _persistDeviceSetting(_kAutoSyncDownloads, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    if (enabled && !state.offlineMode) {
      unawaited(
        ref.read(downloadManagerProvider).syncAllDownloadedCollections(),
      );
    }
  }

  Future<void> setShortcutBinding(
    ShortcutAction action,
    ShortcutKeyCombo combo,
  ) async {
    final next = state.shortcutBindings.withBinding(action, combo);
    state = state.copyWith(shortcutBindings: next);
    await _persistDeviceSetting(_kShortcutBindings, next.encodeJson());
  }

  Future<void> resetShortcutBinding(ShortcutAction action) async {
    final next = state.shortcutBindings.resetAction(action);
    state = state.copyWith(shortcutBindings: next);
    await _persistDeviceSetting(_kShortcutBindings, next.encodeJson());
  }

  Future<void> resetShortcutBindings() async {
    state = state.copyWith(shortcutBindings: ShortcutBindings.defaults);
    await _persistDeviceSetting(
      _kShortcutBindings,
      ShortcutBindings.defaults.encodeJson(),
    );
  }

  Future<void> setDownloadsCustomRoot({
    required String uri,
    required String label,
  }) async {
    final trimmedUri = uri.trim();
    if (trimmedUri.isEmpty) {
      await clearDownloadsCustomRoot();
      return;
    }
    final trimmedLabel = label.trim().isEmpty ? trimmedUri : label.trim();
    state = state.copyWith(
      downloadsCustomRootUri: trimmedUri,
      downloadsCustomRootLabel: trimmedLabel,
    );
    await _persistSetting(_kDownloadsCustomRootUri, trimmedUri);
    await _persistSetting(_kDownloadsCustomRootLabel, trimmedLabel);
  }

  Future<void> clearDownloadsCustomRoot() async {
    state = state.copyWith(clearDownloadsCustomRoot: true);
    final db = ref.read(appDatabaseProvider);
    await db.deleteSetting(_kDownloadsCustomRootUri);
    await db.deleteSetting(_kDownloadsCustomRootLabel);
    await DownloadFolderService.clearSavedFolder();
  }

  Future<void> setKeepScreenOnWhilePlaying(bool enabled) async {
    state = state.copyWith(keepScreenOnWhilePlaying: enabled);
    await _persistSetting(
      _kKeepScreenOnWhilePlaying,
      enabled ? 'true' : 'false',
    );
  }

  Future<void> setCheckUpdatesEnabled(bool enabled) async {
    state = state.copyWith(checkUpdatesEnabled: enabled);
    await _persistSetting(_kCheckUpdatesEnabled, enabled ? 'true' : 'false');
  }

  Future<void> setDismissedUpdateVersion(String? version) async {
    final trimmed = version?.trim() ?? '';
    state = trimmed.isEmpty
        ? state.copyWith(clearDismissedUpdateVersion: true)
        : state.copyWith(dismissedUpdateVersion: trimmed);
    await _persistSetting(_kDismissedUpdateVersion, trimmed);
  }

  Future<void> setLastUpdateCheckMs(int? ms) async {
    state = ms == null
        ? state.copyWith(clearLastUpdateCheckMs: true)
        : state.copyWith(lastUpdateCheckMs: ms);
    await _persistSetting(_kLastUpdateCheckMs, ms?.toString() ?? '');
  }

  Future<void> _persistSetting(String key, String value) =>
      _persistDeviceSetting(key, value);

  Future<void> setWakeLockEnabled(bool enabled) async {
    state = state.copyWith(wakeLockEnabled: enabled);
    await _persistSetting(_kWakeLock, enabled ? 'true' : 'false');
  }

  Future<void> syncInitialDesktopCustomTitleBar() async {
    final desired = state.desktopCustomTitleBar;
    final applied = await DesktopWindow.setFrameless(desired);
    if (applied) {
      state = state.copyWith(
        liveDesktopCustomTitleBar: desired,
        desktopCustomTitleBarRestartPending: false,
      );
    } else {
      state = state.copyWith(
        liveDesktopCustomTitleBar: !desired,
        desktopCustomTitleBarRestartPending: true,
      );
    }
    await DesktopWindow.setTransparent(state.desktopWindowTransparent);
    await DesktopWindow.setMinimizeToTray(state.minimizeToTray);
  }

  Future<void> setMinimizeToTray(bool enabled) async {
    state = state.copyWith(minimizeToTray: enabled);
    await _persistSetting(_kMinimizeToTray, enabled ? 'true' : 'false');
    await DesktopWindow.setMinimizeToTray(enabled);
  }

  Future<void> setDesktopWindowTransparent(bool enabled) async {
    state = state.copyWith(desktopWindowTransparent: enabled);
    await _persistSetting(
      _kDesktopWindowTransparent,
      enabled ? 'true' : 'false',
    );
    await DesktopWindow.setTransparent(enabled);
  }

  Future<void> setDesktopWindowOpacity(double opacity) async {
    final clamped = opacity.clamp(0.20, 0.95);
    state = state.copyWith(desktopWindowOpacity: clamped);
    await _persistSetting(_kDesktopWindowOpacity, clamped.toStringAsFixed(2));
  }

  Future<void> setDesktopCustomTitleBar(bool enabled) async {
    final previousLive = state.effectiveDesktopCustomTitleBar;
    state = state.copyWith(
      desktopCustomTitleBar: enabled,
      liveDesktopCustomTitleBar: previousLive,
    );
    await _persistSetting(_kDesktopCustomTitleBar, enabled ? 'true' : 'false');
    final applied = await DesktopWindow.setFrameless(enabled);
    if (applied) {
      state = state.copyWith(
        desktopCustomTitleBar: enabled,
        liveDesktopCustomTitleBar: enabled,
        desktopCustomTitleBarRestartPending: false,
      );
    } else {
      state = state.copyWith(
        desktopCustomTitleBar: enabled,
        liveDesktopCustomTitleBar: previousLive,
        desktopCustomTitleBarRestartPending: enabled != previousLive,
      );
    }
  }

  Future<void> setDiscordRpcEnabled(bool enabled) async {
    state = state.copyWith(discordRpcEnabled: enabled);
    await _persistSetting(_kDiscordRpc, enabled ? 'true' : 'false');
  }

  Future<void> setDiscordShowWhenPaused(bool show) async {
    state = state.copyWith(discordShowWhenPaused: show);
    await _persistSetting(_kDiscordPaused, show ? 'true' : 'false');
  }

  Future<void> setDiscordDisplayType(int displayType) async {
    final clamped = displayType.clamp(0, 2);
    state = state.copyWith(discordDisplayType: clamped);
    await _persistSetting(_kDiscordDisplay, '$clamped');
  }

  Future<void> setDiscordClientId(String clientId) async {
    final effective = clientId.trim().isEmpty
        ? DiscordRpcConfig.defaultClientId
        : clientId.trim();
    state = state.copyWith(discordClientId: effective);
    await _persistSetting(_kDiscordClientId, effective);
  }

  Future<void> setDiscordActivityType(int activityType) async {
    state = state.copyWith(discordActivityType: activityType);
    await _persistSetting(_kDiscordActivityType, '$activityType');
  }

  Future<void> setDiscordShowTimestamps(bool show) async {
    state = state.copyWith(discordShowTimestamps: show);
    await _persistSetting(_kDiscordShowTime, show ? 'true' : 'false');
  }

  Future<void> setDiscordImagePriority(DiscordImagePriority priority) async {
    state = state.copyWith(discordImagePriority: priority);
    await _persistSetting(_kDiscordImagePriority, priority.id);
  }

  Future<void> setExtFormPost(bool enabled) async {
    state = state.copyWith(extFormPost: enabled);
    await _persistSetting(_kExtFormPost, enabled ? 'true' : 'false');
  }

  Future<void> setExtSongLyrics(bool enabled) async {
    state = state.copyWith(extSongLyrics: enabled);
    await _persistSetting(_kExtSongLyrics, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    final srv = ref.read(activeServerProvider);
    if (srv != null) {
      ref.read(serverCacheProvider).invalidatePrefix(srv.id, 'lyrics::');
    }
    ref.invalidate(trackLyricsProvider);
  }

  Future<void> setExtSongLyricsV2(bool enabled) async {
    state = state.copyWith(extSongLyricsV2: enabled);
    await _persistSetting(_kExtSongLyricsV2, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    final srv = ref.read(activeServerProvider);
    if (srv != null) {
      ref.read(serverCacheProvider).invalidatePrefix(srv.id, 'lyrics::');
    }
    ref.invalidate(trackLyricsProvider);
  }

  Future<void> setExtSonicSimilarity(bool enabled) async {
    state = state.copyWith(extSonicSimilarity: enabled);
    await _persistSetting(_kExtSonicSimilarity, enabled ? 'true' : 'false');
  }

  Future<void> setExtIndexBasedQueue(bool enabled) async {
    state = state.copyWith(extIndexBasedQueue: enabled);
    await _persistSetting(_kExtIndexBasedQueue, enabled ? 'true' : 'false');
  }

  Future<void> setExtPlaybackReport(bool enabled) async {
    state = state.copyWith(extPlaybackReport: enabled);
    await _persistSetting(_kExtPlaybackReport, enabled ? 'true' : 'false');
  }

  Future<void> setExtTranscodeOffset(bool enabled) async {
    state = state.copyWith(extTranscodeOffset: enabled);
    await _persistSetting(_kExtTranscodeOffset, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setShowDesktopTopSearchBar(bool v) async {
    state = state.copyWith(showDesktopTopSearchBar: v);
    await _persistUserSetting(_kShowDesktopTopSearchBar, v ? 'true' : 'false');
  }

  Future<void> setLibraryTableView(bool v) async {
    state = state.copyWith(libraryTableView: v);
    await _persistUserSetting(_kLibraryTableView, v ? 'true' : 'false');
  }

  Future<void> setRightPanelOpen(bool v) async {
    state = state.copyWith(rightPanelOpen: v);
    await _persistUserSetting(_kRightPanelOpen, v ? 'true' : 'false');
  }

  Future<void> setRightPanelWidth(double v) async {
    final clamped = v.isFinite ? v.clamp(200.0, 800.0).toDouble() : 340.0;
    state = state.copyWith(rightPanelWidth: clamped);
    await _persistUserSetting(_kRightPanelWidth, clamped.toStringAsFixed(1));
  }

  Future<void> setExpandedPlayerLayout(String v) async {
    final normalized = normalizeExpandedPlayerLayout(v);
    state = state.copyWith(expandedPlayerLayout: normalized);
    await _persistUserSetting(_kExpandedPlayerLayout, normalized);
  }

  Future<void> setExpandedSecondaryLayout(String v) async {
    final normalized = normalizeSecondaryPlayerLayout(v);
    state = state.copyWith(expandedSecondaryLayout: normalized);
    await _persistUserSetting(_kExpandedSecondaryLayout, normalized);
  }

  Future<void> setExpandedShowAudioSpecs(bool v) async {
    state = state.copyWith(expandedShowAudioSpecs: v);
    await _persistUserSetting(_kExpandedShowAudioSpecs, v ? 'true' : 'false');
  }

  Future<void> setExpandedShowBottomBar(bool v) async {
    state = state.copyWith(expandedShowBottomBar: v);
    await _persistUserSetting(_kExpandedShowBottomBar, v ? 'true' : 'false');
  }

  Future<void> setExpandedShowSidePanel(bool v) async {
    state = state.copyWith(expandedShowSidePanel: v);
    await _persistUserSetting(_kExpandedShowSidePanel, v ? 'true' : 'false');
  }

  Future<void> setExpandedDefaultPanelTab(String v) async {
    final normalized = v == 'queue' ? 'queue' : 'lyrics';
    state = state.copyWith(expandedDefaultPanelTab: normalized);
    await _persistUserSetting(_kExpandedDefaultPanelTab, normalized);
  }

  Future<void> setExpandedShowVisualizer(bool v) async {
    state = state.copyWith(expandedShowVisualizer: v);
    await _persistBootAppearance(state);
    await _persistUserSetting(_kExpandedShowVisualizer, v ? 'true' : 'false');
  }

  Future<void> setVisualizerBarCount(int v) async {
    final clamped = clampVisualizerBarCount(v);
    state = state.copyWith(visualizerBarCount: clamped);
    await _persistUserSetting(_kVisualizerBarCount, '$clamped');
  }

  Future<void> setVisualizerSensitivity(double v) async {
    final clamped = clampVisualizerSensitivity(v);
    state = state.copyWith(visualizerSensitivity: clamped);
    await _persistUserSetting(
      _kVisualizerSensitivity,
      clamped.toStringAsFixed(2),
    );
  }

  Future<void> setVisualizerSmoothing(double v) async {
    final clamped = clampVisualizerSmoothing(v);
    state = state.copyWith(visualizerSmoothing: clamped);
    await _persistUserSetting(
      _kVisualizerSmoothing,
      clamped.toStringAsFixed(2),
    );
  }

  Future<void> setVisualizerBarGap(double v) async {
    final clamped = clampVisualizerBarGap(v);
    state = state.copyWith(visualizerBarGap: clamped);
    await _persistUserSetting(_kVisualizerBarGap, clamped.toStringAsFixed(1));
  }

  Future<void> setVisualizerStyle(String v) async {
    final normalized = normalizeVisualizerStyle(v);
    state = state.copyWith(visualizerStyle: normalized);
    await _persistUserSetting(_kVisualizerStyle, normalized);
  }

  Future<void> setVisualizerPeakHold(bool v) async {
    state = state.copyWith(visualizerPeakHold: v);
    await _persistUserSetting(_kVisualizerPeakHold, v ? 'true' : 'false');
  }

  Future<void> resetVisualizerDefaults() async {
    state = state.copyWith(
      visualizerBarCount: kDefaultVisualizerBarCount,
      visualizerSensitivity: kDefaultVisualizerSensitivity,
      visualizerSmoothing: kDefaultVisualizerSmoothing,
      visualizerBarGap: kDefaultVisualizerBarGap,
      visualizerStyle: kDefaultVisualizerStyle,
      visualizerPeakHold: kDefaultVisualizerPeakHold,
    );
    await _persistUserSetting(
      _kVisualizerBarCount,
      '$kDefaultVisualizerBarCount',
    );
    await _persistUserSetting(
      _kVisualizerSensitivity,
      kDefaultVisualizerSensitivity.toStringAsFixed(2),
    );
    await _persistUserSetting(
      _kVisualizerSmoothing,
      kDefaultVisualizerSmoothing.toStringAsFixed(2),
    );
    await _persistUserSetting(
      _kVisualizerBarGap,
      kDefaultVisualizerBarGap.toStringAsFixed(1),
    );
    await _persistUserSetting(_kVisualizerStyle, kDefaultVisualizerStyle);
    await _persistUserSetting(
      _kVisualizerPeakHold,
      kDefaultVisualizerPeakHold ? 'true' : 'false',
    );
  }

  Future<void> setTvModePreference(TvModePreference pref) async {
    state = state.copyWith(tvModePreference: pref);
    await _persistDeviceSetting(_kTvMode, pref.id);
  }

  Future<void> setTvScreensaverSeconds(int seconds) async {
    final clamped = seconds < 0 ? 0 : seconds;
    state = state.copyWith(tvScreensaverSeconds: clamped);
    await _persistDeviceSetting(_kTvScreensaverSeconds, '$clamped');
  }

  Future<void> setTvOledBurnInShift(bool enabled) async {
    state = state.copyWith(tvOledBurnInShift: enabled);
    await _persistDeviceSetting(_kTvOledBurnInShift, enabled ? 'true' : 'false');
  }

  Future<void> setTvAutoAdvertiseSession(bool enabled) async {
    state = state.copyWith(tvAutoAdvertiseSession: enabled);
    await _persistDeviceSetting(
      _kTvAutoAdvertiseSession,
      enabled ? 'true' : 'false',
    );
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);

/// Detects whether the current device is an Android TV / Leanback device.
final isAndroidTvProvider = FutureProvider<bool>(
  (ref) => TvPlatformDetector.isAndroidTv(),
);

/// Resolves whether TV / 10-foot mode is active based on [TvModePreference]
/// and [isAndroidTvProvider].
final isTvModeProvider = Provider<bool>((ref) {
  final pref = ref.watch(
    settingsProvider.select((s) => s.tvModePreference),
  );
  return switch (pref) {
    TvModePreference.on => true,
    TvModePreference.off => false,
    TvModePreference.auto =>
      ref.watch(isAndroidTvProvider).asData?.value ?? false,
  };
});

@immutable
class ServersState {
  const ServersState({
    this.servers = const [],
    this.activeServer,
    this.loaded = false,
    this.reachable = true,
    this.authError,
    this.scanStatus,
  });

  final List<ServerConfig> servers;
  final ServerConfig? activeServer;
  final bool loaded;
  final bool reachable;
  final String? authError;
  final ScanStatus? scanStatus;

  ServersState copyWith({
    List<ServerConfig>? servers,
    ServerConfig? activeServer,
    bool clearActive = false,
    bool? loaded,
    bool? reachable,
    String? authError,
    bool clearAuthError = false,
    ScanStatus? scanStatus,
    bool clearScan = false,
  }) => ServersState(
    servers: servers ?? this.servers,
    activeServer: clearActive ? null : (activeServer ?? this.activeServer),
    loaded: loaded ?? this.loaded,
    reachable: reachable ?? this.reachable,
    authError: clearAuthError ? null : (authError ?? this.authError),
    scanStatus: clearScan ? null : (scanStatus ?? this.scanStatus),
  );
}

class ServersNotifier extends Notifier<ServersState> {
  Timer? _pingTimer;
  String? _lastActiveServerId;
  String? _probedServerId;
  SubsonicClient? _probeClient;
  String? _probeClientKey;
  Future<void>? _pendingLoad;
  Future<void>? _pendingRefresh;
  String? _pendingRefreshServerId;
  bool _pendingRefreshQueued = false;
  bool _pendingRefreshFullProbe = false;
  bool _reloadRequested = false;
  Future<void> Function(String serverId)? _onRemoveServerDownloads;

  void registerServerDownloadsCleanup(
    Future<void> Function(String serverId)? callback,
  ) {
    _onRemoveServerDownloads = callback;
  }

  @override
  ServersState build() {
    ref.onDispose(() {
      _pingTimer?.cancel();
      _probeClient?.close();
      _probeClient = null;
      _probeClientKey = null;
    });
    unawaited(load());
    return const ServersState();
  }

  SubsonicClient _clientForProbe(ServerConfig srv, AppLogger logger) {
    final headersKey = srv.customHeaders.isEmpty
        ? ''
        : (srv.customHeaders.entries
              .map((e) => '${e.key}=${e.value}')
              .toList()
            ..sort()).join('&');
    final key =
        '${srv.id}|${srv.effectiveBaseUrl}|${srv.authMode.id}|${srv.username}|${srv.credential}|${srv.allowSelfSignedCert}|$headersKey';
    if (_probeClient != null && _probeClientKey == key) {
      return _probeClient!;
    }
    _probeClient?.close();
    final created = SubsonicClient(srv, logger: logger);
    _probeClient = created;
    _probeClientKey = key;
    return created;
  }

  Future<void> load({bool force = false}) {
    final inflight = _pendingLoad;
    if (inflight != null) {
      if (force) _reloadRequested = true;
      return inflight;
    }
    final next = _doLoadLoop().whenComplete(() {
      _pendingLoad = null;
    });
    _pendingLoad = next;
    return next;
  }

  Future<void> _doLoadLoop() async {
    do {
      _reloadRequested = false;
      await _doLoad();
    } while (_reloadRequested && ref.mounted);
  }

  Future<void> _doLoad() async {
    final db = ref.read(appDatabaseProvider);
    var list = await db.loadServers();
    if (!ref.mounted) return;
    final webCfg = ref.read(webSettingsProvider);
    if (list.isEmpty && webCfg.hasAutoLogin) {
      final useApiKey = webCfg.apiKey.trim().isNotEmpty;
      final draft = ServerConfig(
        id: 'web-locked',
        name: webCfg.serverName,
        baseUrl: webCfg.effectiveServerUrl,
        authMode: useApiKey ? AuthMode.apiKey : AuthMode.token,
        username: webCfg.username,
        credential: useApiKey ? webCfg.apiKey : webCfg.password,
        isActive: true,
      );
      try {
        await saveAndConnect(draft, reload: false);
        if (!ref.mounted) return;
      } catch (e) {
        if (!ref.mounted) return;
        ref.read(appLoggerProvider).warn('Web auto-login failed: $e');
      }
      list = await db.loadServers();
      if (!ref.mounted) return;
    }
    ServerConfig? active;
    for (final s in list) {
      if (s.isActive) {
        active = s;
        break;
      }
    }
    active ??= list.isNotEmpty ? list.first : null;
    final switched =
        _lastActiveServerId != null && active?.id != _lastActiveServerId;
    _lastActiveServerId = active?.id;
    state = state.copyWith(
      servers: list,
      activeServer: active,
      clearActive: active == null,
      loaded: true,
      reachable: (switched || (active?.isLocal ?? false)) ? true : null,
      clearAuthError: switched || active == null || active.isLocal,
      clearScan: active?.isLocal == true,
    );
    if (active == null || !active.isLocal) {
      unawaited(
        AndroidMediaProviderBridge.setAllowedOrigins([
          for (final s in list)
            if (!s.isLocal) ...[
              s.baseUrl,
              if (s.normalizedLocalUrl != null) s.normalizedLocalUrl!,
            ],
        ]),
      );
    }
    if (active?.isLocal == true) {
      _pingTimer?.cancel();
      _pingTimer = null;
    } else {
      _startReachabilityMonitor();
    }
    if (switched) {
      await ref.read(playbackControllerProvider).onServerSwitched();
      if (!ref.mounted) return;
    }
    if (active != null) {
      if (active.isLocal) {
        if (!kIsWeb) {
          unawaited(_scanLocalFoldersIfAny());
        }
        if (!switched) {
          unawaited(
            ref
                .read(playbackControllerProvider)
                .restoreLocalQueueOnLaunch(force: false),
          );
        }
        return;
      }
      unawaited(refreshActiveStatus(fullProbe: true));
      unawaited(() async {
        final ctrl = ref.read(playbackControllerProvider);
        unawaited(ctrl.flushPendingScrobbles());
        var prioritizeServer = false;
        try {
          prioritizeServer =
              (await ref
                  .read(appDatabaseProvider)
                  .getSetting('playback.prioritizeServerQueue')) ==
              'true';
        } catch (_) {}
        if (!ref.mounted) return;
        if (prioritizeServer) {
          final loadedServer = await ctrl.loadServerQueueFromServer(
            force: switched,
          );
          if (!loadedServer && !switched && ref.mounted) {
            await ctrl.restoreLocalQueueOnLaunch(force: false);
          }
        } else {
          final restoredLocal = switched
              ? false
              : await ctrl.restoreLocalQueueOnLaunch(force: false);
          if (!restoredLocal && ref.mounted) {
            await ctrl.loadServerQueueFromServer(force: switched);
          }
        }
      }());
    }
  }

  Future<void> _scanLocalFoldersIfAny() async {
    if (kIsWeb || !ref.mounted) return;
    try {
      final folders = await ref
          .read(appDatabaseProvider)
          .loadLocalFolders(enabledOnly: true);
      if (!ref.mounted || folders.isEmpty) return;
      await ref.read(localLibraryScannerProvider).scanAll();
    } catch (e) {
      if (ref.mounted) {
        ref
            .read(appLoggerProvider)
            .warn('[local-scan] Background scan failed: $e');
      }
    }
  }

  /// Enables (or switches to) the local folder library profile without any
  /// network calls, and triggers a quiet background scan if folders exist.
  Future<ServerConfig> enableLocalLibraryMode({
    String name = 'Local Music',
  }) async {
    final db = ref.read(appDatabaseProvider);
    var existing = state.servers.where((s) => s.isLocal).firstOrNull;
    if (existing == null && !state.loaded) {
      final persisted = await db.loadServers();
      if (!ref.mounted) return ServerConfig.localProfile(name: name);
      existing = persisted.where((s) => s.isLocal).firstOrNull;
    }
    if (existing != null) {
      if (state.activeServer?.id != existing.id) {
        await switchServer(existing.id);
      } else if (!state.reachable || state.authError != null) {
        state = state.copyWith(reachable: true, clearAuthError: true);
      }
      if (ref.mounted && !kIsWeb) {
        unawaited(_scanLocalFoldersIfAny());
      }
      return state.activeServer ?? existing;
    }

    final prevId = state.activeServer?.id;
    final profile = ServerConfig.localProfile(name: name);
    await db.upsertServer(profile);
    await db.setActiveServer(profile.id);
    if (!ref.mounted) return profile;

    final list = await db.loadServers();
    if (!ref.mounted) return profile;
    final activeLocal =
        list.where((s) => s.id == profile.id).firstOrNull ?? profile;
    final switched =
        _lastActiveServerId != null && _lastActiveServerId != activeLocal.id;
    _lastActiveServerId = activeLocal.id;

    if (prevId != null && prevId != activeLocal.id) {
      ref.read(serverCacheProvider).invalidateServer(prevId);
    }
    ref.read(serverCacheProvider).invalidateServer(activeLocal.id);
    ref.read(lyricsSelectionProvider.notifier).clear();
    ref.read(lyricsTimingOffsetProvider.notifier).clearActive();

    state = state.copyWith(
      servers: list,
      activeServer: activeLocal,
      loaded: true,
      reachable: true,
      clearAuthError: true,
      clearScan: true,
    );
    _pingTimer?.cancel();
    _pingTimer = null;

    if (switched) {
      await ref.read(playbackControllerProvider).onServerSwitched();
      if (!ref.mounted) return activeLocal;
    }
    ref
        .read(appLoggerProvider)
        .info('[servers] Enabled Local Folders mode ("${activeLocal.name}")');
    if (!kIsWeb) {
      unawaited(_scanLocalFoldersIfAny());
    }
    return activeLocal;
  }

  void _startReachabilityMonitor() {
    _pingTimer?.cancel();
    if (state.activeServer?.isLocal == true) {
      _pingTimer = null;
      return;
    }
    _pingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (state.activeServer?.isLocal == true) return;
        unawaited(refreshActiveStatus(fullProbe: false));
      },
    );
  }

  Future<ServerConfig> _applyProbeToServer(
    ServerConfig srv,
    ServerProbeResult probe,
  ) {
    final nextExts = probe.extensionsProbed
        ? (probe.extensions.isNotEmpty
              ? probe.extensions
              : (probe.openSubsonic
                    ? const <OpenSubsonicExtension>[]
                    : srv.extensions))
        : srv.extensions;
    return Future.value(
      srv.copyWith(
        username: probe.resolvedUsername.isNotEmpty
            ? probe.resolvedUsername
            : srv.username,
        isAdmin: probe.isAdmin,
        serverType: probe.serverType.isNotEmpty ? probe.serverType : srv.serverType,
        serverVersion: probe.serverVersion.isNotEmpty
            ? probe.serverVersion
            : srv.serverVersion,
        onzokuVersion: probe.onzokuVersion.isNotEmpty
            ? probe.onzokuVersion
            : (!probe.extensionsProbed || nextExts.isEmpty
                  ? srv.onzokuVersion
                  : ''),
        extensions: nextExts,
      ),
    );
  }

  static bool _serverMetadataChanged(ServerConfig a, ServerConfig b) =>
      a.isAdmin != b.isAdmin ||
      a.username != b.username ||
      a.serverType != b.serverType ||
      a.serverVersion != b.serverVersion ||
      a.onzokuVersion != b.onzokuVersion ||
      !extensionListsEqual(a.extensions, b.extensions);

  Future<void> refreshActiveStatus({bool fullProbe = true}) {
    final targetId = state.activeServer?.id;
    final inflight = _pendingRefresh;
    if (inflight != null) {
      if (targetId != null &&
          (targetId != _pendingRefreshServerId ||
              (fullProbe && !_pendingRefreshFullProbe))) {
        _pendingRefreshQueued = true;
        _pendingRefreshFullProbe = _pendingRefreshFullProbe || fullProbe;
      }
      return inflight;
    }
    _pendingRefreshServerId = targetId;
    _pendingRefreshFullProbe = fullProbe;
    final next = _doRefreshActiveStatusLoop(initialFullProbe: fullProbe)
        .whenComplete(() {
          _pendingRefresh = null;
          _pendingRefreshServerId = null;
          _pendingRefreshQueued = false;
          _pendingRefreshFullProbe = false;
        });
    _pendingRefresh = next;
    return next;
  }

  Future<void> _doRefreshActiveStatusLoop({
    required bool initialFullProbe,
  }) async {
    var nextFullProbe = initialFullProbe;
    while (ref.mounted) {
      _pendingRefreshQueued = false;
      _pendingRefreshServerId = state.activeServer?.id;
      _pendingRefreshFullProbe = nextFullProbe;
      await _doRefreshActiveStatus(fullProbe: nextFullProbe);
      if (!_pendingRefreshQueued || !ref.mounted) break;
      nextFullProbe = _pendingRefreshFullProbe;
    }
  }

  Future<void> _doRefreshActiveStatus({required bool fullProbe}) async {
    var srv = state.activeServer;
    if (srv == null) return;
    if (srv.isLocal) {
      if (!state.reachable || state.authError != null) {
        state = state.copyWith(reachable: true, clearAuthError: true);
      }
      return;
    }
    if (srv.normalizedLocalUrl != null) {
      final resolver = ref.read(serverUrlResolverProvider);
      final resolvedSrv = await resolver.resolveServer(
        srv,
        forceRefresh: fullProbe || !state.reachable,
      );
      if (!ref.mounted || state.activeServer?.id != srv.id) return;
      if (resolvedSrv.resolvedBaseUrl != srv.resolvedBaseUrl) {
        srv = resolvedSrv;
        state = state.copyWith(activeServer: srv);
      }
    }
    final wasReachable = state.reachable;
    final logger = ref.read(appLoggerProvider);
    final client = _clientForProbe(srv, logger);
    final needsFullProbe =
        fullProbe || !wasReachable || _probedServerId != srv.id;

    try {
      if (!needsFullProbe) {
        await client.ping();
        if (!ref.mounted || state.activeServer?.id != srv.id) return;
        if (!state.reachable || state.authError != null) {
          state = state.copyWith(reachable: true, clearAuthError: true);
        }
        return;
      }

      final probe = await client.probeServer();
      if (!ref.mounted || state.activeServer?.id != srv.id) return;
      if (probe.extensionsProbed) {
        _probedServerId = srv.id;
      }
      final latestSrv = state.activeServer!;
      final updated = await _applyProbeToServer(latestSrv, probe);
      if (!ref.mounted || state.activeServer?.id != srv.id) return;
      final metaChanged = _serverMetadataChanged(latestSrv, updated);
      if (fullProbe || metaChanged) {
        ref.read(serverCacheProvider).invalidate(updated.id, 'supportsUpload');
        ref.invalidate(uploadSupportedProvider);
      }
      if (metaChanged) {
        final db = ref.read(appDatabaseProvider);
        await db.upsertServer(updated);
        if (!ref.mounted || state.activeServer?.id != srv.id) return;
        ref.read(serverCacheProvider).invalidatePrefix(updated.id, 'lyrics::');
        final updatedList = [
          for (final item in state.servers)
            item.id == updated.id ? updated : item,
        ];
        state = state.copyWith(
          servers: updatedList,
          activeServer: state.activeServer?.id == updated.id
              ? updated
              : state.activeServer,
        );
      }

      if (state.activeServer?.id != srv.id) return;
      ScanStatus? scan;
      try {
        scan = await client.getScanStatus();
      } on SubsonicException {
        // Scan status requires admin privileges on some servers.
      }
      if (!ref.mounted) return;
      if (state.activeServer?.id != srv.id) return;
      state = state.copyWith(
        reachable: true,
        clearAuthError: true,
        scanStatus: scan,
      );
      if (!wasReachable) {
        logger.info('[servers] Server "${srv.name}" is reachable again');
        final cbs = ref.read(_apiActivityCallbacksProvider);
        for (final cb in List<void Function()>.of(cbs)) {
          cb();
        }
      }
    } on SubsonicException catch (e) {
      if (!ref.mounted || state.activeServer?.id != srv.id) return;
      if (e.isAuthError) {
        clearSessionTokenCache(srv.id);
        ref.read(serverCacheProvider).invalidateServer(srv.id);
        state = state.copyWith(
          reachable: false,
          authError: e.message,
          clearScan: true,
        );
        logger.warn(
          '[servers] Authentication failed for "${srv.name}": ${e.message}',
        );
        return;
      }
      if (e.isNetworkError) {
        // Before declaring a previously reachable server offline/unreachable,
        // perform one quiet retry so transient mobile handoffs don't flash
        // "not connected".
        if (wasReachable) {
          await Future<void>.delayed(const Duration(milliseconds: 1200));
          if (!ref.mounted || state.activeServer?.id != srv.id) return;
          try {
            await client.ping();
            if (!ref.mounted || state.activeServer?.id != srv.id) return;
            return;
          } on SubsonicException catch (retryErr) {
            if (retryErr.isAuthError) {
              clearSessionTokenCache(srv.id);
              ref.read(serverCacheProvider).invalidateServer(srv.id);
              state = state.copyWith(
                reachable: false,
                authError: retryErr.message,
                clearScan: true,
              );
              logger.warn(
                '[servers] Authentication failed for "${srv.name}": ${retryErr.message}',
              );
              return;
            }
            if (!retryErr.isNetworkError) return;
          }
        }
        if (!ref.mounted || state.activeServer?.id != srv.id) return;
        state = state.copyWith(reachable: false);
        if (wasReachable) {
          logger.warn(
            '[servers] Server "${srv.name}" became unreachable: ${e.message}',
          );
        }
      }
    }
  }

  /// Tests credentials via `probeServer`, persists the server profile, activates it, and refreshes server capabilities.
  Future<ServerConfig> saveAndConnect(
    ServerConfig draft, {
    bool reload = true,
  }) async {
    final prevServer = state.activeServer;
    final prevId = prevServer?.id;
    if (draft.isLocal) {
      final verified = draft.copyWith(
        isActive: true,
        serverType: 'local',
        serverVersion:
            draft.serverVersion.isNotEmpty ? draft.serverVersion : '1.0',
        clearLocalUrl: true,
        clearResolvedBaseUrl: true,
      );
      final db = ref.read(appDatabaseProvider);
      await db.upsertServer(verified);
      await db.setActiveServer(verified.id);
      await db.clearUiCacheForServer(verified.id);
      if (!ref.mounted) return verified;
      if (prevId != null && prevId != verified.id) {
        ref.read(serverCacheProvider).invalidateServer(prevId);
      }
      clearSessionTokenCache(verified.id);
      ref.read(serverCacheProvider).invalidateServer(verified.id);
      ref.read(lyricsSelectionProvider.notifier).clear();
      ref.read(lyricsTimingOffsetProvider.notifier).clearActive();
      ref
          .read(appLoggerProvider)
          .info('[servers] Connected to local library "${verified.name}"');
      if (reload) {
        await load(force: true);
        if (!ref.mounted) return verified;
      }
      if (!state.reachable || state.authError != null) {
        state = state.copyWith(reachable: true, clearAuthError: true);
      }
      return verified;
    }
    final rawLocal = draft.normalizedLocalUrl;
    final normalizedLocal =
        rawLocal != null ? normalizeServerUrl(rawLocal) : null;
    final normalized = draft.copyWith(
      baseUrl: normalizeServerUrl(draft.baseUrl),
      localUrl: normalizedLocal,
      clearLocalUrl: normalizedLocal == null || normalizedLocal.isEmpty,
      customHeaders: sanitizeCustomHeaders(draft.customHeaders),
      clearResolvedBaseUrl: true,
    );
    final resolver = ref.read(serverUrlResolverProvider);
    resolver.invalidate(normalized.id);
    final probeTarget = normalized.normalizedLocalUrl != null
        ? await resolver.resolveServer(normalized, forceRefresh: true)
        : normalized;
    final logger = ref.read(appLoggerProvider);
    final client = SubsonicClient(probeTarget, logger: logger);
    final ServerProbeResult probe;
    try {
      probe = await client.probeServer();
    } catch (e) {
      logger.error('[servers] Connect failed for "${draft.name}": $e');
      rethrow;
    } finally {
      client.close();
    }
    final verified = normalized.copyWith(
      username: probe.resolvedUsername.isNotEmpty
          ? probe.resolvedUsername
          : normalized.username,
      isActive: true,
      isAdmin: probe.isAdmin,
      serverType: probe.serverType,
      serverVersion: probe.serverVersion,
      onzokuVersion: probe.onzokuVersion,
      extensions: probe.extensions,
    );
    if (!ref.mounted) return verified;
    final db = ref.read(appDatabaseProvider);
    await db.upsertServer(verified);
    await db.setActiveServer(verified.id);
    await db.clearUiCacheForServer(verified.id);
    if (!ref.mounted) return verified;
    if (prevId != null && prevId != verified.id) {
      ref.read(serverCacheProvider).invalidateServer(prevId);
    }
    clearSessionTokenCache(verified.id);
    ref.read(serverCacheProvider).invalidateServer(verified.id);
    ref.read(lyricsSelectionProvider.notifier).clear();
    ref.read(lyricsTimingOffsetProvider.notifier).clearActive();
    logger.info(
      '[servers] Connected to "${verified.name}" (${verified.serverType} ${verified.serverVersion})',
    );
    if (reload) {
      await load(force: true);
      if (!ref.mounted) return verified;
    }
    if (!state.reachable || state.authError != null) {
      state = state.copyWith(reachable: true, clearAuthError: true);
    }
    final sameServerAuthOrUrlChanged =
        prevServer != null &&
        prevServer.id == verified.id &&
        (prevServer.baseUrl != verified.baseUrl ||
            prevServer.normalizedLocalUrl != verified.normalizedLocalUrl ||
            prevServer.allowSelfSignedCert != verified.allowSelfSignedCert ||
            !mapEquals(prevServer.customHeaders, verified.customHeaders) ||
            prevServer.username != verified.username ||
            prevServer.credential != verified.credential ||
            prevServer.authMode != verified.authMode);
    if (sameServerAuthOrUrlChanged) {
      await ref
          .read(playbackControllerProvider)
          .applyPlaybackPreferences(qualityChanged: true);
    }
    return verified;
  }

  Future<void> switchServer(String serverId) async {
    final prevId = state.activeServer?.id;
    final logger = ref.read(appLoggerProvider);
    final db = ref.read(appDatabaseProvider);
    final servers = await db.loadServers();
    if (!ref.mounted) return;
    ServerConfig? target;
    for (final s in servers) {
      if (s.id == serverId) {
        target = s;
        break;
      }
    }
    final targetName = target?.name ?? serverId;
    logger.info('[servers] Switching active server to "$targetName" ($serverId)');
    await db.setActiveServer(serverId);
    if (!ref.mounted) return;
    if (target != null && !target.isLocal) {
      final resolvedTarget = target.normalizedLocalUrl != null
          ? await ref.read(serverUrlResolverProvider).resolveServer(target)
          : target;
      if (!ref.mounted) return;
      final probeClient = SubsonicClient(resolvedTarget, logger: logger);
      try {
        final probe = await probeClient
            .probeServer()
            .timeout(const Duration(seconds: 4));
        final updated = await _applyProbeToServer(target, probe);
        if (_serverMetadataChanged(target, updated)) {
          await db.upsertServer(updated.copyWith(isActive: true));
        }
      } catch (e) {
        logger.warn(
          '[servers] Probe failed during switch to "$targetName": $e',
        );
      } finally {
        probeClient.close();
      }
    }
    if (!ref.mounted) return;
    if (prevId != null) {
      ref.read(serverCacheProvider).invalidateServer(prevId);
    }
    ref.read(serverCacheProvider).invalidateServer(serverId);
    ref.read(lyricsSelectionProvider.notifier).clear();
    ref.read(lyricsTimingOffsetProvider.notifier).clearActive();
    await load(force: true);
  }

  /// Updates the active server's stored username after a self-rename on the
  /// server, migrates local per-user settings scope, clears cached auth tokens,
  /// and updates state immediately so subsequent API calls stay authenticated.
  Future<void> updateActiveUsername(String newUsername) async {
    final trimmed = newUsername.trim();
    final srv = state.activeServer;
    if (srv == null || trimmed.isEmpty || trimmed == srv.username) return;
    final oldUsername = srv.username;
    final db = ref.read(appDatabaseProvider);
    await migrateUserSettingsScope(db, srv.id, oldUsername, trimmed);
    if (!ref.mounted) return;
    final updated = srv.copyWith(username: trimmed);
    await db.upsertServer(updated);
    await db.clearUiCacheForServer(srv.id);
    if (!ref.mounted) return;
    clearSessionTokenCache(srv.id);
    ref.read(serverCacheProvider).invalidateServer(srv.id);
    final updatedList = [
      for (final item in state.servers) item.id == updated.id ? updated : item,
    ];
    state = state.copyWith(
      servers: updatedList,
      activeServer: updated,
      clearAuthError: true,
    );
    ref.read(appLoggerProvider).info(
      '[servers] Updated active username for "${srv.name}": $oldUsername -> $trimmed',
    );
  }

  Future<void> removeServer(String serverId) async {
    final existing = state.servers.where((s) => s.id == serverId).firstOrNull;
    final label = existing != null ? '"${existing.name}" ($serverId)' : serverId;
    final db = ref.read(appDatabaseProvider);
    final cleanup = _onRemoveServerDownloads;
    if (cleanup != null) {
      await cleanup(serverId);
    } else {
      final rows = await db.loadDownloadedTracks(serverId);
      await db.clearAllDownloadsForServer(serverId);
      for (final row in rows) {
        await DownloadStorage.deleteFileQuietly(row.localPath);
        await DownloadStorage.deleteFileQuietly(row.coverPath);
      }
    }
    if (!ref.mounted) return;
    await db.deleteServer(serverId);
    await db.clearUiCacheForServer(serverId);
    clearSessionTokenCache(serverId);
    if (!ref.mounted) return;
    ref.read(serverUrlResolverProvider).invalidate(serverId);
    ref.read(serverCacheProvider).invalidateServer(serverId);
    ref.read(appLoggerProvider).info('[servers] Removed server $label');
    await load(force: true);
  }
}

final serverUrlResolverProvider = Provider<ServerUrlResolver>(
  (_) => ServerUrlResolver(),
);

final serversProvider = NotifierProvider<ServersNotifier, ServersState>(
  ServersNotifier.new,
);

final activeServerProvider = Provider<ServerConfig?>(
  (ref) => ref.watch(serversProvider.select((s) => s.activeServer)),
);

final _apiActivityCallbacksProvider = Provider<List<void Function()>>(
  (_) => <void Function()>[],
);

class LocalLibraryScanProgressNotifier extends Notifier<LocalScanProgress> {
  @override
  LocalScanProgress build() => const LocalScanProgress();

  void update(LocalScanProgress p) => state = p;
}

final localLibraryScanProgressProvider =
    NotifierProvider<LocalLibraryScanProgressNotifier, LocalScanProgress>(
      LocalLibraryScanProgressNotifier.new,
    );

class LocalLibraryIndexNotifier extends Notifier<LocalLibraryIndex> {
  @override
  LocalLibraryIndex build() {
    final isLocal = ref.watch(
      activeServerProvider.select((s) => s?.isLocal ?? false),
    );
    if (!isLocal) {
      return const LocalLibraryIndex.empty();
    }
    // Load asynchronously without subscribing to Drift `.watch()` streams,
    // which keep `StreamQueryStore` timers open across widget tests.
    unawaited(Future.microtask(reload));
    return const LocalLibraryIndex.empty();
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final db = ref.read(appDatabaseProvider);
    try {
      final results = await Future.wait<Object>([
        db.loadLocalTracks(includeDisabledFolders: true),
        db.loadLocalFolders(),
      ]);
      if (!ref.mounted) return;
      final tracks = results[0] as List<LocalTrack>;
      final folders = results[1] as List<LocalFolder>;
      state = LocalLibraryIndex.fromRows(tracks, folders);
    } catch (_) {
      // Ignore transient errors during database teardown.
    }
  }
}

final localLibraryIndexProvider =
    NotifierProvider<LocalLibraryIndexNotifier, LocalLibraryIndex>(
      LocalLibraryIndexNotifier.new,
    );

final localLibraryScannerProvider = Provider<LocalLibraryScanner>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final logger = ref.read(appLoggerProvider);
  return LocalLibraryScanner(
    db,
    logger: logger,
    onProgress: (p) {
      if (!ref.mounted) return;
      ref.read(localLibraryScanProgressProvider.notifier).update(p);
    },
    onLibraryChanged: () {
      if (!ref.mounted) return;
      unawaited(ref.read(localLibraryIndexProvider.notifier).reload());
      ref.read(serverCacheProvider).invalidateServer(ServerConfig.localServerId);
      if (ref.read(activeServerProvider)?.isLocal ?? false) {
        ref.invalidate(homeFeedProvider);
        ref.invalidate(libraryOverviewProvider);
        ref.invalidate(playlistsProvider);
        ref.invalidate(starredProvider);
      }
    },
  );
});

final Provider<SubsonicClient?> subsonicClientProvider =
    Provider<SubsonicClient?>((ref) {
  final srv = ref.watch(activeServerProvider);
  if (srv == null) return null;
  final apiActivityCallbacks = ref.read(_apiActivityCallbacksProvider);
  void notifyApiSuccess() {
    if (!ref.mounted) return;
    for (final cb in List<void Function()>.of(apiActivityCallbacks)) {
      cb();
    }
  }
  final appLocale = ref.watch(settingsProvider.select((s) => s.appLocale));
  final localeCode = _effectiveAppLocaleCode(appLocale);
  if (srv.isLocal) {
    final client = LocalLibraryClient(
      server: srv,
      db: ref.read(appDatabaseProvider),
      scanner: ref.read(localLibraryScannerProvider),
      logger: ref.read(appLoggerProvider),
      onApiSuccess: notifyApiSuccess,
      localeCode: localeCode,
    );
    ref.onDispose(client.close);
    return client;
  }
  final extFormPost = ref.watch(settingsProvider.select((s) => s.extFormPost));
  final client = SubsonicClient(
    srv,
    preferFormPost: extFormPost && srv.supportsExtension('formPost'),
    logger: ref.read(appLoggerProvider),
    onApiSuccess: notifyApiSuccess,
    localeCode: localeCode,
  );
  ref.onDispose(client.close);
  return client;
});

/// Current surface ambience palette controller.
class AmbienceNotifier extends Notifier<AmbiencePalette?> {
  @override
  AmbiencePalette? build() => null;

  void setPalette(AmbiencePalette? palette) => state = palette;
}

final ambiencePaletteProvider =
    NotifierProvider<AmbienceNotifier, AmbiencePalette?>(AmbienceNotifier.new);

@immutable
class HomeFeedData {
  const HomeFeedData({
    this.heroSongs = const [],
    this.recent = const [],
    this.frequent = const [],
    this.newest = const [],
    this.random = const [],
    this.playlists = const [],
  });

  final List<Track> heroSongs;
  final List<Album> recent;
  final List<Album> frequent;
  final List<Album> newest;
  final List<Album> random;
  final List<Playlist> playlists;

  Album? get heroAlbum {
    if (recent.isNotEmpty) return recent.first;
    if (newest.isNotEmpty) return newest.first;
    if (random.isNotEmpty) return random.first;
    return null;
  }

  Map<String, dynamic> toJson() => {
    'heroSongs': [for (final t in heroSongs) t.toJson()],
    'recent': [for (final a in recent) a.toJson()],
    'frequent': [for (final a in frequent) a.toJson()],
    'newest': [for (final a in newest) a.toJson()],
    'random': [for (final a in random) a.toJson()],
    'playlists': [for (final p in playlists) p.toJson()],
  };

  factory HomeFeedData.fromJson(Map<String, dynamic> json) {
    List<Album> albumsOf(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Album.fromJson)
            .toList();
    return HomeFeedData(
      heroSongs: (json['heroSongs'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(),
      recent: albumsOf('recent'),
      frequent: albumsOf('frequent'),
      newest: albumsOf('newest'),
      random: albumsOf('random'),
      playlists: (json['playlists'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Playlist.fromJson)
          .toList(),
    );
  }
}

Future<T> _withRetries<T>(
  Future<T> Function() op, {
  int maxAttempts = 3,
}) async {
  Object? lastError;
  for (var attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await op();
    } catch (e) {
      lastError = e;
      if (e is SubsonicException && !e.isNetworkError) rethrow;
      if (attempt < maxAttempts) {
        await Future<void>.delayed(Duration(milliseconds: 250 * attempt));
      }
    }
  }
  throw lastError!;
}

class PlaylistsNotifier extends StaleWhileRevalidateNotifier<List<Playlist>> {
  @override
  String get cacheKey => 'playlists';

  @override
  List<Playlist> get emptyValue => const [];

  @override
  List<Playlist> decodePayload(Object? decoded) {
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(Playlist.fromJson)
        .toList();
  }

  @override
  Object? encodePayload(List<Playlist> value) => [
    for (final p in value) p.toJson(),
  ];

  @override
  Future<List<Playlist>> fetchRemote(ServerConfig srv, SubsonicClient client) =>
      _withRetries(() => client.getPlaylists());
}

/// Shared playlists provider so Home and Library reuse the same playlist fetch.
final playlistsProvider =
    AsyncNotifierProvider<PlaylistsNotifier, List<Playlist>>(
      PlaylistsNotifier.new,
    );

class StarredNotifier extends StaleWhileRevalidateNotifier<SearchResult> {
  @override
  String get cacheKey => 'starred';

  @override
  SearchResult get emptyValue => const SearchResult();

  @override
  SearchResult decodePayload(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return const SearchResult();
    return SearchResult.fromJson(decoded);
  }

  @override
  Object? encodePayload(SearchResult value) => value.toJson();

  @override
  Future<SearchResult> fetchRemote(ServerConfig srv, SubsonicClient client) =>
      _withRetries(() => client.getStarred2());

  @override
  void onFreshData(ServerConfig srv, SearchResult value) {
    if (!ref.mounted) return;
    final settings = ref.read(settingsProvider);
    if (settings.autoDownloadStarred && value.songs.isNotEmpty) {
      unawaited(
        ref.read(downloadManagerProvider).syncStarredDownloads(value.songs),
      );
    }
  }
}

/// Standalone starred items provider so Home and other screens can watch
/// starred tracks/albums/artists without triggering unpaginated `getArtists()`.
final starredProvider = AsyncNotifierProvider<StarredNotifier, SearchResult>(
  StarredNotifier.new,
);

class HomeFeedNotifier extends StaleWhileRevalidateNotifier<HomeFeedData> {
  @override
  void watchDependencies() {
    ref.watch(selectedMusicFolderIdProvider);
  }

  @override
  String get cacheKey {
    final folderId = ref.read(selectedMusicFolderIdProvider);
    return folderId == null ? 'homeFeed' : 'homeFeed::folder::$folderId';
  }

  @override
  HomeFeedData get emptyValue => const HomeFeedData();

  @override
  HomeFeedData decodePayload(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return const HomeFeedData();
    return HomeFeedData.fromJson(decoded);
  }

  @override
  Object? encodePayload(HomeFeedData value) => value.toJson();

  @override
  Future<HomeFeedData> fetchRemote(
    ServerConfig srv,
    SubsonicClient client,
  ) async {
    final musicFolderId = ref.read(selectedMusicFolderIdProvider);
    try {
      final results = await _withRetries(() async {
        final fHero = client
            .getRandomSongs(size: 10, musicFolderId: musicFolderId)
            .catchError((_) => const <Track>[]);
        final fRecent = client.getAlbumList2(
          type: 'recent',
          size: 15,
          musicFolderId: musicFolderId,
        );
        final fFreq = client.getAlbumList2(
          type: 'frequent',
          size: 15,
          musicFolderId: musicFolderId,
        );
        final fNew = client.getAlbumList2(
          type: 'newest',
          size: 15,
          musicFolderId: musicFolderId,
        );
        final fRand = client.getAlbumList2(
          type: 'random',
          size: 15,
          musicFolderId: musicFolderId,
        );
        final fPlaylists = client.getPlaylists();
        return (
          await fHero,
          await fRecent,
          await fFreq,
          await fNew,
          await fRand,
          await fPlaylists,
        );
      });
      return HomeFeedData(
        heroSongs: results.$1,
        recent: results.$2,
        frequent: results.$3,
        newest: results.$4,
        random: results.$5,
        playlists: results.$6,
      );
    } catch (e) {
      ref.read(appLoggerProvider).error('Home fetch failed: $e');
      rethrow;
    }
  }

  @override
  void onFreshData(ServerConfig srv, HomeFeedData value) {
    ref.read(playlistsProvider.notifier).syncFromExternal(srv, value.playlists);
  }
}

final homeFeedProvider = AsyncNotifierProvider<HomeFeedNotifier, HomeFeedData>(
  HomeFeedNotifier.new,
);

@immutable
class LibraryOverviewData {
  const LibraryOverviewData({
    this.albums = const [],
    this.artists = const [],
    this.playlists = const [],
    this.starred = const SearchResult(),
  });

  final List<Album> albums;
  final List<Artist> artists;
  final List<Playlist> playlists;
  final SearchResult starred;

  Map<String, dynamic> toJson() => {
    'albums': [for (final a in albums) a.toJson()],
    'artists': [for (final a in artists) a.toJson()],
    'playlists': [for (final p in playlists) p.toJson()],
    'starred': starred.toJson(),
  };

  factory LibraryOverviewData.fromJson(Map<String, dynamic> json) {
    final starredRaw = json['starred'];
    return LibraryOverviewData(
      albums: (json['albums'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Album.fromJson)
          .toList(),
      artists: (json['artists'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Artist.fromJson)
          .toList(),
      playlists: (json['playlists'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Playlist.fromJson)
          .toList(),
      starred: starredRaw is Map<String, dynamic>
          ? SearchResult.fromJson(starredRaw)
          : const SearchResult(),
    );
  }
}

class LibraryOverviewNotifier
    extends StaleWhileRevalidateNotifier<LibraryOverviewData> {
  @override
  void watchDependencies() {
    ref.watch(selectedMusicFolderIdProvider);
  }

  @override
  String get cacheKey {
    final folderId = ref.read(selectedMusicFolderIdProvider);
    return folderId == null
        ? 'libraryOverview'
        : 'libraryOverview::folder::$folderId';
  }

  @override
  LibraryOverviewData get emptyValue => const LibraryOverviewData();

  @override
  LibraryOverviewData decodePayload(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return const LibraryOverviewData();
    return LibraryOverviewData.fromJson(decoded);
  }

  @override
  Object? encodePayload(LibraryOverviewData value) => value.toJson();

  @override
  Future<LibraryOverviewData> fetchRemote(
    ServerConfig srv,
    SubsonicClient client,
  ) async {
    final musicFolderId = ref.read(selectedMusicFolderIdProvider);
    try {
      return await _withRetries(() async {
        final (albums, artists, playlists, starred) = await (
          client.getAlbumList2(
            type: 'alphabeticalByName',
            size: 80,
            musicFolderId: musicFolderId,
          ),
          client.getArtists(musicFolderId: musicFolderId),
          client.getPlaylists(),
          client.getStarred2(),
        ).wait;
        return LibraryOverviewData(
          albums: albums,
          artists: artists,
          playlists: playlists,
          starred: starred,
        );
      });
    } catch (e) {
      ref.read(appLoggerProvider).error('Library fetch failed: $e');
      rethrow;
    }
  }

  @override
  void onFreshData(ServerConfig srv, LibraryOverviewData value) {
    ref.read(playlistsProvider.notifier).syncFromExternal(srv, value.playlists);
    ref.read(starredProvider.notifier).syncFromExternal(srv, value.starred);
  }
}

final libraryOverviewProvider =
    AsyncNotifierProvider<LibraryOverviewNotifier, LibraryOverviewData>(
      LibraryOverviewNotifier.new,
    );

AlbumDetailBundle? _offlineAlbumBundle(DownloadsState downloads, String albumId) {
  OfflineContainerEntry? container;
  for (final c in downloads.containers) {
    if (c.type == 'album' && c.id == albumId) {
      container = c;
      break;
    }
  }
  final tracks = <Track>[];
  if (container != null) {
    for (final tid in container.trackIds) {
      final entry = downloads.tracks[tid];
      if (entry != null) tracks.add(entry.track);
    }
  }
  if (tracks.isEmpty) {
    for (final entry in downloads.tracks.values) {
      if (entry.track.albumId == albumId) {
        tracks.add(entry.track);
      }
    }
    tracks.sort((a, b) {
      final disc = a.discNumber.compareTo(b.discNumber);
      if (disc != 0) return disc;
      return a.track.compareTo(b.track);
    });
  }
  if (tracks.isEmpty) return null;
  final first = tracks.first;
  final totalDuration = tracks.fold<int>(0, (sum, t) => sum + t.duration);
  final album = Album(
    id: albumId,
    name: container != null && container.title.isNotEmpty
        ? container.title
        : (first.album.isNotEmpty ? first.album : albumId),
    artist: container != null && container.subtitle.isNotEmpty
        ? container.subtitle
        : first.artist,
    artistId: first.artistId,
    artists: first.artists,
    displayArtist: first.displayArtist,
    coverArt: container != null && container.coverId.isNotEmpty
        ? container.coverId
        : first.coverArt,
    songCount: tracks.length,
    duration: totalDuration,
    year: first.year,
    genre: first.genre,
    songs: tracks,
  );
  return AlbumDetailBundle(album: album, info: const AlbumInfo());
}

Playlist? _offlinePlaylist(DownloadsState downloads, String playlistId) {
  OfflineContainerEntry? container;
  for (final c in downloads.containers) {
    if (c.type == 'playlist' && c.id == playlistId) {
      container = c;
      break;
    }
  }
  if (container == null) return null;
  final tracks = <Track>[
    for (final tid in container.trackIds)
      if (downloads.tracks[tid] != null) downloads.tracks[tid]!.track,
  ];
  final totalDuration = tracks.fold<int>(0, (sum, t) => sum + t.duration);
  return Playlist(
    id: playlistId,
    name: container.title,
    comment: container.subtitle,
    songCount: tracks.length,
    duration: totalDuration,
    coverArt: container.coverId,
    entries: tracks,
  );
}

@immutable
class AlbumDetailBundle {
  const AlbumDetailBundle({required this.album, required this.info});
  final Album album;
  final AlbumInfo info;
}

Map<String, dynamic> _albumInfoToJson(AlbumInfo info) => {
  if (info.notes.isNotEmpty) 'notes': info.notes,
  if (info.musicBrainzId.isNotEmpty) 'musicBrainzId': info.musicBrainzId,
  if (info.externalUrl.isNotEmpty) 'lastFmUrl': info.externalUrl,
  if (info.smallImageUrl.isNotEmpty) 'smallImageUrl': info.smallImageUrl,
  if (info.mediumImageUrl.isNotEmpty) 'mediumImageUrl': info.mediumImageUrl,
  if (info.largeImageUrl.isNotEmpty) 'largeImageUrl': info.largeImageUrl,
};

Map<String, dynamic> _artistInfoToJson(ArtistInfo info) => {
  if (info.biography.isNotEmpty) 'biography': info.biography,
  if (info.musicBrainzId.isNotEmpty) 'musicBrainzId': info.musicBrainzId,
  if (info.externalUrl.isNotEmpty) 'lastFmUrl': info.externalUrl,
  if (info.smallImageUrl.isNotEmpty) 'smallImageUrl': info.smallImageUrl,
  if (info.mediumImageUrl.isNotEmpty) 'mediumImageUrl': info.mediumImageUrl,
  if (info.largeImageUrl.isNotEmpty) 'largeImageUrl': info.largeImageUrl,
  if (info.similarArtists.isNotEmpty)
    'similarArtist': [for (final a in info.similarArtists) a.toJson()],
};

Map<String, dynamic> _encodeAlbumDetailBundle(AlbumDetailBundle b) => {
  'album': b.album.toJson(),
  'info': _albumInfoToJson(b.info),
};

AlbumDetailBundle? _decodeAlbumDetailBundle(Object? raw) {
  if (raw is! Map<String, dynamic>) return null;
  final albumRaw = raw['album'];
  if (albumRaw is! Map<String, dynamic>) return null;
  final infoRaw = raw['info'];
  return AlbumDetailBundle(
    album: Album.fromJson(albumRaw),
    info: infoRaw is Map<String, dynamic>
        ? AlbumInfo.fromJson(infoRaw)
        : const AlbumInfo(),
  );
}

Map<String, dynamic> _encodeArtistDetailBundle(ArtistDetailBundle b) => {
  'artist': b.artist.toJson(),
  'info': _artistInfoToJson(b.info),
  if (b.topSongs.isNotEmpty)
    'topSongs': [for (final t in b.topSongs) t.toJson()],
};

ArtistDetailBundle? _decodeArtistDetailBundle(Object? raw) {
  if (raw is! Map<String, dynamic>) return null;
  final artistRaw = raw['artist'];
  if (artistRaw is! Map<String, dynamic>) return null;
  final infoRaw = raw['info'];
  final topRaw = raw['topSongs'];
  return ArtistDetailBundle(
    artist: Artist.fromJson(artistRaw),
    info: infoRaw is Map<String, dynamic>
        ? ArtistInfo.fromJson(infoRaw)
        : const ArtistInfo(),
    topSongs: topRaw is List<dynamic>
        ? topRaw.whereType<Map<String, dynamic>>().map(Track.fromJson).toList()
        : const [],
  );
}

final albumDetailProvider = FutureProvider.family<AlbumDetailBundle, String>(
  (ref, albumId) async {
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    if (srv == null || client == null) {
      final offline = _offlineAlbumBundle(ref.read(downloadsProvider), albumId);
      if (offline != null) return offline;
      throw const SubsonicException(code: 0, message: 'No active server');
    }
    final cache = ref.read(serverCacheProvider);
    final key = 'album::$albumId';
    final cached = cache.get<AlbumDetailBundle>(srv.id, key);
    if (cached != null) return cached;

    final db = ref.read(appDatabaseProvider);
    final tracker = ref.read(_l2InvalidationTrackerProvider);
    final l2Key = 'album::${srv.id}::$albumId';
    AlbumDetailBundle? staleL2;
    try {
      final entry = await db.readUiCache(srv.id, l2Key);
      if (!ref.mounted) {
        throw const SubsonicException(code: 0, message: 'Disposed');
      }
      if (entry != null &&
          entry.payloadJson.isNotEmpty &&
          !tracker.isInvalidated(l2Key, entry.updatedAt)) {
        final decoded = _decodeAlbumDetailBundle(jsonDecode(entry.payloadJson));
        if (decoded != null) {
          final age = DateTime.now().difference(entry.updatedAt);
          if (age >= Duration.zero && age < ServerCache.detailTtl) {
            cache.set(srv.id, key, decoded, ttl: ServerCache.detailTtl);
            return decoded;
          }
          staleL2 = decoded;
        }
      }
    } catch (_) {
      // Ignore corrupt L2 cache rows or closed DB during teardown.
    }

    if (ref.read(isDeviceOfflineProvider)) {
      final offline = _offlineAlbumBundle(ref.read(downloadsProvider), albumId);
      if (offline != null) return offline;
      if (staleL2 != null) return staleL2;
    }

    try {
      final (album, info) = await (
        _withRetries(() => client.getAlbum(albumId)),
        client
            .getAlbumInfo2(albumId)
            .catchError(
              (_) => const AlbumInfo(),
              test: (e) => e is SubsonicException,
            ),
      ).wait;
      final bundle = AlbumDetailBundle(album: album, info: info);
      if (!ref.mounted) return bundle;
      cache.set(srv.id, key, bundle, ttl: ServerCache.detailTtl);
      try {
        final encoded = jsonEncode(_encodeAlbumDetailBundle(bundle));
        unawaited(
          db.writeUiCache(srv.id, l2Key, encoded).catchError((_) {}),
        );
      } catch (_) {}
      return bundle;
    } catch (_) {
      if (!ref.mounted) rethrow;
      final offline = _offlineAlbumBundle(ref.read(downloadsProvider), albumId);
      if (offline != null) return offline;
      if (staleL2 != null) return staleL2;
      rethrow;
    }
  },
);

@immutable
class ArtistDetailBundle {
  const ArtistDetailBundle({
    required this.artist,
    required this.info,
    required this.topSongs,
  });

  final Artist artist;
  final ArtistInfo info;
  final List<Track> topSongs;

  /// Chronological newest-first albums.
  List<Album> get albumsNewestFirst {
    final list = artist.albums.where((a) => !a.isSingleOrEp).toList()
      ..sort((a, b) => b.sortDateKey.compareTo(a.sortDateKey));
    return list;
  }

  /// Chronological newest-first singles & EPs.
  List<Album> get singlesAndEpsNewestFirst {
    final list = artist.albums.where((a) => a.isSingleOrEp).toList()
      ..sort((a, b) => b.sortDateKey.compareTo(a.sortDateKey));
    return list;
  }
}

final artistDetailProvider = FutureProvider.family<ArtistDetailBundle, String>(
  (ref, artistId) async {
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    if (srv == null || client == null) {
      throw const SubsonicException(code: 0, message: 'No active server');
    }
    final cache = ref.read(serverCacheProvider);
    final key = 'artist::$artistId';
    final cached = cache.get<ArtistDetailBundle>(srv.id, key);
    if (cached != null) return cached;

    final db = ref.read(appDatabaseProvider);
    final tracker = ref.read(_l2InvalidationTrackerProvider);
    final l2Key = 'artist::${srv.id}::$artistId';
    ArtistDetailBundle? staleL2;
    try {
      final entry = await db.readUiCache(srv.id, l2Key);
      if (!ref.mounted) {
        throw const SubsonicException(code: 0, message: 'Disposed');
      }
      if (entry != null &&
          entry.payloadJson.isNotEmpty &&
          !tracker.isInvalidated(l2Key, entry.updatedAt)) {
        final decoded = _decodeArtistDetailBundle(
          jsonDecode(entry.payloadJson),
        );
        if (decoded != null) {
          final age = DateTime.now().difference(entry.updatedAt);
          if (age >= Duration.zero && age < ServerCache.detailTtl) {
            cache.set(srv.id, key, decoded, ttl: ServerCache.detailTtl);
            return decoded;
          }
          staleL2 = decoded;
        }
      }
    } catch (_) {
      // Ignore corrupt L2 cache rows or closed DB during teardown.
    }

    if (ref.read(isDeviceOfflineProvider) && staleL2 != null) {
      return staleL2;
    }

    try {
      final (artist, info) = await (
        _withRetries(() => client.getArtist(artistId)),
        client
            .getArtistInfo2(artistId)
            .catchError(
              (_) => const ArtistInfo(),
              test: (e) => e is SubsonicException,
            ),
      ).wait;
      var top = <Track>[];
      try {
        top = await client.getTopSongs(artist.name, count: 1000);
      } on SubsonicException {
        // Optional top tracks endpoint.
      }
      final bundle = ArtistDetailBundle(
        artist: artist,
        info: info,
        topSongs: top,
      );
      if (!ref.mounted) return bundle;
      cache.set(srv.id, key, bundle, ttl: ServerCache.detailTtl);
      try {
        final encoded = jsonEncode(_encodeArtistDetailBundle(bundle));
        unawaited(
          db.writeUiCache(srv.id, l2Key, encoded).catchError((_) {}),
        );
      } catch (_) {}
      return bundle;
    } catch (_) {
      if (staleL2 != null) return staleL2;
      rethrow;
    }
  },
);

/// Resolves all tracks for an artist, combining [bundle.topSongs] with tracks
/// from [bundle.artist.albums] when [bundle.topSongs] does not already cover
/// the artist's full discography (e.g. third-party servers capping
/// `getTopSongs`, or popularity endpoints matching only a subset of tracks).
///
/// Fast path: when [bundle.topSongs] already has at least as many tracks as
/// the sum of song counts across [bundle.artist.albums], returns
/// [bundle.topSongs] immediately with zero extra network requests.
Future<List<Track>> resolveArtistAllTracks(
  WidgetRef ref,
  ArtistDetailBundle bundle,
) async {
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
        final detail = await ref.read(albumDetailProvider(album.id).future);
        return detail.album.songs;
      } catch (_) {
        return const <Track>[];
      }
    }),
  );

  final seen = <String>{};
  final merged = <Track>[];
  for (final track in topSongs) {
    if (seen.add(track.id)) {
      merged.add(track);
    }
  }
  for (final albumTracks in fetched) {
    for (final track in albumTracks) {
      if (seen.add(track.id)) {
        merged.add(track);
      }
    }
  }
  return merged;
}

final playlistDetailProvider = FutureProvider.family<Playlist, String>(
  (ref, playlistId) async {
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    if (srv == null || client == null) {
      final offline = _offlinePlaylist(ref.read(downloadsProvider), playlistId);
      if (offline != null) return offline;
      throw const SubsonicException(code: 0, message: 'No active server');
    }
    final cache = ref.read(serverCacheProvider);
    final key = 'playlist::$playlistId';
    final cached = cache.get<Playlist>(srv.id, key);
    if (cached != null) return cached;

    final db = ref.read(appDatabaseProvider);
    final tracker = ref.read(_l2InvalidationTrackerProvider);
    final l2Key = 'playlist::${srv.id}::$playlistId';
    Playlist? staleL2;
    try {
      final entry = await db.readUiCache(srv.id, l2Key);
      if (!ref.mounted) {
        throw const SubsonicException(code: 0, message: 'Disposed');
      }
      if (entry != null &&
          entry.payloadJson.isNotEmpty &&
          !tracker.isInvalidated(l2Key, entry.updatedAt)) {
        final raw = jsonDecode(entry.payloadJson);
        if (raw is Map<String, dynamic>) {
          final decoded = Playlist.fromJson(raw);
          final age = DateTime.now().difference(entry.updatedAt);
          if (age >= Duration.zero && age < ServerCache.playlistTtl) {
            cache.set(srv.id, key, decoded, ttl: ServerCache.playlistTtl);
            return decoded;
          }
          staleL2 = decoded;
        }
      }
    } catch (_) {
      // Ignore corrupt L2 cache rows or closed DB during teardown.
    }

    if (ref.read(isDeviceOfflineProvider)) {
      final offline = _offlinePlaylist(ref.read(downloadsProvider), playlistId);
      if (offline != null) return offline;
      if (staleL2 != null) return staleL2;
    }

    try {
      final pl = await _withRetries(() => client.getPlaylist(playlistId));
      if (!ref.mounted) return pl;
      cache.set(srv.id, key, pl, ttl: ServerCache.playlistTtl);
      try {
        final encoded = jsonEncode(pl.toJson());
        unawaited(
          db.writeUiCache(srv.id, l2Key, encoded).catchError((_) {}),
        );
      } catch (_) {}
      return pl;
    } catch (_) {
      if (!ref.mounted) rethrow;
      final offline = _offlinePlaylist(ref.read(downloadsProvider), playlistId);
      if (offline != null) return offline;
      if (staleL2 != null) return staleL2;
      rethrow;
    }
  },
);

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;
}

final searchResultsProvider = FutureProvider<SearchResult>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  final query = ref.watch(searchQueryProvider).trim();
  final musicFolderId = ref.watch(selectedMusicFolderIdProvider);
  if (srv == null || client == null || query.isEmpty) {
    return const SearchResult();
  }
  final cache = ref.read(serverCacheProvider);
  final folderSuffix = musicFolderId == null ? '' : '::folder::$musicFolderId';
  final cacheKey = 'search3::${srv.id}::$query$folderSuffix';
  final cached = cache.get<SearchResult>(srv.id, cacheKey);
  if (cached != null) return cached;
  final result = await _withRetries(
    () => client.search3(query, musicFolderId: musicFolderId),
  );
  if (!ref.mounted) return result;
  cache.set(srv.id, cacheKey, result, ttl: ServerCache.searchTtl);
  return result;
});

/// Classifies OS connectivity interfaces into offline, metered cellular, or
/// unmetered Wi-Fi/Ethernet.
///
/// `ConnectivityResult.none` (or an empty result list) is tracked explicitly as
/// [NetworkCondition.offline] rather than falling back to Wi-Fi.
/// VPN interfaces often tunnel over mobile data (e.g. Tailscale/WireGuard on
/// LTE/5G), so `vpn` alone does not count as unmetered when `wifi`/`ethernet`
/// is absent.
NetworkCondition classifyConnectivityResults(List<ConnectivityResult> results) {
  if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
    return NetworkCondition.offline;
  }
  final hasUnmetered =
      results.contains(ConnectivityResult.wifi) ||
      results.contains(ConnectivityResult.ethernet);
  if (!hasUnmetered && results.contains(ConnectivityResult.mobile)) {
    return NetworkCondition.cellular;
  }
  return NetworkCondition.wifi;
}

/// True when manual Offline Mode is enabled OR the OS reports no active
/// network interface (`ConnectivityResult.none`), except when the active
/// profile is Local Folders mode (which is always available offline).
final isDeviceOfflineProvider = Provider<bool>((ref) {
  final isLocal = ref.watch(
    activeServerProvider.select((s) => s?.isLocal ?? false),
  );
  if (isLocal) return false;
  return ref.watch(
    settingsProvider.select(
      (s) => s.offlineMode || s.networkCondition == NetworkCondition.offline,
    ),
  );
});

/// Broadcast bus that debounces `offline -> online` connectivity transitions
/// (combining [isDeviceOfflineProvider] and active server reachability) and
/// notifies mounted [StaleWhileRevalidateNotifier] instances to silently
/// revalidate stale or errored data in the background.
final swrReconnectBusProvider = Provider<SwrReconnectBus>((ref) {
  bool readOffline() =>
      ref.read(isDeviceOfflineProvider) ||
      !ref.read(serversProvider).reachable;

  final bus = SwrReconnectBus(initialOffline: readOffline());

  ref.listen<bool>(isDeviceOfflineProvider, (_, _) {
    bus.updateConnectivity(isOffline: readOffline());
  });
  ref.listen<bool>(serversProvider.select((s) => s.reachable), (_, _) {
    bus.updateConnectivity(isOffline: readOffline());
  });

  ref.onDispose(bus.dispose);
  return bus;
});

/// Platform audio engine provider; overridden with `FakePlayerService` in tests.
final playerServiceProvider = Provider<PlayerService>((ref) {
  final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  final initialLocaleCode = _effectiveAppLocaleCode(
    ref.read(settingsProvider).appLocale,
  );
  final service = isMobile
      ? MobileAudioPlayerService(
          getActiveServer: () => ref.read(activeServerProvider),
          localeCode: initialLocaleCode,
        )
      : MediaKitPlayerService(
          getActiveServer: () => ref.read(activeServerProvider),
        );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

final networkMonitorProvider = Provider<void>((ref) {
  if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return;
  final connectivity = Connectivity();

  void apply(List<ConnectivityResult> results) {
    if (!ref.mounted) return;
    final next = classifyConnectivityResults(results);
    final prev = ref.read(settingsProvider).networkCondition;
    if (prev != next) {
      ref.read(serverUrlResolverProvider).invalidateAll();
      unawaited(ref.read(settingsProvider.notifier).setNetworkCondition(next));
      if (next != NetworkCondition.offline &&
          !ref.read(settingsProvider).offlineMode) {
        unawaited(
          ref
              .read(serversProvider.notifier)
              .refreshActiveStatus()
              .then((_) {
                if (!ref.mounted) return;
                ref
                    .read(sharedSessionControllerProvider)
                    .ensureConnected(forceReconnect: true);
              })
              .catchError((_) {}),
        );
      }
    }
    if (next == NetworkCondition.wifi) {
      final dm = ref.read(downloadManagerProvider);
      if (dm.state.waitingForWifi) {
        unawaited(dm.resumeIfNetworkAllows());
      }
      final s = ref.read(settingsProvider);
      if (s.autoSyncDownloads && !s.offlineMode) {
        unawaited(dm.syncAllDownloadedCollections());
      }
    } else if (next == NetworkCondition.cellular) {
      final dm = ref.read(downloadManagerProvider);
      final settings = ref.read(settingsProvider);
      if (!settings.loaded || settings.wifiOnlyDownloads) {
        unawaited(dm.enforceWifiOnlyIfNeeded());
      } else if (dm.state.waitingForWifi) {
        unawaited(dm.resumeIfNetworkAllows());
      }
    }
  }

  unawaited(
    connectivity.checkConnectivity().then(apply, onError: (_) {}),
  );
  // ignore: cancel_subscriptions - cancelled cleanly in ref.onDispose
  final sub = connectivity.onConnectivityChanged.listen(
    apply,
    onError: (_) {},
  );
  ref.onDispose(() {
    unawaited(sub.cancel());
  });
});

/// Attaches Kikite's Android Auto browse/search delegate (Android) and Apple
/// CarPlay + Siri media controller (iOS) on mobile platforms.
final automotiveCoordinatorProvider = Provider<void>((ref) {
  if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return;
  if (!Platform.isAndroid && !Platform.isIOS) return;

  final logger = ref.read(appLoggerProvider);

  Future<void> playTracks(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
  }) async {
    if (!ref.mounted || tracks.isEmpty) return;
    final ctrl = ref.read(playbackControllerProvider);
    await ctrl.playTracks(tracks, startIndex: startIndex, shuffle: shuffle);
  }

  bool isOfflineNow() =>
      !ref.mounted ||
      ref.read(isDeviceOfflineProvider) ||
      !ref.read(serversProvider).reachable ||
      ref.read(subsonicClientProvider) == null;

  Future<void> toggleFavoriteById(String trackId) async {
    if (!ref.mounted || trackId.isEmpty) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final ctrl = ref.read(playbackControllerProvider);
    final starredData = ref.read(starredProvider).asData?.value;
    final current = ctrl.state.currentTrack;
    final wasStarred = current?.id == trackId
        ? current!.starred.isNotEmpty
        : (starredData?.songs.any((t) => t.id == trackId) ?? false);
    final next = !wasStarred;
    ctrl.updateTrackStarred(trackId, next);
    try {
      if (wasStarred) {
        await client.unstar(id: trackId);
      } else {
        await client.star(id: trackId);
      }
      if (!ref.mounted) return;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        final cache = ref.read(serverCacheProvider);
        cache.invalidate(srv.id, 'starred');
        cache.invalidate(srv.id, 'libraryOverview');
      }
      unawaited(ref.read(starredProvider.notifier).revalidate());
      unawaited(ref.read(libraryOverviewProvider.notifier).revalidate());
    } catch (e) {
      ctrl.updateTrackStarred(trackId, wasStarred);
      logger.warn('[automotive] Failed to toggle favorite for $trackId: $e');
    }
  }

  Future<void> startSimilarMixById(String trackId) async {
    if (!ref.mounted || trackId.isEmpty) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      final similar = await client.getSimilarSongs2(trackId, count: 25);
      if (similar.isNotEmpty) {
        await playTracks(similar);
      }
    } catch (e) {
      logger.warn('[automotive] Failed to start similar mix for $trackId: $e');
    }
  }

  if (Platform.isAndroid) {
    final delegate = AndroidAutoBrowseDelegate(
      getClient: () => ref.mounted ? ref.read(subsonicClientProvider) : null,
      getServer: () => ref.mounted ? ref.read(activeServerProvider) : null,
      getDownloads: () =>
          ref.mounted ? ref.read(downloadManagerProvider) : null,
      playTracks: playTracks,
      isOffline: isOfflineNow,
      onToggleFavorite: toggleFavoriteById,
      onStartMix: startSimilarMixById,
      getCurrentTrackId: () => ref.mounted
          ? ref.read(playbackControllerProvider).state.currentTrack?.id
          : null,
      getCurrentTrack: () => ref.mounted
          ? ref.read(playbackControllerProvider).state.currentTrack
          : null,
      localeCodeProvider: () => ref.mounted
          ? _effectiveAppLocaleCode(ref.read(settingsProvider).appLocale)
          : null,
      logger: logger,
    );
    MobileAudioPlayerService.attachSharedBrowseDelegate(delegate);
    ref.onDispose(() {
      MobileAudioPlayerService.attachSharedBrowseDelegate(null);
    });
  } else if (Platform.isIOS) {
    final ctrl = ref.read(playbackControllerProvider);
    final carplay = CarPlayService(
      getClient: () => ref.mounted ? ref.read(subsonicClientProvider) : null,
      getServer: () => ref.mounted ? ref.read(activeServerProvider) : null,
      getDownloads: () =>
          ref.mounted ? ref.read(downloadManagerProvider) : null,
      playTracks: playTracks,
      onToggleFavorite: (track) => toggleFavoriteById(track.id),
      onToggleShuffle: () async {
        if (!ref.mounted) return;
        await ref.read(playbackControllerProvider).toggleShuffle();
      },
      onStartSimilarMix: (track) => startSimilarMixById(track.id),
      isOffline: isOfflineNow,
      playbackStateStream: ctrl.stream,
      localeCodeProvider: () => ref.mounted
          ? _effectiveAppLocaleCode(ref.read(settingsProvider).appLocale)
          : null,
      logger: logger,
    );
    carplay.init();
    ref.listen<String?>(settingsProvider.select((s) => s.appLocale), (_, next) {
      carplay.setLocaleCode(_effectiveAppLocaleCode(next));
    });
    ref.listen<ServerConfig?>(activeServerProvider, (_, _) {
      unawaited(carplay.refreshRootTemplate());
    });
    ref.listen<bool>(isDeviceOfflineProvider, (_, _) {
      unawaited(carplay.refreshRootTemplate());
    });
    ref.listen<bool>(serversProvider.select((s) => s.reachable), (_, _) {
      unawaited(carplay.refreshRootTemplate());
    });
    ref.onDispose(carplay.dispose);
  }
});

final downloadManagerProvider = Provider<DownloadManager>((ref) {
  var disposed = false;
  final initialSettings = ref.read(settingsProvider);
  final manager = DownloadManager(
    db: ref.read(appDatabaseProvider),
    getServer: () => ref.read(activeServerProvider),
    getClient: () => ref.read(subsonicClientProvider),
    createHttpClient: () {
      final srv = ref.read(activeServerProvider);
      return srv != null ? createServerHttpClient(srv) : http.Client();
    },
    getQualityPreset: () {
      final s = ref.read(settingsProvider);
      if (s.downloadServerTranscodeProfile != null) {
        return AudioQualityPreset.max;
      }
      if (s.downloadFormat != DownloadFormatPreset.sameAsStreaming) {
        return AudioQualityPreset.max;
      }
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        return s.mobileAudioQuality;
      }
      return s.audioQuality;
    },
    getServerTranscodeProfile: () {
      final s = ref.read(settingsProvider);
      if (s.downloadServerTranscodeProfile != null) {
        return s.downloadServerTranscodeProfile;
      }
      if (s.downloadFormat == DownloadFormatPreset.original) {
        return null;
      }
      if (s.downloadFormat != DownloadFormatPreset.sameAsStreaming) {
        return s.downloadFormat.toTranscodeProfile();
      }
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        return s.mobileServerTranscodeProfile;
      }
      return s.serverTranscodeProfile;
    },
    getMobileServerTranscodeProfile: () {
      final s = ref.read(settingsProvider);
      if (s.downloadServerTranscodeProfile != null ||
          s.downloadFormat != DownloadFormatPreset.sameAsStreaming) {
        return null;
      }
      return s.mobileServerTranscodeProfile;
    },
    getCapMb: () {
      final s = ref.read(settingsProvider);
      return s.offlineMaxStorageBytes > 0 ? 0 : s.downloadCapMb;
    },
    maxStorageBytes: initialSettings.offlineMaxStorageBytes,
    wifiOnlyDownloads:
        initialSettings.loaded ? initialSettings.wifiOnlyDownloads : true,
    autoDownloadStarred: initialSettings.autoDownloadStarred,
    resolveRootDir: () async {
      final customUri =
          ref.read(settingsProvider).downloadsCustomRootUri?.trim() ?? '';
      if (customUri.isNotEmpty) {
        if (!kIsWeb && Platform.isIOS) {
          final resolved = await DownloadFolderService.resolveSavedFolder(
            customUri,
          );
          if (resolved != null && resolved.uri.isNotEmpty) {
            return resolved.uri;
          }
        }
        return customUri;
      }
      return DownloadStorage.resolveDownloadsRoot();
    },
    isOnWifi: () async {
      if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) {
        return true;
      }
      try {
        final results = await Connectivity().checkConnectivity();
        return classifyConnectivityResults(results) == NetworkCondition.wifi;
      } catch (_) {
        return true;
      }
    },
    getCachedLyrics: (serverId, trackId) {
      final s = ref.read(settingsProvider);
      final srv = ref.read(activeServerProvider);
      final useStructured =
          s.extSongLyrics &&
          (srv?.extensionEnabledFor('songLyrics', fallbackWhenEmpty: true) ??
              true);
      final useEnhanced =
          useStructured &&
          s.extSongLyricsV2 &&
          (srv?.supportsExtension('songLyrics', minVersion: 2) ?? false);
      return ref
          .read(serverCacheProvider)
          .get<List<StructuredLyrics>>(
            serverId,
            lyricsCacheKey(
              trackId,
              structured: useStructured,
              enhanced: useEnhanced,
            ),
          );
    },
    getUseSongLyricsV2: () => ref.read(settingsProvider).extSongLyricsV2,
    logger: ref.read(appLoggerProvider),
  );
  final settingsNotifier = ref.read(settingsProvider.notifier);
  void syncDownloadPolicy(SettingsState s) {
    if (disposed) return;
    unawaited(
      manager.updatePolicy(
        maxStorageBytes: s.offlineMaxStorageBytes,
        wifiOnlyDownloads: s.wifiOnlyDownloads,
        autoDownloadStarred: s.autoDownloadStarred,
      ),
    );
  }

  final serversNotifier = ref.read(serversProvider.notifier);
  settingsNotifier.registerDownloadSettingsSync(syncDownloadPolicy);
  serversNotifier.registerServerDownloadsCleanup(
    manager.removeAllDownloadsForServer,
  );
  ref.listen<ServerConfig?>(
    activeServerProvider,
    (_, nextSrv) => unawaited(manager.bindServer(nextSrv)),
  );
  Future.microtask(() {
    if (!disposed) {
      unawaited(manager.bindServer(ref.read(activeServerProvider)));
    }
  });
  ref.onDispose(() {
    disposed = true;
    settingsNotifier.registerDownloadSettingsSync(null);
    serversNotifier.registerServerDownloadsCleanup(null);
    unawaited(manager.dispose());
  });
  return manager;
});

class DownloadsNotifier extends Notifier<DownloadsState> {
  @override
  DownloadsState build() {
    final manager = ref.watch(downloadManagerProvider);
    final sub = manager.stream.listen((next) {
      state = next;
    });
    ref.onDispose(() => unawaited(sub.cancel()));
    return manager.state;
  }
}

final downloadsProvider = NotifierProvider<DownloadsNotifier, DownloadsState>(
  DownloadsNotifier.new,
);

final castBridgeProvider = Provider<CastBridge>(
  (_) => createPlatformCastBridge(),
);

final castControllerProvider = Provider<CastController>((ref) {
  final bridge = ref.watch(castBridgeProvider);
  final logger = ref.read(appLoggerProvider);
  final ctrl = CastController(
    bridge: bridge,
    logger: logger,
  );
  if (bridge.isSupported) {
    unawaited(
      bridge.initialize().catchError((Object e) {
        logger.warn('[cast] Eager initialization failed: $e');
      }),
    );
  }
  ref.onDispose(() {
    unawaited(ctrl.dispose());
  });
  return ctrl;
});

class CastNotifier extends Notifier<CastState> {
  @override
  CastState build() {
    final ctrl = ref.watch(castControllerProvider);
    final sub = ctrl.stream.listen((next) {
      state = next;
    });
    ref.onDispose(() => unawaited(sub.cancel()));
    return ctrl.state;
  }
}

final castProvider = NotifierProvider<CastNotifier, CastState>(
  CastNotifier.new,
);

/// Active unauthenticated share session used by guest playback & lyrics.
@immutable
class PublicShareSession {
  const PublicShareSession({
    required this.shareId,
    required this.baseUrl,
    this.password = '',
    this.trackIds = const {},
  });

  final String shareId;
  final String baseUrl;
  final String password;
  final Set<String> trackIds;
}

class PublicShareSessionNotifier extends Notifier<PublicShareSession?> {
  @override
  PublicShareSession? build() => null;

  void setSession(PublicShareSession? session) {
    state = session;
  }

  void clearSessionIfMatches(String shareId) {
    if (state?.shareId == shareId) {
      state = null;
    }
  }
}

/// Returns true when [trackId] belongs to [share] and should stream/resolve via
/// that share's unauthenticated endpoints instead of [srv].
bool usesPublicShareFor(
  ServerConfig? srv,
  PublicShareSession? share,
  String trackId,
) {
  if (share == null || trackId.isEmpty || !share.trackIds.contains(trackId)) {
    return false;
  }
  if (srv == null) return true;
  return normalizeServerUrl(srv.baseUrl) != normalizeServerUrl(share.baseUrl);
}

final publicShareSessionProvider =
    NotifierProvider<PublicShareSessionNotifier, PublicShareSession?>(
      PublicShareSessionNotifier.new,
    );

void _precacheLocalCoverInImageCache(String localFilePath) {
  if (kIsWeb || localFilePath.isEmpty) return;
  if (Platform.environment.containsKey('FLUTTER_TEST')) return;
  try {
    // Guard against uninitialized Flutter binding in pure Dart contexts.
    PaintingBinding.instance;
  } catch (_) {
    return;
  }
  final file = File(localFilePath);
  for (final bucket in const [128, 640]) {
    try {
      final provider = ResizeImage(
        FileImage(file),
        width: bucket,
        height: bucket,
      );
      final stream = provider.resolve(ImageConfiguration.empty);
      late ImageStreamListener listener;
      listener = ImageStreamListener(
        (_, _) => stream.removeListener(listener),
        onError: (_, _) => stream.removeListener(listener),
      );
      stream.addListener(listener);
    } catch (_) {}
  }
}

void _precacheNetworkCoverInImageCache(Uri uri) {
  try {
    PaintingBinding.instance;
    final provider = NetworkImage(uri.toString());
    final stream = provider.resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (_, _) => stream.removeListener(listener),
      onError: (_, _) => stream.removeListener(listener),
    );
    stream.addListener(listener);
  } catch (_) {}
}

final Provider<PlaybackController> playbackControllerProvider =
    Provider<PlaybackController>((ref) {
  final player = ref.watch(playerServiceProvider);
  final cast = ref.watch(castControllerProvider);
  AudioStreamCache? boundAudioStreamCache;
  final ctrl = PlaybackController(
    player: player,
    getServer: () => ref.read(activeServerProvider),
    getClient: () => ref.read(subsonicClientProvider),
    getQualityPreset: () => ref.read(settingsProvider).audioQuality,
    getMobileQualityPreset: () => ref.read(settingsProvider).mobileAudioQuality,
    getServerTranscodeProfile: () =>
        ref.read(settingsProvider).serverTranscodeProfile,
    getMobileServerTranscodeProfile: () =>
        ref.read(settingsProvider).mobileServerTranscodeProfile,
    getReplayGainMode: () => ref.read(settingsProvider).replayGainMode,
    getReplayGainPreAmpDb: () => ref.read(settingsProvider).replayGainPreAmpDb,
    getGaplessEnabled: () => ref.read(settingsProvider).gaplessEnabled,
    getAdaptiveQuality: () => ref.read(settingsProvider).adaptiveQuality,
    getNetworkCondition: () => ref.read(settingsProvider).networkCondition,
    getAutoExtendEnabled: () => ref.read(settingsProvider).autoExtendEnabled,
    getSonicSimilarityEnabled: () =>
        ref.read(settingsProvider).extSonicSimilarity,
    getIndexBasedQueueEnabled: () =>
        ref.read(settingsProvider).extIndexBasedQueue,
    getPlaybackReportEnabled: () => ref.read(settingsProvider).extPlaybackReport,
    getTranscodeOffsetEnabled: () =>
        ref.read(settingsProvider).extTranscodeOffset,
    getLocalAudioPath: (trackId) =>
        ref.read(downloadManagerProvider).state.localAudioPath(trackId) ??
        ref.read(localLibraryIndexProvider).localAudioPath(trackId),
    getLocalTrackMetadata: (trackId) =>
        ref.read(downloadManagerProvider).state.localTrackMetadata(trackId) ??
        ref.read(localLibraryIndexProvider).localTrackMetadata(trackId),
    getLocalCoverPath: (track) {
      final dl = ref.read(downloadManagerProvider).state;
      final localIdx = ref.read(localLibraryIndexProvider);
      if (track.coverArt.isNotEmpty) {
        final byCover =
            dl.localCoverPathFor(track.coverArt) ??
            localIdx.localCoverPathFor(track.coverArt);
        if (byCover != null) return byCover;
      }
      if (track.albumId.isNotEmpty) {
        final byAlbum =
            dl.localCoverPathFor('al-${track.albumId}') ??
            localIdx.localCoverPathFor('al-${track.albumId}');
        if (byAlbum != null) return byAlbum;
      }
      return dl.localCoverPathFor(track.id) ??
          localIdx.localCoverPathFor(track.id);
    },
    prefetchCoverArt: (uri, sizeBucket) async {
      if (kIsWeb) {
        _precacheNetworkCoverInImageCache(uri);
        return;
      }
      final path = await ref
          .read(coverDiskCacheProvider)
          .getOrFetch(uri, sizeBucket);
      if (path != null) {
        _precacheLocalCoverInImageCache(path);
      }
    },
    precacheCoverImage: (localPath) async =>
        _precacheLocalCoverInImageCache(localPath),
    getCachedAudioPath: (serverId, trackId, format, maxBitRate) {
      final cache = ref.read(audioStreamCacheProvider);
      if (!cache.hasCachedEntries) return null;
      return cache.getCachedPathSync(
        AudioStreamCache.computeCacheKey(
          serverId: serverId,
          trackId: trackId,
          format: format,
          maxBitRate: maxBitRate,
        ),
      );
    },
    prefetchAudioStream:
        (serverId, trackId, format, maxBitRate, uri, fileExtension) =>
            ref.read(audioStreamCacheProvider).prefetch(
              AudioStreamCache.computeCacheKey(
                serverId: serverId,
                trackId: trackId,
                format: format,
                maxBitRate: maxBitRate,
              ),
              uri,
              fileExtension: fileExtension,
            ),
    setProtectedAudioCacheKeys: (keys) {
      if (ref.mounted) {
        boundAudioStreamCache = ref.read(audioStreamCacheProvider);
      }
      boundAudioStreamCache?.setProtectedKeys(keys);
    },
    prefetchLyrics: (track) async {
      final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
      if (isTest) return;
      await ref.read(trackLyricsProvider(track.id).future);
    },
    onLocalTrackPlayed: (trackId) =>
        unawaited(ref.read(downloadManagerProvider).touchPlayed(trackId)),
    getPublicStreamUrl: (track) {
      final srv = ref.read(activeServerProvider);
      final share = ref.read(publicShareSessionProvider);
      if (!usesPublicShareFor(srv, share, track.id)) return null;
      return buildPublicShareStreamUri(
        share!.baseUrl,
        share.shareId,
        track.id,
        password: share.password,
      )?.toString();
    },
    castController: cast,
    loadLocalQueueJson: () =>
        ref.read(appDatabaseProvider).getSetting('playback.localQueue'),
    saveLocalQueueJson: (json) =>
        ref.read(appDatabaseProvider).setSetting('playback.localQueue', json),
    clearLocalQueueJson: () =>
        ref.read(appDatabaseProvider).deleteSetting('playback.localQueue'),
    isOffline: () =>
        ref.read(isDeviceOfflineProvider) ||
        !ref.read(serversProvider).reachable,
    enqueuePendingScrobble: ({
      required String serverId,
      required String trackId,
      required int timestampMs,
      required bool submission,
    }) => ref.read(appDatabaseProvider).enqueuePendingScrobble(
          serverId: serverId,
          trackId: trackId,
          timestampMs: timestampMs,
          submission: submission,
        ),
    loadPendingScrobbles: (serverId) async {
      final rows = await ref
          .read(appDatabaseProvider)
          .getPendingScrobbles(serverId: serverId);
      return [
        for (final row in rows)
          PendingScrobbleEntry(
            id: row.id,
            serverId: row.serverId,
            trackId: row.trackId,
            timestampMs: row.timestampMs,
            submission: row.submission,
          ),
      ];
    },
    deletePendingScrobble: (id) =>
        ref.read(appDatabaseProvider).deletePendingScrobble(id),
    logger: ref.read(appLoggerProvider),
  );
  final initialSettings = ref.read(settingsProvider);
  final settingsNotifier = ref.read(settingsProvider.notifier);
  void onVolumeLoaded(double vol) => unawaited(ctrl.setVolume(vol));
  void onPlaybackSettingsLoaded(SettingsState s) {
    unawaited(ctrl.setAudioDevice(s.audioDeviceId));
    unawaited(ctrl.setEqualizer(s.equalizerConfig));
    unawaited(ctrl.setDspConfig(s.audioDspConfig));
    unawaited(ctrl.setCrossfadeSeconds(s.crossfadeSeconds));
  }

  settingsNotifier.registerPlaybackSettingsSync(onPlaybackSettingsLoaded);
  if (initialSettings.loaded) {
    unawaited(ctrl.setVolume(initialSettings.volume));
    onPlaybackSettingsLoaded(initialSettings);
  } else {
    settingsNotifier.registerVolumeSync(onVolumeLoaded);
  }
  final apiActivityCallbacks = ref.read(_apiActivityCallbacksProvider);
  void onApiActivity() {
    unawaited(ctrl.notifyApiActivity());
  }
  apiActivityCallbacks.add(onApiActivity);
  Future<void>.microtask(() {
    if (!ref.mounted) return;
    if (ref.read(activeServerProvider) != null) {
      unawaited(ctrl.flushPendingScrobbles());
    }
  });
  ref.onDispose(() {
    apiActivityCallbacks.remove(onApiActivity);
    settingsNotifier.registerVolumeSync(null);
    settingsNotifier.registerPlaybackSettingsSync(null);
    unawaited(ctrl.dispose());
  });
  return ctrl;
});

final Provider<SharedSessionController> sharedSessionControllerProvider =
    Provider<SharedSessionController>((ref) {
  final playback = ref.watch(playbackControllerProvider);
  final initialSettings = ref.read(settingsProvider);
  final initialDeviceId = initialSettings.sessionDeviceId.isNotEmpty
      ? initialSettings.sessionDeviceId
      : generateSessionDeviceId();
  final initialDeviceName = initialSettings.sessionDeviceName.isNotEmpty
      ? initialSettings.sessionDeviceName
      : defaultSessionDeviceName();

  final ctrl = SharedSessionController(
    getServer: () => ref.read(activeServerProvider),
    getClient: () => ref.read(subsonicClientProvider),
    isOnline: () {
      if (ref.read(isDeviceOfflineProvider)) return false;
      return ref.read(serversProvider).reachable;
    },
    isDeviceOffline: () => ref.read(isDeviceOfflineProvider),
    getAudioOutputs: () => toSessionAudioOutputs(playback.audioDevices),
    getActiveOutputId: () => playback.selectedAudioDeviceId,
    getVolume: () => playback.localVolume,
    deviceId: initialDeviceId,
    deviceName: initialDeviceName,
    l10nProvider: () => _resolveAppL10n(ref.read(settingsProvider).appLocale),
    logger: ref.read(appLoggerProvider),
  );

  playback.attachSharedSession(ctrl);
  ctrl.syncServer(ref.read(activeServerProvider));
  unawaited(playback.ensureAutoSessionForLocalPlayback());

  ref.listen<ServerConfig?>(activeServerProvider, (_, next) {
    ctrl.syncServer(next);
  });

  ref.listen<bool>(serversProvider.select((s) => s.reachable), (prev, next) {
    if (prev == false && next) {
      ctrl.ensureConnected(forceReconnect: true);
    }
  });

  ref.listen<SettingsState>(settingsProvider, (prev, next) {
    if (prev?.sessionDeviceId != next.sessionDeviceId ||
        prev?.sessionDeviceName != next.sessionDeviceName) {
      ctrl.updateDeviceIdentity(
        deviceId: next.sessionDeviceId,
        deviceName: next.sessionDeviceName,
      );
    }
  });

  final audioDevicesSub = playback.audioDevicesStream.listen((_) {
    if (ctrl.state.isInSession) {
      unawaited(ctrl.sendHeartbeat());
    }
  });

  final guestCredsSub = ctrl.stream.listen((next) {
    ref.read(guestSessionCredentialsProvider.notifier).set(next.guestCredentials);
  });

  ref.onDispose(() {
    unawaited(audioDevicesSub.cancel());
    unawaited(guestCredsSub.cancel());
    playback.attachSharedSession(null);
    ctrl.dispose();
  });

  return ctrl;
});

class GuestSessionCredentialsNotifier extends Notifier<GuestSessionCredentials?> {
  @override
  GuestSessionCredentials? build() => null;

  void set(GuestSessionCredentials? creds) {
    if (state != creds) {
      state = creds;
    }
  }
}

/// Lightweight credentials mirror updated by [sharedSessionControllerProvider]
/// so providers like [trackLyricsProvider] do not eagerly instantiate
/// [MediaKitPlayerService] when no guest session is active.
final guestSessionCredentialsProvider =
    NotifierProvider<GuestSessionCredentialsNotifier, GuestSessionCredentials?>(
      GuestSessionCredentialsNotifier.new,
    );

class SharedSessionNotifier extends Notifier<SharedSessionState> {
  @override
  SharedSessionState build() {
    final ctrl = ref.watch(sharedSessionControllerProvider);
    final sub = ctrl.stream.listen((next) {
      state = next;
    });
    ref.onDispose(() => unawaited(sub.cancel()));
    return ctrl.state;
  }
}

final sharedSessionProvider =
    NotifierProvider<SharedSessionNotifier, SharedSessionState>(
      SharedSessionNotifier.new,
    );

String lyricsCacheKey(
  String trackId, {
  required bool structured,
  required bool enhanced,
}) => 'lyrics::$trackId::$structured::$enhanced';

String lyricsL2CacheKey(
  String serverId,
  String trackId, {
  required bool structured,
  required bool enhanced,
}) =>
    'lyrics::$serverId::$trackId::s=${structured ? 1 : 0}::e=${enhanced ? 1 : 0}';

/// Structured lyrics (v2 enhanced when supported & enabled) cached per `(server, trackId, mode)`
/// with offline downloaded-track and public-share fallbacks.
final trackLyricsProvider =
    FutureProvider.family<List<StructuredLyrics>, String>((ref, trackId) async {
  if (trackId.isEmpty) return const [];
  final srv = ref.watch(activeServerProvider);
  final share = ref.watch(publicShareSessionProvider);
  final guestCreds = ref.watch(guestSessionCredentialsProvider);
  final lyricsFlags = ref.watch(
    settingsProvider.select((s) => (s.extSongLyrics, s.extSongLyricsV2)),
  );
  final offlineInfo = ref.watch(
    downloadsProvider.select((d) {
      final entry =
          srv != null && d.serverId == srv.id ? d.tracks[trackId] : null;
      return (hasTrack: entry != null, lyricsJson: entry?.lyricsJson);
    }),
  );
  final offlineLyrics = OfflineTrackEntry.decodeLyricsJson(
    offlineInfo.lyricsJson,
  );

  final logger = ref.read(appLoggerProvider);
  if (guestCreds != null) {
    final guestScope = 'guest::${guestCreds.sessionId}';
    final cache = ref.read(serverCacheProvider);
    final key = lyricsCacheKey(
      trackId,
      structured: true,
      enhanced: lyricsFlags.$2,
    );
    final cached = cache.get<List<StructuredLyrics>>(guestScope, key);
    if (cached != null) return cached;
    try {
      final res = await ref
          .read(sharedSessionControllerProvider)
          .fetchGuestLyrics(trackId, enhanced: lyricsFlags.$2);
      cache.set(guestScope, key, res);
      return res;
    } catch (e) {
      logger.warn('[lyrics] Error (guest session) track=$trackId: $e');
      return const [];
    }
  }
  if (usesPublicShareFor(srv, share, trackId)) {
    final shareScope = 'share::${share!.shareId}';
    final cache = ref.read(serverCacheProvider);
    final key = lyricsCacheKey(trackId, structured: true, enhanced: true);
    final cached = cache.get<List<StructuredLyrics>>(shareScope, key);
    if (cached != null) return cached;
    try {
      final res = await SubsonicClient.fetchPublicShareLyrics(
        share.baseUrl,
        share.shareId,
        trackId,
        password: share.password,
        enhanced: true,
      );
      cache.set(shareScope, key, res);
      if (res.isNotEmpty) {
        final sources = res
            .map((l) => l.source.isNotEmpty ? l.source : 'share')
            .toSet()
            .join(',');
        logger.info(
          '[lyrics] Hit (public share) track=$trackId count=${res.length} provider=$sources',
        );
      } else {
        logger.info('[lyrics] Miss (public share) track=$trackId');
      }
      return res;
    } on SubsonicException catch (e) {
      logger.warn('[lyrics] Error (public share) track=$trackId: $e');
      return const [];
    } catch (e) {
      logger.warn('[lyrics] Error (public share) track=$trackId: $e');
      return const [];
    }
  }
  if (srv == null) return offlineLyrics;

  if (srv.isLocal) {
    final cache = ref.read(serverCacheProvider);
    final key = lyricsCacheKey(trackId, structured: true, enhanced: true);
    final cached = cache.get<List<StructuredLyrics>>(srv.id, key);
    if (cached != null) return cached;
    final client = ref.watch(subsonicClientProvider);
    if (client == null) return const [];
    try {
      final res = await client.getLyricsBySongId(trackId, enhanced: true);
      if (!ref.mounted) return res;
      cache.set(srv.id, key, res);
      return res;
    } catch (e) {
      logger.warn('[lyrics] Local fetch error track=$trackId: $e');
      return const [];
    }
  }

  final wantStructured = lyricsFlags.$1;
  final wantEnhanced = lyricsFlags.$2;
  final useStructured =
      wantStructured &&
      srv.extensionEnabledFor('songLyrics', fallbackWhenEmpty: true);
  final useEnhanced =
      useStructured &&
      wantEnhanced &&
      srv.supportsExtension('songLyrics', minVersion: 2);

  final cache = ref.read(serverCacheProvider);
  final key = lyricsCacheKey(
    trackId,
    structured: useStructured,
    enhanced: useEnhanced,
  );
  final cached = cache.get<List<StructuredLyrics>>(srv.id, key);
  if (cached != null) return cached;

  final isOffline =
      ref.watch(isDeviceOfflineProvider) ||
      !ref.watch(serversProvider.select((s) => s.reachable));
  if (isOffline && offlineLyrics.isNotEmpty) {
    return offlineLyrics;
  }

  final db = ref.read(appDatabaseProvider);
  final tracker = ref.read(_l2InvalidationTrackerProvider);
  final l2Key = lyricsL2CacheKey(
    srv.id,
    trackId,
    structured: useStructured,
    enhanced: useEnhanced,
  );
  List<StructuredLyrics>? staleL2Lyrics;
  try {
    var readKey = l2Key;
    var entry = await db.readUiCache(srv.id, readKey);
    if (!ref.mounted) return offlineLyrics;
    if (entry == null && isOffline && useEnhanced) {
      readKey = lyricsL2CacheKey(
        srv.id,
        trackId,
        structured: useStructured,
        enhanced: false,
      );
      entry = await db.readUiCache(srv.id, readKey);
      if (!ref.mounted) return offlineLyrics;
    }
    if (entry != null &&
        entry.payloadJson.isNotEmpty &&
        !tracker.isInvalidated(readKey, entry.updatedAt)) {
      final raw = jsonDecode(entry.payloadJson);
      if (raw is List<dynamic>) {
        final decoded = raw
            .whereType<Map<String, dynamic>>()
            .map(StructuredLyrics.fromJson)
            .toList(growable: false);
        if (decoded.isNotEmpty) {
          final age = DateTime.now().difference(entry.updatedAt);
          final effectiveL2Ttl =
              useEnhanced && !decoded.any((l) => l.hasCues)
                  ? const Duration(minutes: 5)
                  : ServerCache.lyricsTtl;
          if ((age >= Duration.zero && age < effectiveL2Ttl) ||
              isOffline) {
            cache.set(srv.id, key, decoded, ttl: effectiveL2Ttl);
            return decoded;
          }
          staleL2Lyrics = decoded;
        }
      }
    }
  } catch (_) {
    // Ignore corrupt L2 lyrics rows or closed DB during teardown.
  }

  final client = ref.watch(subsonicClientProvider);
  if (client == null) return offlineLyrics;
  try {
    var res = const <StructuredLyrics>[];
    if (useStructured) {
      try {
        res = await client.getLyricsBySongId(
          trackId,
          enhanced: useEnhanced,
        );
      } on SubsonicException catch (e) {
        if (e.isNetworkError) rethrow;
        logger.warn('[lyrics] Structured fetch error track=$trackId: $e');
      }
    }
    if (!ref.mounted) return offlineLyrics;
    if (res.isEmpty) {
      final qItems = ref.read(playbackProvider).queue.items;
      Track? matchedTrack;
      for (final item in qItems) {
        if (item.track.id == trackId) {
          matchedTrack = item.track;
          break;
        }
      }
      if (matchedTrack != null && matchedTrack.artist.trim().isNotEmpty) {
        try {
          res = await client.getLyrics(
            artist: matchedTrack.artist,
            title: matchedTrack.title,
          );
        } on SubsonicException catch (e) {
          if (e.isNetworkError) rethrow;
          logger.warn('[lyrics] Legacy fetch error track=$trackId: $e');
        }
      }
    }
    if (!ref.mounted) return offlineLyrics;
    if (res.isNotEmpty) {
      final sources = res
          .map(
            (l) => l.source.isNotEmpty
                ? l.source
                : (l.hasCues
                      ? 'word-sync'
                      : (l.synced ? 'synced' : 'plain')),
          )
          .toSet()
          .join(',');
      logger.info(
        '[lyrics] Hit track=$trackId count=${res.length} provider=$sources enhanced=$useEnhanced',
      );
    } else {
      logger.info('[lyrics] Miss track=$trackId enhanced=$useEnhanced');
    }
    final storedOnlyFallback = useEnhanced &&
        res.isNotEmpty &&
        res.every((l) => !l.hasCues && l.source.startsWith('stored:'));
    final enhancedLineOnlyFallback =
        useEnhanced && res.isNotEmpty && !res.any((l) => l.hasCues);
    final l1Ttl = storedOnlyFallback
        ? const Duration(seconds: 20)
        : (enhancedLineOnlyFallback
            ? const Duration(minutes: 5)
            : ServerCache.lyricsTtl);
    cache.set(
      srv.id,
      key,
      res,
      ttl: l1Ttl,
    );
    if (res.isNotEmpty && !storedOnlyFallback) {
      try {
        final encoded = jsonEncode([for (final l in res) l.toJson()]);
        unawaited(
          db.writeUiCache(srv.id, l2Key, encoded).catchError((_) {}),
        );
      } catch (_) {}
    }
    if (res.isNotEmpty &&
        offlineInfo.hasTrack &&
        (!storedOnlyFallback || offlineLyrics.isEmpty)) {
      unawaited(
        ref.read(downloadManagerProvider).updateCachedLyrics(trackId, res),
      );
    }
    return res.isNotEmpty ? res : offlineLyrics;
  } on SubsonicException catch (e) {
    logger.warn('[lyrics] Fetch failed track=$trackId: $e');
    if (offlineLyrics.isNotEmpty) return offlineLyrics;
    return staleL2Lyrics ?? const [];
  } catch (e) {
    logger.error('[lyrics] Unexpected fetch error track=$trackId: $e');
    if (!ref.mounted) return offlineLyrics;
    final row = await ref
        .read(appDatabaseProvider)
        .getDownloadedTrack(srv.id, trackId);
    if (row != null && (row.lyricsJson ?? '').isNotEmpty) {
      return OfflineTrackEntry.decodeLyricsJson(row.lyricsJson);
    }
    if (offlineLyrics.isNotEmpty) return offlineLyrics;
    return staleL2Lyrics ?? const [];
  }
});

/// Preloads structured lyrics for the current track and upcoming tracks in the queue
/// even when the lyrics panel/tab is closed.
final lyricsPreloaderProvider = Provider<void>((ref) {
  final pendingQueue = <({String trackId, String dedupeKey})>[];
  final queuedOrActiveKeys = <String>{};
  var draining = false;
  var epoch = 0;

  Future<void> drain() async {
    if (draining) return;
    draining = true;
    final runEpoch = epoch;
    try {
      while (pendingQueue.isNotEmpty && runEpoch == epoch && ref.mounted) {
        final item = pendingQueue.removeAt(0);
        try {
          await ref.read(trackLyricsProvider(item.trackId).future);
        } catch (_) {
        } finally {
          queuedOrActiveKeys.remove(item.dedupeKey);
        }
      }
    } finally {
      draining = false;
      if (pendingQueue.isNotEmpty && ref.mounted) {
        unawaited(drain());
      }
    }
  }

  void enqueueFor(ServerConfig? srv, PublicShareSession? share, QueueState queue) {
    final scopeId =
        srv?.id ?? (share != null ? 'share::${share.shareId}' : null);
    if (scopeId == null || queue.items.isEmpty) return;
    final idx = queue.currentIndex;
    if (idx < 0 || idx >= queue.items.length) return;

    final targets = <String>[queue.items[idx].track.id];
    const lookahead = 2;
    if (queue.repeatMode != RepeatMode.one) {
      for (var step = 1; step <= lookahead; step++) {
        var nextIdx = idx + step;
        if (nextIdx >= queue.items.length) {
          if (queue.repeatMode == RepeatMode.all && queue.items.length > 1) {
            nextIdx = nextIdx % queue.items.length;
          } else {
            break;
          }
        }
        final nextId = queue.items[nextIdx].track.id;
        if (nextId.isNotEmpty && !targets.contains(nextId)) {
          targets.add(nextId);
        }
      }
    }

    final cache = ref.read(serverCacheProvider);
    final s = ref.read(settingsProvider);
    for (final trackId in targets) {
      if (trackId.isEmpty) continue;
      final isPublicShare = usesPublicShareFor(srv, share, trackId);
      final trackScope = isPublicShare
          ? 'share::${share!.shareId}'
          : scopeId;
      final useStructured = isPublicShare
          ? true
          : (s.extSongLyrics &&
                (srv?.extensionEnabledFor(
                      'songLyrics',
                      fallbackWhenEmpty: true,
                    ) ??
                    true));
      final useEnhanced = isPublicShare
          ? true
          : (useStructured &&
                s.extSongLyricsV2 &&
                (srv?.supportsExtension('songLyrics', minVersion: 2) ?? false));
      final key = lyricsCacheKey(
        trackId,
        structured: useStructured,
        enhanced: useEnhanced,
      );
      final dedupeKey = '$trackScope::$trackId::$useStructured::$useEnhanced';
      if (cache.get<List<StructuredLyrics>>(trackScope, key) != null ||
          !queuedOrActiveKeys.add(dedupeKey)) {
        continue;
      }
      pendingQueue.add((trackId: trackId, dedupeKey: dedupeKey));
    }
    if (pendingQueue.isNotEmpty) {
      unawaited(drain());
    }
  }

  enqueueFor(
    ref.read(activeServerProvider),
    ref.read(publicShareSessionProvider),
    ref.read(playbackProvider.select((s) => s.queue)),
  );
  ref.listen<ServerConfig?>(activeServerProvider, (_, nextSrv) {
    epoch++;
    pendingQueue.clear();
    queuedOrActiveKeys.clear();
    enqueueFor(
      nextSrv,
      ref.read(publicShareSessionProvider),
      ref.read(playbackProvider.select((s) => s.queue)),
    );
  });
  ref.listen<PublicShareSession?>(publicShareSessionProvider, (_, nextShare) {
    epoch++;
    pendingQueue.clear();
    queuedOrActiveKeys.clear();
    enqueueFor(
      ref.read(activeServerProvider),
      nextShare,
      ref.read(playbackProvider.select((s) => s.queue)),
    );
  });
  ref.listen<QueueState>(playbackProvider.select((s) => s.queue), (_, nextQueue) {
    enqueueFor(
      ref.read(activeServerProvider),
      ref.read(publicShareSessionProvider),
      nextQueue,
    );
  });
});

const String _kLyricsOffsetsByTrack = 'lyrics.offsetsByTrack';
const int _kMaxPersistedLyricsOffsets = 500;

/// Per-track persisted manual timing offset (ms) for lyrics sync, shared between
/// `LyricsView` and the player header timing dialog. Automatically loads the
/// saved offset whenever `playbackProvider.currentTrack` changes.
class LyricsTimingOffsetNotifier extends Notifier<int> {
  final Map<String, int> _offsetsByTrack = <String, int>{};
  String _activeTrackId = '';
  bool _loadedFromStorage = false;
  bool _dirtyBeforeLoad = false;

  @override
  int build() {
    _activeTrackId = ref.read(playbackProvider).currentTrack?.id ?? '';
    ref.listen<String>(
      playbackProvider.select((s) => s.currentTrack?.id ?? ''),
      (prev, next) {
        if (next == _activeTrackId) return;
        _activeTrackId = next;
        _dirtyBeforeLoad = false;
        state = next.isEmpty ? 0 : (_offsetsByTrack[next] ?? 0);
      },
    );
    if (!_loadedFromStorage) {
      unawaited(_loadFromStorage());
    }
    return _activeTrackId.isEmpty ? 0 : (_offsetsByTrack[_activeTrackId] ?? 0);
  }

  Future<void> _loadFromStorage() async {
    _loadedFromStorage = true;
    try {
      final settings = await ref.read(appDatabaseProvider).loadAllSettings();
      final raw = settings[_kLyricsOffsetsByTrack];
      if (!ref.mounted || raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        final key = entry.key?.toString() ?? '';
        final val = entry.value;
        if (key.isEmpty) continue;
        final ms = val is num ? val.toInt() : int.tryParse('$val');
        if (ms != null && ms != 0) {
          _offsetsByTrack.putIfAbsent(key, () => ms);
        }
      }
      _trimCap();
      if (!_dirtyBeforeLoad && _activeTrackId.isNotEmpty) {
        final loaded = _offsetsByTrack[_activeTrackId] ?? 0;
        if (loaded != state) {
          state = loaded;
        }
      }
    } catch (_) {
      // Ignore storage errors (e.g. uninitialized DB in isolated unit tests).
    }
  }

  void _trimCap() {
    while (_offsetsByTrack.length > _kMaxPersistedLyricsOffsets) {
      _offsetsByTrack.remove(_offsetsByTrack.keys.first);
    }
  }

  Future<void> _persist() async {
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_kLyricsOffsetsByTrack, jsonEncode(_offsetsByTrack));
    } catch (_) {
      // Ignore storage errors in isolated unit tests.
    }
  }

  int offsetForTrack(String trackId) => _offsetsByTrack[trackId] ?? 0;

  void setOffset(int ms) {
    _dirtyBeforeLoad = true;
    state = ms;
    final tid = _activeTrackId;
    if (tid.isNotEmpty) {
      if (ms == 0) {
        _offsetsByTrack.remove(tid);
      } else {
        _offsetsByTrack.remove(tid);
        _offsetsByTrack[tid] = ms;
        _trimCap();
      }
      unawaited(_persist());
    }
  }

  void adjust(int deltaMs) => setOffset(state + deltaMs);
  void reset() => setOffset(0);

  /// Resets the in-memory active offset without erasing persisted per-track offsets.
  void clearActive() {
    _activeTrackId = '';
    _dirtyBeforeLoad = false;
    state = 0;
  }
}

final lyricsTimingOffsetProvider =
    NotifierProvider<LyricsTimingOffsetNotifier, int>(
      LyricsTimingOffsetNotifier.new,
    );

/// Session-selected lyric entry preference `(lang, kind, source)`.
class LyricsSelectionNotifier
    extends Notifier<({String? lang, String? kind, String? source})> {
  @override
  ({String? lang, String? kind, String? source}) build() =>
      (lang: null, kind: null, source: null);

  void select({String? lang, String? kind, String? source}) {
    state = (lang: lang, kind: kind, source: source);
  }

  void clear() {
    state = (lang: null, kind: null, source: null);
  }
}

final lyricsSelectionProvider =
    NotifierProvider<
      LyricsSelectionNotifier,
      ({String? lang, String? kind, String? source})
    >(LyricsSelectionNotifier.new);

class QuickPicksNotifier extends StaleWhileRevalidateNotifier<List<QuickPick>> {
  @override
  void watchDependencies() {
    ref.watch(selectedMusicFolderIdProvider);
  }

  @override
  String get cacheKey {
    final folderId = ref.read(selectedMusicFolderIdProvider);
    return folderId == null ? 'quickPicks' : 'quickPicks::folder::$folderId';
  }

  @override
  List<QuickPick> get emptyValue => const [];

  @override
  bool shouldPersist(List<QuickPick> value) => value.isNotEmpty;

  @override
  List<QuickPick> decodePayload(Object? decoded) {
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(QuickPick.fromJson)
        .toList();
  }

  @override
  Object? encodePayload(List<QuickPick> value) => [
    for (final p in value) p.toJson(),
  ];

  @override
  Future<List<QuickPick>> fetchRemote(
    ServerConfig srv,
    SubsonicClient client,
  ) async {
    final logger = ref.read(appLoggerProvider);
    final musicFolderId = ref.read(selectedMusicFolderIdProvider);
    final forceRefresh = isForceRefreshing;
    if (srv.isOnzoku && musicFolderId == null) {
      try {
        final serverPicks = await client.getOnzokuQuickPicks(
          refresh: forceRefresh,
        );
        if (!ref.mounted) return const [];
        if (serverPicks.isNotEmpty) {
          return serverPicks;
        }
      } on SubsonicException catch (e) {
        logger.info(
          '[quickPicks] Server endpoint unavailable (${e.message}); falling back to local generation',
        );
      } catch (e) {
        logger.info(
          '[quickPicks] Server endpoint failed ($e); falling back to local generation',
        );
      }
    }

    if (!ref.mounted) return const [];
    final home = await ref.read(homeFeedProvider.future);
    if (!ref.mounted) return const [];
    var pool = <Track>[];
    try {
      pool = await client.getRandomSongs(
        size: 60,
        musicFolderId: musicFolderId,
      );
    } on SubsonicException {
      // Offline/empty fallback handled below.
    } catch (_) {
      // Offline/empty fallback handled below.
    }
    if (!ref.mounted) return const [];
    return buildQuickPicks(
      recent: home.recent,
      frequent: home.frequent,
      newest: home.newest,
      poolTracks: pool,
      day: DateTime.now(),
      serverId: srv.id,
      username: srv.username,
      seedOverride: forceRefresh ? Random().nextInt(0x7fffffff) : null,
    );
  }
}

/// Daily deterministic Quick Picks row: tries Onzoku's server-side `getQuickPicks`
/// first when connected to Onzoku, falling back cleanly to local generation.
final quickPicksProvider =
    AsyncNotifierProvider<QuickPicksNotifier, List<QuickPick>>(
      QuickPicksNotifier.new,
    );

/// Existing shares for the active user.
final sharesProvider = FutureProvider<List<ShareInfo>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<List<ShareInfo>>(srv.id, 'shares');
  if (cached != null) return cached;
  try {
    final shares = await client.getShares();
    if (!ref.mounted) return shares;
    cache.set(srv.id, 'shares', shares, ttl: ServerCache.metadataTtl);
    return shares;
  } on SubsonicException {
    return const [];
  }
});

/// Music folders for target upload selection and global library filtering.
final musicFoldersProvider = FutureProvider<List<MusicFolder>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<List<MusicFolder>>(srv.id, 'musicFolders');
  if (cached != null) return cached;
  try {
    final folders = await client.getMusicFolders();
    if (!ref.mounted) return folders;
    cache.set(srv.id, 'musicFolders', folders, ttl: ServerCache.metadataTtl);
    return folders;
  } on SubsonicException {
    return const [];
  }
});

/// Active global library (`musicFolderId`) filter (`null` = All Libraries).
/// Automatically resets to `null` whenever the active server changes.
class SelectedMusicFolderNotifier extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(activeServerProvider.select((s) => s?.id));
    return null;
  }

  void select(String? folderId) {
    final normalized = folderId?.trim();
    state = (normalized == null || normalized.isEmpty) ? null : normalized;
  }

  void clear() => state = null;
}

final selectedMusicFolderIdProvider =
    NotifierProvider<SelectedMusicFolderNotifier, String?>(
      SelectedMusicFolderNotifier.new,
    );

/// Cached per-server capability check for `upload.view`.
final uploadSupportedProvider = FutureProvider<bool>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || srv.isLocal || client == null) return false;
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<bool>(srv.id, 'supportsUpload');
  if (cached != null) return cached;
  try {
    final supported = await client.supportsUpload();
    cache.set(srv.id, 'supportsUpload', supported);
    return supported;
  } on SubsonicException catch (e) {
    if (!e.isNetworkError) {
      cache.set(srv.id, 'supportsUpload', false);
    }
    return false;
  } catch (_) {
    return false;
  }
});

/// Enabled transcode profiles advertised by the active Onzoku server.
final onzokuTranscodeProfilesProvider =
    FutureProvider<List<OnzokuTranscodeProfileItem>>((ref) async {
      final srv = ref.watch(activeServerProvider);
      final client = ref.watch(subsonicClientProvider);
      if (srv == null || client == null || !srv.isOnzoku) {
        return const [];
      }
      final cache = ref.read(serverCacheProvider);
      final cached = cache.get<List<OnzokuTranscodeProfileItem>>(
        srv.id,
        'onzokuTranscodeProfiles',
      );
      if (cached != null) return cached;
      try {
        final res = await client.listOnzokuTranscodeProfiles();
        final enabled = res.profiles
            .where((p) => p.enabled)
            .toList(growable: false);
        if (!ref.mounted) return enabled;
        cache.set(
          srv.id,
          'onzokuTranscodeProfiles',
          enabled,
          ttl: ServerCache.metadataTtl,
        );
        return enabled;
      } catch (_) {
        return const [];
      }
    });

/// Caller's own Onzoku upload library & global visibility status (null if none yet).
final onzokuUploadLibraryProvider = FutureProvider<OnzokuUploadLibrary?>((
  ref,
) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null || !srv.isOnzoku) return null;
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<OnzokuUploadLibrary>(srv.id, 'onzokuUploadLibrary');
  if (cached != null) return cached;
  try {
    final lib = await client.getOnzokuUploadLibrary();
    if (!ref.mounted) return lib;
    if (lib != null) {
      cache.set(
        srv.id,
        'onzokuUploadLibrary',
        lib,
        ttl: ServerCache.metadataTtl,
      );
    }
    return lib;
  } on SubsonicException {
    return null;
  }
});

/// Admin-only list of all libraries registered on an Onzoku server.
final onzokuLibrariesProvider = FutureProvider<List<OnzokuLibraryItem>>((
  ref,
) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null || !srv.isOnzoku || !srv.isAdmin) {
    return const [];
  }
  try {
    return await client.getOnzokuLibraries();
  } on SubsonicException {
    return const [];
  }
});

/// Admin-only list of legacy per-user upload libraries on Onzoku (`owner.isNotEmpty`).
final onzokuAdminLibrariesProvider = FutureProvider<List<OnzokuLibraryItem>>((
  ref,
) async {
  final all = await ref.watch(onzokuLibrariesProvider.future);
  return all.where((l) => l.isUserOwned).toList(growable: false);
});

class PlaybackNotifier extends Notifier<PlaybackState> {
  StreamSubscription<PlaybackState>? _sub;

  @override
  PlaybackState build() {
    final ctrl = ref.watch(playbackControllerProvider);
    _sub?.cancel();
    _sub = ctrl.stream.listen((next) {
      state = next;
    });
    ref.onDispose(() {
      _sub?.cancel();
    });
    return ctrl.state;
  }
}

final playbackProvider = NotifierProvider<PlaybackNotifier, PlaybackState>(
  PlaybackNotifier.new,
);

Future<AmbiencePalette?> _extractTrackAmbience(Ref ref, Track track) async {
  final srv = ref.watch(activeServerProvider);
  final share = ref.watch(publicShareSessionProvider);
  final coverId = track.coverArt.isNotEmpty
      ? track.coverArt
      : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
  final localLookupKey = coverId.isNotEmpty ? coverId : track.id;
  final dlLocalPath = ref.watch(
    downloadsProvider.select((d) => d.localCoverPathFor(localLookupKey)),
  );
  final libLocalPath = ref.watch(
    localLibraryIndexProvider.select(
      (idx) => idx.localCoverPathFor(localLookupKey),
    ),
  );
  final localPath = dlLocalPath ?? libLocalPath;
  final extractor = ref.read(ambienceExtractorProvider);
  if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
    final localKey = 'file::$localPath';
    final localPalette = await extractor.extract(
      localKey,
      FileImage(File(localPath)),
      imageUrl: localPath,
    );
    if (localPalette != null) return localPalette;
    if (!ref.mounted) return null;
  }
  if (coverId.isEmpty) return null;
  final isAbsoluteUrl =
      coverId.startsWith('http://') || coverId.startsWith('https://');
  Uri? uri;
  if (isAbsoluteUrl) {
    uri = buildCoverArtUri(null, coverId, size: 128);
  } else if (usesPublicShareFor(srv, share, track.id)) {
    uri = buildPublicShareCoverUri(
      share!.baseUrl,
      share.shareId,
      coverId,
      password: share.password,
      size: 128,
    );
  } else if (srv != null) {
    uri = buildCoverArtUri(srv, coverId, size: 128);
  } else if (share != null) {
    uri = buildPublicShareCoverUri(
      share.baseUrl,
      share.shareId,
      coverId,
      password: share.password,
      size: 128,
    );
  }
  if (uri == null) return null;
  final url = uri.toString();
  final diskCache = ref.read(coverDiskCacheProvider);
  Future<ImageProvider<Object>> resolveProvider() async {
    if (!kIsWeb && diskCache.isSupported) {
      try {
        final cachedPath =
            diskCache.getCachedPathSync(url, 256) ??
            await diskCache.getOrFetch(uri!, 256);
        if (cachedPath != null && cachedPath.isNotEmpty) {
          return FileImage(File(cachedPath));
        }
      } catch (_) {
        // Fallback to NetworkImage if disk cache / path_provider is unavailable.
      }
    }
    return NetworkImage(url);
  }

  final firstProvider = await resolveProvider();
  if (!ref.mounted) return null;
  final first = await extractor.extract(url, firstProvider, imageUrl: url);
  if (first != null) return first;
  if (!ref.mounted) return null;
  // Retry once after a short delay if the cover art load failed transiently or
  // timed out on a slow connection, cancelling cleanly if disposed/skipped.
  var disposed = false;
  final retryCompleter = Completer<void>();
  final retryTimer = Timer(const Duration(seconds: 2), () {
    if (!retryCompleter.isCompleted) retryCompleter.complete();
  });
  ref.onDispose(() {
    disposed = true;
    retryTimer.cancel();
    if (!retryCompleter.isCompleted) retryCompleter.complete();
  });
  await retryCompleter.future;
  if (disposed || !ref.mounted) return null;
  final retryProvider = await resolveProvider();
  if (disposed || !ref.mounted) return null;
  return extractor.extract(url, retryProvider, imageUrl: url);
}

/// Dynamic artwork palette extracted for the active playing track.
final playerAmbiencePaletteProvider = FutureProvider<AmbiencePalette?>((
  ref,
) async {
  final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
  if (track == null) return null;
  return _extractTrackAmbience(ref, track);
});

Future<ImageProvider<Object>?> _resolveTrackCoverImageProvider(
  Ref ref,
  Track track,
) async {
  final srv = ref.watch(activeServerProvider);
  final share = ref.watch(publicShareSessionProvider);
  final coverId = track.coverArt.isNotEmpty
      ? track.coverArt
      : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
  final localLookupKey = coverId.isNotEmpty ? coverId : track.id;
  final dlLocalPath = ref.watch(
    downloadsProvider.select((d) => d.localCoverPathFor(localLookupKey)),
  );
  final libLocalPath = ref.watch(
    localLibraryIndexProvider.select(
      (idx) => idx.localCoverPathFor(localLookupKey),
    ),
  );
  final localPath = dlLocalPath ?? libLocalPath;
  if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
    final localProvider = DownloadStorage.localImageProvider(localPath);
    if (localProvider != null) return localProvider;
  }
  if (coverId.isEmpty) return null;
  final isAbsoluteUrl =
      coverId.startsWith('http://') || coverId.startsWith('https://');
  Uri? uri;
  if (isAbsoluteUrl) {
    uri = buildCoverArtUri(null, coverId, size: 384);
  } else if (usesPublicShareFor(srv, share, track.id)) {
    uri = buildPublicShareCoverUri(
      share!.baseUrl,
      share.shareId,
      coverId,
      password: share.password,
      size: 384,
    );
  } else if (srv != null) {
    uri = buildCoverArtUri(srv, coverId, size: 384);
  } else if (share != null) {
    uri = buildPublicShareCoverUri(
      share.baseUrl,
      share.shareId,
      coverId,
      password: share.password,
      size: 384,
    );
  }
  if (uri == null) return null;
  final url = uri.toString();
  final diskCache = ref.read(coverDiskCacheProvider);
  if (!kIsWeb && diskCache.isSupported) {
    try {
      final cachedPath =
          diskCache.getCachedPathSync(url, 384) ??
          await diskCache.getOrFetch(uri, 384);
      if (cachedPath != null && cachedPath.isNotEmpty) {
        final fileProvider = DownloadStorage.localImageProvider(cachedPath);
        if (fileProvider != null) return fileProvider;
      }
    } catch (_) {
      // Fallback to NetworkImage if disk cache is unavailable.
    }
  }
  return NetworkImage(url);
}

/// Cached medium-res cover art [ImageProvider] for the active playing track,
/// used by Cover Blur backdrops without duplicate network requests.
final playerCoverImageProvider = FutureProvider<ImageProvider<Object>?>((
  ref,
) async {
  final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
  if (track == null) return null;
  return _resolveTrackCoverImageProvider(ref, track);
});

/// Pre-extracts the next queued track's artwork palette + blurred backdrop
/// texture ahead of time so switching tracks is an instant cache hit.
final nextTrackAmbiencePreloaderProvider = FutureProvider<AmbiencePalette?>((
  ref,
) async {
  final nextTrack = ref.watch(
    playbackProvider.select((s) {
      final q = s.queue;
      if (q.items.isEmpty || q.repeatMode == RepeatMode.one) return null;
      final nextIdx = q.currentIndex + 1 < q.items.length
          ? q.currentIndex + 1
          : (q.repeatMode == RepeatMode.all ? 0 : -1);
      if (nextIdx < 0 || nextIdx >= q.items.length) return null;
      return q.items[nextIdx].track;
    }),
  );
  if (nextTrack == null) return null;
  return _extractTrackAmbience(ref, nextTrack);
});

/// Overrideable gate so headless tests do not touch host D-Bus/sockets/processes.
final enableDesktopIntegrationsProvider = Provider<bool>((ref) {
  if (kIsWeb) return false;
  if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
  return Platform.isLinux || Platform.isWindows || Platform.isMacOS;
});

final desktopCoordinatorProvider = Provider<DesktopIntegrationCoordinator>((ref) {
  final ctrl = ref.watch(playbackControllerProvider);
  final enabled = ref.watch(enableDesktopIntegrationsProvider);

  Future<void> toggleCurrentTrackFavorite() async {
    if (!ref.mounted) return;
    final track = ctrl.state.currentTrack;
    if (track == null || track.id.isEmpty) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final wasStarred = track.starred.isNotEmpty;
    final next = !wasStarred;
    ctrl.updateTrackStarred(track.id, next);
    try {
      if (wasStarred) {
        await client.unstar(id: track.id);
      } else {
        await client.star(id: track.id);
      }
      if (!ref.mounted) return;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        final cache = ref.read(serverCacheProvider);
        cache.invalidate(srv.id, 'starred');
        cache.invalidate(srv.id, 'libraryOverview');
      }
      unawaited(ref.read(starredProvider.notifier).revalidate());
      unawaited(ref.read(libraryOverviewProvider.notifier).revalidate());
    } catch (e) {
      ctrl.updateTrackStarred(track.id, wasStarred);
      ref.read(appLoggerProvider).warn(
        '[desktop] Failed to toggle favorite for ${track.id}: $e',
      );
    }
  }

  late final DesktopIntegrationCoordinator coordinator;
  coordinator = DesktopIntegrationCoordinator(
    controller: ctrl,
    getActiveServer: () => ref.read(activeServerProvider),
    getSubsonicClient: () => ref.read(subsonicClientProvider),
    getLocalCoverPath: (track) {
      final dl = ref.read(downloadManagerProvider).state;
      final localIdx = ref.read(localLibraryIndexProvider);
      final primaryKey = track.coverArt.isNotEmpty ? track.coverArt : track.id;
      return dl.localCoverPathFor(primaryKey) ??
          localIdx.localCoverPathFor(primaryKey) ??
          (track.albumId.isNotEmpty
              ? (dl.localCoverPathFor('al-${track.albumId}') ??
                    localIdx.localCoverPathFor('al-${track.albumId}'))
              : null) ??
          dl.localCoverPathFor(track.id) ??
          localIdx.localCoverPathFor(track.id);
    },
    getTrackLyrics: (trackId) => ref.read(trackLyricsProvider(trackId).future),
    onVolumeSaved: (vol) => ref.read(settingsProvider.notifier).setVolume(vol),
    onRaiseRequested: () => DesktopWindow.raise(),
    onToggleFavoriteRequested: toggleCurrentTrackFavorite,
    onQuitRequested: () async {
      await coordinator
          .dispose()
          .timeout(const Duration(seconds: 2), onTimeout: () {});
      await DesktopWindow.quit();
    },
    coverDiskCache: ref.read(coverDiskCacheProvider),
    getAppLocale: () => ref.mounted ? ref.read(settingsProvider).appLocale : null,
    enabled: enabled,
  );

  void syncSettings(
    bool wakeLockEnabled,
    DiscordRpcConfig discordConfig,
    bool minimizeToTray,
    String? appLocale,
  ) {
    unawaited(
      coordinator.applySettings(
        wakeLockEnabled: wakeLockEnabled,
        discordConfig: discordConfig,
        minimizeToTray: minimizeToTray,
        appLocale: appLocale,
      ),
    );
  }

  void syncSession(SharedSessionState s) {
    final info = DesktopIntegrationCoordinator.buildDiscordSessionInfo(
      s,
      ref.read(activeServerProvider),
    );
    unawaited(coordinator.updateSession(info));
  }

  final initialSettings = ref.read(settingsProvider);
  syncSettings(
    initialSettings.wakeLockEnabled,
    initialSettings.discordRpcConfig,
    initialSettings.minimizeToTray,
    initialSettings.appLocale,
  );
  syncSession(ref.read(sharedSessionProvider));
  ref.listen<(bool, DiscordRpcConfig, bool, String?)>(
    settingsProvider.select(
      (s) => (
        s.wakeLockEnabled,
        s.discordRpcConfig,
        s.minimizeToTray,
        s.appLocale,
      ),
    ),
    (_, next) => syncSettings(next.$1, next.$2, next.$3, next.$4),
  );
  ref.listen<SharedSessionState>(
    sharedSessionProvider,
    (_, next) => syncSession(next),
  );
  ref.listen<ServerConfig?>(
    activeServerProvider,
    (_, _) => syncSession(ref.read(sharedSessionProvider)),
  );
  unawaited(coordinator.start());
  final traySub = enabled
      ? DesktopWindow.onTrayCommand.listen((command) {
          switch (command) {
            case 'playPause':
              unawaited(ctrl.togglePlayPause());
            case 'next':
              unawaited(ctrl.next());
            case 'previous':
              unawaited(ctrl.previous());
            case 'toggleFavorite':
              unawaited(toggleCurrentTrackFavorite());
            case 'quit':
              unawaited(() async {
                await coordinator
                    .dispose()
                    .timeout(const Duration(seconds: 2), onTimeout: () {});
                await DesktopWindow.quit();
              }());
          }
        })
      : null;
  ref.onDispose(() {
    unawaited(traySub?.cancel());
    unawaited(coordinator.dispose());
  });
  return coordinator;
});

final mobileWakeLockServiceProvider = Provider<MobileWakeLockService>((ref) {
  final svc = MobileWakeLockService(logger: ref.read(appLoggerProvider));
  ref.onDispose(() => unawaited(svc.dispose()));
  return svc;
});

final mobileWakeLockProvider = Provider<void>((ref) {
  final svc = ref.watch(mobileWakeLockServiceProvider);
  void syncNow() {
    final enabled = ref.read(settingsProvider).keepScreenOnWhilePlaying;
    final playing = ref.read(playbackProvider).playing;
    unawaited(svc.sync(settingEnabled: enabled, isPlaying: playing));
  }

  syncNow();
  ref.listen<bool>(
    settingsProvider.select((s) => s.keepScreenOnWhilePlaying),
    (_, _) => syncNow(),
  );
  ref.listen<bool>(
    playbackProvider.select((s) => s.playing),
    (_, _) => syncNow(),
  );
});

final desktopUpdateServiceProvider = Provider<DesktopUpdateService>((ref) {
  final svc = DesktopUpdateService();
  ref.onDispose(svc.dispose);
  return svc;
});

KikiteInstallMethod _detectInstallMethodEntry(Object? _) =>
    detectInstallMethod();

class InstallMethodNotifier extends Notifier<KikiteInstallMethod> {
  static KikiteInstallMethod? _cached;

  static KikiteInstallMethod _fastPlatformDefault() {
    if (kIsWeb) return KikiteInstallMethod.web;
    if (Platform.isIOS) return KikiteInstallMethod.iosManaged;
    if (Platform.isAndroid) return KikiteInstallMethod.androidSideload;
    if (Platform.isMacOS) return KikiteInstallMethod.macOsManaged;
    if (Platform.isWindows) return KikiteInstallMethod.windowsPortable;
    return KikiteInstallMethod.linuxStandalone;
  }

  @override
  KikiteInstallMethod build() {
    final cached = _cached;
    if (cached != null) return cached;
    final initial = _fastPlatformDefault();
    if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(
        compute<Object?, KikiteInstallMethod>(_detectInstallMethodEntry, null)
            .then((detected) {
              _cached = detected;
              if (ref.mounted && state != detected) {
                state = detected;
              }
            })
            .catchError((_) {}),
      );
    }
    return initial;
  }
}

final installMethodProvider =
    NotifierProvider<InstallMethodNotifier, KikiteInstallMethod>(
      InstallMethodNotifier.new,
    );

@immutable
class DesktopUpdateUiState {
  const DesktopUpdateUiState({
    this.checkResult = const DesktopUpdateCheckResult(
      status: DesktopUpdateStatus.idle,
      currentVersion: DesktopUpdateService.defaultAppVersion,
    ),
    this.downloading = false,
    this.downloadProgress = 0.0,
    this.downloadedFilePath,
    this.downloadError,
  });

  final DesktopUpdateCheckResult checkResult;
  final bool downloading;
  final double downloadProgress;
  final String? downloadedFilePath;
  final String? downloadError;

  DesktopUpdateUiState copyWith({
    DesktopUpdateCheckResult? checkResult,
    bool? downloading,
    double? downloadProgress,
    String? downloadedFilePath,
    String? downloadError,
    bool clearDownloadError = false,
  }) => DesktopUpdateUiState(
    checkResult: checkResult ?? this.checkResult,
    downloading: downloading ?? this.downloading,
    downloadProgress: downloadProgress ?? this.downloadProgress,
    downloadedFilePath: downloadedFilePath ?? this.downloadedFilePath,
    downloadError: clearDownloadError
        ? null
        : (downloadError ?? this.downloadError),
  );
}

class DesktopUpdateNotifier extends Notifier<DesktopUpdateUiState> {
  @override
  DesktopUpdateUiState build() => const DesktopUpdateUiState();

  /// Checks GitHub Releases for a newer desktop build.
  Future<void> checkForUpdates() async {
    final svc = ref.read(desktopUpdateServiceProvider);
    state = state.copyWith(
      checkResult: DesktopUpdateCheckResult(
        status: DesktopUpdateStatus.checking,
        currentVersion: svc.currentVersion,
      ),
      clearDownloadError: true,
    );
    final res = await svc.checkForUpdates();
    if (!ref.mounted) return;
    state = state.copyWith(checkResult: res);
  }

  /// Downloads, SHA-256 verifies, and (where supported) applies the platform
  /// release artifact for the latest check result.
  Future<void> downloadUpdate() async {
    final release = state.checkResult.release;
    if (release == null || state.downloading) return;
    final installMethod = ref.read(installMethodProvider);
    if (!installMethod.supportsDownload) {
      if (release.htmlUrl.isNotEmpty) {
        final opened = await DesktopUpdateService.openReleasePage(
          release.htmlUrl,
        );
        if (!opened) {
          await DesktopUpdateService.openExternalUrl(release.htmlUrl);
        }
      }
      return;
    }

    final asset = release.pickAssetForCurrentPlatform(
      installMethod: installMethod,
    );
    if (asset == null) {
      state = state.copyWith(
        downloadError:
            'No matching installer asset found in release ${release.tagName}.',
      );
      return;
    }

    state = state.copyWith(
      downloading: true,
      downloadProgress: 0.0,
      clearDownloadError: true,
    );
    try {
      final svc = ref.read(desktopUpdateServiceProvider);
      final file = await svc.downloadAndVerifyAsset(
        release,
        asset,
        onProgress: (p) {
          if (!ref.mounted) return;
          state = state.copyWith(downloadProgress: p);
        },
      );
      if (!ref.mounted) return;
      state = state.copyWith(
        downloading: false,
        downloadProgress: 1.0,
        downloadedFilePath: file.path,
      );
      if (installMethod.supportsInAppSelfUpdate) {
        final applied = await svc.applyDownloadedUpdate(
          file,
          installMethod: installMethod,
        );
        if (applied &&
            (installMethod == KikiteInstallMethod.linuxAppImage ||
                installMethod == KikiteInstallMethod.windowsInstaller) &&
            !kIsWeb &&
            !Platform.environment.containsKey('FLUTTER_TEST')) {
          await DesktopWindow.quit();
        }
      }
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        downloading: false,
        downloadError: e.toString(),
      );
    }
  }

  /// Ensures release metadata is loaded, then downloads, verifies, and applies
  /// the update (or opens [fallbackReleaseUrl] when in-app download is not
  /// supported or no matching asset exists).
  Future<void> downloadAndApplyLatest({String? fallbackReleaseUrl}) async {
    final installMethod = ref.read(installMethodProvider);
    if (!installMethod.supportsDownload) {
      final url = fallbackReleaseUrl ?? state.checkResult.release?.htmlUrl ?? '';
      if (url.isNotEmpty) {
        final opened = await DesktopUpdateService.openReleasePage(url);
        if (!opened) {
          await DesktopUpdateService.openExternalUrl(url);
        }
      }
      return;
    }
    if (state.checkResult.release == null) {
      await checkForUpdates();
      if (!ref.mounted) return;
    }
    final release = state.checkResult.release;
    if (release == null ||
        release.pickAssetForCurrentPlatform(installMethod: installMethod) ==
            null) {
      final url = fallbackReleaseUrl ?? release?.htmlUrl ?? '';
      if (url.isNotEmpty) {
        final opened = await DesktopUpdateService.openReleasePage(url);
        if (!opened) {
          await DesktopUpdateService.openExternalUrl(url);
        }
      }
      return;
    }
    await downloadUpdate();
  }
}

final desktopUpdateProvider =
    NotifierProvider<DesktopUpdateNotifier, DesktopUpdateUiState>(
      DesktopUpdateNotifier.new,
    );

final updateCheckerProvider = Provider<UpdateChecker>(
  (ref) => UpdateChecker(logger: ref.read(appLoggerProvider)),
);

@immutable
class UpdateBannerState {
  const UpdateBannerState({
    this.checking = false,
    this.result,
    this.dismissed = false,
  });

  final bool checking;
  final UpdateCheckResult? result;
  final bool dismissed;

  ReleaseInfo? get availableRelease =>
      (result?.updateAvailable == true && !dismissed)
          ? result?.latestRelease
          : null;

  bool get showBanner => availableRelease != null;

  UpdateBannerState copyWith({
    bool? checking,
    UpdateCheckResult? result,
    bool clearResult = false,
    bool? dismissed,
  }) => UpdateBannerState(
    checking: checking ?? this.checking,
    result: clearResult ? null : (result ?? this.result),
    dismissed: dismissed ?? this.dismissed,
  );
}

class UpdateBannerNotifier extends Notifier<UpdateBannerState> {
  bool _startupCheckTriggered = false;

  @override
  UpdateBannerState build() {
    if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
      ref.listen<SettingsState>(settingsProvider, (prev, next) {
        if (!_startupCheckTriggered &&
            next.loaded &&
            next.checkUpdatesEnabled) {
          _startupCheckTriggered = true;
          unawaited(_backgroundCheck());
        }
      });
      final initial = ref.read(settingsProvider);
      if (initial.loaded && initial.checkUpdatesEnabled) {
        _startupCheckTriggered = true;
        Future.microtask(() {
          if (ref.mounted) {
            unawaited(_backgroundCheck());
          }
        });
      }
    }
    return const UpdateBannerState();
  }

  Future<void> _backgroundCheck() async {
    try {
      final settings = ref.read(settingsProvider);
      if (!settings.checkUpdatesEnabled) return;
      final checker = ref.read(updateCheckerProvider);
      final lastCheckedAt = settings.lastUpdateCheckMs != null
          ? DateTime.fromMillisecondsSinceEpoch(settings.lastUpdateCheckMs!)
          : null;
      final res = await checker.checkForUpdate(
        force: false,
        dismissedVersion: settings.dismissedUpdateVersion,
        lastCheckedAt: lastCheckedAt,
      );
      if (!ref.mounted) return;
      if (!res.skipped && res.error == null) {
        unawaited(
          ref
              .read(settingsProvider.notifier)
              .setLastUpdateCheckMs(DateTime.now().millisecondsSinceEpoch),
        );
      }
      if (res.updateAvailable) {
        state = state.copyWith(result: res, dismissed: false);
      }
    } catch (_) {
      // Never propagate background update check errors.
    }
  }

  Future<UpdateCheckResult> checkNow() async {
    state = state.copyWith(checking: true);
    final checker = ref.read(updateCheckerProvider);
    final res = await checker.checkForUpdate(force: true);
    if (!ref.mounted) return res;
    if (res.error == null) {
      unawaited(
        ref
            .read(settingsProvider.notifier)
            .setLastUpdateCheckMs(DateTime.now().millisecondsSinceEpoch),
      );
    }
    state = state.copyWith(checking: false, result: res, dismissed: false);
    return res;
  }

  Future<void> dismiss(String version) async {
    state = state.copyWith(dismissed: true);
    await ref
        .read(settingsProvider.notifier)
        .setDismissedUpdateVersion(version);
  }
}

final updateBannerProvider =
    NotifierProvider<UpdateBannerNotifier, UpdateBannerState>(
      UpdateBannerNotifier.new,
    );
