import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../core/cache/cover_disk_cache.dart';
import '../core/cache/server_cache.dart';
import '../core/cast/cast_bridge.dart';
import '../core/cast/cast_controller.dart';
import '../core/desktop/desktop_coordinator.dart';
import '../core/desktop/discord_rpc_service.dart';
import '../core/desktop/update_service.dart';
import '../core/desktop/window_controls.dart';
import '../core/downloads/download_folder_service.dart';
import '../core/downloads/download_manager.dart';
import '../core/downloads/download_storage.dart';
import '../core/logging/app_logger.dart';
import '../core/mix/mix_engine.dart';
import '../core/mobile/android_auto_service.dart';
import '../core/mobile/carplay_service.dart';
import '../core/mobile/mobile_wake_lock_service.dart';
import '../core/persistence/app_database.dart';
import '../core/platform/app_icon_service.dart';
import '../core/sessions/shared_session_controller.dart';
import '../core/theme/ambience.dart';
import '../core/theme/tokens.dart';
import '../core/updates/update_checker.dart' hide compareSemver;
import '../core/web/web_settings.dart';

/// Core singletons initialized before runApp or overridden in widget tests.
final webSettingsProvider = Provider<WebRuntimeSettings>(
  (_) => loadWebRuntimeSettings(),
);

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) {
    final db = AppDatabase();
    ref.onDispose(db.close);
    return db;
  },
);

final serverCacheProvider = Provider<ServerCache>((ref) => ServerCache());

final coverDiskCacheProvider = Provider<CoverDiskCache>((ref) {
  final disabledInTest =
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  final cache = disabledInTest
      ? CoverDiskCache.disabled()
      : CoverDiskCache();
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
  return AppLogger(db);
});

@immutable
class SettingsState {
  const SettingsState({
    this.themeMode = AppThemeMode.dark,
    this.accent = AppAccent.teal,
    this.dynamicAppIcon = false,
    this.ambienceStyle = AmbienceStyle.blur,
    this.audioQuality = AudioQualityPreset.max,
    this.mobileAudioQuality = AudioQualityPreset.opus192,
    this.serverTranscodeProfile,
    this.mobileServerTranscodeProfile,
    this.replayGainMode = ReplayGainMode.auto,
    this.replayGainPreAmpDb = 0.0,
    this.gaplessEnabled = true,
    this.audioDeviceId = 'auto',
    this.equalizerConfig = const EqualizerConfig.flat(),
    this.crossfadeSeconds = 0,
    this.adaptiveQuality = false,
    this.networkCondition = NetworkCondition.wifi,
    this.autoExtendEnabled = false,
    this.volume = 1.0,
    this.downloadCapMb = 4096,
    this.offlineMaxStorageBytes = 0,
    this.wifiOnlyDownloads = false,
    this.autoDownloadStarred = false,
    this.downloadsCustomRootUri,
    this.downloadsCustomRootLabel,
    this.keepScreenOnWhilePlaying = false,
    this.checkUpdatesEnabled = true,
    this.dismissedUpdateVersion,
    this.lastUpdateCheckMs,
    this.wakeLockEnabled = false,
    this.desktopCustomTitleBar = false,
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
    this.expandedShowAudioSpecs = true,
    this.expandedShowBottomBar = false,
    this.expandedShowSidePanel = true,
    this.expandedDefaultPanelTab = 'lyrics',
    this.expandedShowVisualizer = false,
    this.sessionDeviceId = '',
    this.sessionDeviceName = '',
    this.loaded = false,
  });

  final AppThemeMode themeMode;
  final AppAccent accent;
  final bool dynamicAppIcon;
  final AmbienceStyle ambienceStyle;
  final AudioQualityPreset audioQuality;
  final AudioQualityPreset mobileAudioQuality;
  final TranscodeProfileSelection? serverTranscodeProfile;
  final TranscodeProfileSelection? mobileServerTranscodeProfile;
  final ReplayGainMode replayGainMode;
  final double replayGainPreAmpDb;
  final bool gaplessEnabled;
  final String audioDeviceId;
  final EqualizerConfig equalizerConfig;
  final int crossfadeSeconds;
  final bool adaptiveQuality;
  final NetworkCondition networkCondition;
  final bool autoExtendEnabled;
  final double volume;
  final int downloadCapMb;
  final int offlineMaxStorageBytes;
  final bool wifiOnlyDownloads;
  final bool autoDownloadStarred;
  final String? downloadsCustomRootUri;
  final String? downloadsCustomRootLabel;
  final bool keepScreenOnWhilePlaying;
  final bool checkUpdatesEnabled;
  final String? dismissedUpdateVersion;
  final int? lastUpdateCheckMs;
  final bool wakeLockEnabled;
  final bool desktopCustomTitleBar;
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
  final bool expandedShowAudioSpecs;
  final bool expandedShowBottomBar;
  final bool expandedShowSidePanel;
  final String expandedDefaultPanelTab;
  final bool expandedShowVisualizer;
  final String sessionDeviceId;
  final String sessionDeviceName;
  final bool loaded;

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
    AppAccent? accent,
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
    String? audioDeviceId,
    EqualizerConfig? equalizerConfig,
    int? crossfadeSeconds,
    bool? adaptiveQuality,
    NetworkCondition? networkCondition,
    bool? autoExtendEnabled,
    double? volume,
    int? downloadCapMb,
    int? offlineMaxStorageBytes,
    bool? wifiOnlyDownloads,
    bool? autoDownloadStarred,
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
    bool? expandedShowAudioSpecs,
    bool? expandedShowBottomBar,
    bool? expandedShowSidePanel,
    String? expandedDefaultPanelTab,
    bool? expandedShowVisualizer,
    String? sessionDeviceId,
    String? sessionDeviceName,
    bool? loaded,
  }) => SettingsState(
    themeMode: themeMode ?? this.themeMode,
    accent: accent ?? this.accent,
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
    audioDeviceId: audioDeviceId ?? this.audioDeviceId,
    equalizerConfig: equalizerConfig ?? this.equalizerConfig,
    crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
    adaptiveQuality: adaptiveQuality ?? this.adaptiveQuality,
    networkCondition: networkCondition ?? this.networkCondition,
    autoExtendEnabled: autoExtendEnabled ?? this.autoExtendEnabled,
    volume: volume ?? this.volume,
    downloadCapMb: downloadCapMb ?? this.downloadCapMb,
    offlineMaxStorageBytes:
        offlineMaxStorageBytes ?? this.offlineMaxStorageBytes,
    wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
    autoDownloadStarred: autoDownloadStarred ?? this.autoDownloadStarred,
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
    expandedShowAudioSpecs:
        expandedShowAudioSpecs ?? this.expandedShowAudioSpecs,
    expandedShowBottomBar: expandedShowBottomBar ?? this.expandedShowBottomBar,
    expandedShowSidePanel: expandedShowSidePanel ?? this.expandedShowSidePanel,
    expandedDefaultPanelTab:
        expandedDefaultPanelTab ?? this.expandedDefaultPanelTab,
    expandedShowVisualizer:
        expandedShowVisualizer ?? this.expandedShowVisualizer,
    sessionDeviceId: sessionDeviceId ?? this.sessionDeviceId,
    sessionDeviceName: sessionDeviceName ?? this.sessionDeviceName,
    loaded: loaded ?? this.loaded,
  );
}

class SettingsNotifier extends Notifier<SettingsState> {
  static const _kTheme = 'appearance.theme';
  static const _kSessionDeviceId = 'sessions.deviceId';
  static const _kSessionDeviceName = 'sessions.deviceName';
  static const _kAccent = 'appearance.accent';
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
  static const _kAudioDeviceId = 'playback.audioDeviceId';
  static const _kEqualizerConfig = 'playback.equalizerConfig';
  static const _kCrossfadeSeconds = 'playback.crossfadeSeconds';
  static const _kAdaptiveQuality = 'playback.adaptiveQuality';
  static const _kNetworkCondition = 'playback.networkCondition';
  static const _kAutoExtend = 'playback.autoExtend';
  static const _kVolume = 'playback.volume';
  static const _kDownloadCapMb = 'downloads.capMb';
  static const _kOfflineMaxStorageBytes = 'downloads.offlineMaxStorageBytes';
  static const _kWifiOnlyDownloads = 'downloads.wifiOnly';
  static const _kAutoDownloadStarred = 'downloads.autoDownloadStarred';
  static const _kDownloadsCustomRootUri = 'downloads_custom_root_uri';
  static const _kDownloadsCustomRootLabel = 'downloads_custom_root_label';
  static const _kKeepScreenOnWhilePlaying = 'playback.keepScreenOnWhilePlaying';
  static const _kCheckUpdatesEnabled = 'updates.checkEnabled';
  static const _kDismissedUpdateVersion = 'updates.dismissedVersion';
  static const _kLastUpdateCheckMs = 'updates.lastCheckMs';
  static const _kWakeLock = 'desktop.wakeLock';
  static const _kDesktopCustomTitleBar = 'desktop_custom_title_bar';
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
  static const _kExpandedShowAudioSpecs = 'player.expandedShowAudioSpecs';
  static const _kExpandedShowBottomBar = 'player.expandedShowBottomBar';
  static const _kExpandedShowSidePanel = 'player.expandedShowSidePanel';
  static const _kExpandedDefaultPanelTab = 'player.expandedDefaultPanelTab';
  static const _kExpandedShowVisualizer = 'player.expandedShowVisualizer';

  bool _hasLiveNetworkCondition = false;
  bool _hasUserVolume = false;
  void Function(double)? _onVolumeLoaded;
  void Function(SettingsState)? _onPlaybackSettingsLoaded;
  void Function(SettingsState)? _onDownloadSettingsLoaded;

  void registerVolumeSync(void Function(double)? cb) {
    _onVolumeLoaded = cb;
  }

  void registerPlaybackSettingsSync(void Function(SettingsState)? cb) {
    _onPlaybackSettingsLoaded = cb;
  }

  void registerDownloadSettingsSync(void Function(SettingsState)? cb) {
    _onDownloadSettingsLoaded = cb;
  }

  @override
  SettingsState build() {
    unawaited(_load());
    return const SettingsState();
  }

  Future<void> _load() async {
    final db = ref.read(appDatabaseProvider);
    final map = await db.loadAllSettings();
    if (!ref.mounted) return;
    final volRaw = double.tryParse(map[_kVolume] ?? '') ?? 1.0;
    final rgPreAmpRaw = double.tryParse(map[_kReplayGainPreAmp] ?? '') ?? 0.0;
    final capMbRaw = int.tryParse(map[_kDownloadCapMb] ?? '') ?? 4096;
    final offlineMaxBytesRaw =
        int.tryParse(map[_kOfflineMaxStorageBytes] ?? '') ?? 0;
    final rawAudioDeviceId = (map[_kAudioDeviceId] ?? '').trim();
    final crossfadeRaw =
        (int.tryParse(map[_kCrossfadeSeconds] ?? '') ?? 0).clamp(0, 12);
    EqualizerConfig parsedEq = const EqualizerConfig.flat();
    final rawEq = map[_kEqualizerConfig];
    if (rawEq != null && rawEq.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawEq);
        if (decoded is Map<String, dynamic>) {
          parsedEq = EqualizerConfig.fromJson(decoded);
        }
      } catch (_) {}
    }
    final rawDismissedUpdate = (map[_kDismissedUpdateVersion] ?? '').trim();
    final lastUpdateCheckRaw = int.tryParse(map[_kLastUpdateCheckMs] ?? '');
    final displayRaw = int.tryParse(map[_kDiscordDisplay] ?? '') ?? 0;
    final activityRaw = int.tryParse(map[_kDiscordActivityType] ?? '') ?? 2;
    final rawClientId = (map[_kDiscordClientId] ?? '').trim();
    final accent = AppAccent.fromId(map[_kAccent]);
    final dynamicAppIcon = map[_kDynamicAppIcon] == 'true';
    final panelWidthRaw = double.tryParse(map[_kRightPanelWidth] ?? '') ?? 340.0;
    final rawExpandedLayout = (map[_kExpandedPlayerLayout] ?? '').trim();
    final rawExpandedTab = (map[_kExpandedDefaultPanelTab] ?? '').trim();
    final rawCustomRootUri = (map[_kDownloadsCustomRootUri] ?? '').trim();
    final rawCustomRootLabel = (map[_kDownloadsCustomRootLabel] ?? '').trim();
    var sessionDeviceId = (map[_kSessionDeviceId] ?? '').trim();
    if (sessionDeviceId.isEmpty) {
      sessionDeviceId = generateSessionDeviceId();
      unawaited(_persistSetting(_kSessionDeviceId, sessionDeviceId));
    }
    final rawSessionDeviceName = (map[_kSessionDeviceName] ?? '').trim();
    final sessionDeviceName = rawSessionDeviceName.isEmpty
        ? defaultSessionDeviceName()
        : rawSessionDeviceName;
    state = SettingsState(
      themeMode: AppThemeMode.fromId(map[_kTheme]),
      accent: accent,
      dynamicAppIcon: dynamicAppIcon,
      ambienceStyle: AmbienceStyle.fromId(map[_kAmbience]),
      audioQuality: AudioQualityPreset.fromId(map[_kQuality]),
      mobileAudioQuality: map.containsKey(_kMobileQuality)
          ? AudioQualityPreset.fromId(map[_kMobileQuality])
          : AudioQualityPreset.opus192,
      serverTranscodeProfile: TranscodeProfileSelection.tryDecode(
        map[_kServerTranscodeProfile],
      ),
      mobileServerTranscodeProfile: TranscodeProfileSelection.tryDecode(
        map[_kMobileServerTranscodeProfile],
      ),
      replayGainMode: ReplayGainMode.fromId(map[_kReplayGain]),
      replayGainPreAmpDb: rgPreAmpRaw.isFinite
          ? rgPreAmpRaw.clamp(-6.0, 6.0).toDouble()
          : 0.0,
      gaplessEnabled: map[_kGapless] != 'false',
      audioDeviceId: rawAudioDeviceId.isEmpty ? 'auto' : rawAudioDeviceId,
      equalizerConfig: parsedEq,
      crossfadeSeconds: crossfadeRaw,
      adaptiveQuality: map[_kAdaptiveQuality] == 'true',
      networkCondition: _hasLiveNetworkCondition
          ? state.networkCondition
          : NetworkCondition.fromId(map[_kNetworkCondition]),
      autoExtendEnabled: map[_kAutoExtend] == 'true',
      volume: _hasUserVolume ? state.volume : volRaw.clamp(0.0, 1.0),
      downloadCapMb: capMbRaw < 0 ? 0 : capMbRaw,
      offlineMaxStorageBytes: offlineMaxBytesRaw < 0 ? 0 : offlineMaxBytesRaw,
      wifiOnlyDownloads: map[_kWifiOnlyDownloads] == 'true',
      autoDownloadStarred: map[_kAutoDownloadStarred] == 'true',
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
      showDesktopTopSearchBar: map[_kShowDesktopTopSearchBar] != 'false',
      libraryTableView: map[_kLibraryTableView] == 'true',
      rightPanelOpen: map[_kRightPanelOpen] == 'true',
      rightPanelWidth: panelWidthRaw.isFinite
          ? panelWidthRaw.clamp(200.0, 800.0).toDouble()
          : 340.0,
      expandedPlayerLayout: rawExpandedLayout == 'docked_specs'
          ? 'docked_specs'
          : 'immersive',
      expandedShowAudioSpecs: map[_kExpandedShowAudioSpecs] != 'false',
      expandedShowBottomBar: map[_kExpandedShowBottomBar] == 'true',
      expandedShowSidePanel: map[_kExpandedShowSidePanel] != 'false',
      expandedDefaultPanelTab:
          rawExpandedTab == 'queue' ? 'queue' : 'lyrics',
      expandedShowVisualizer: map[_kExpandedShowVisualizer] == 'true',
      sessionDeviceId: sessionDeviceId,
      sessionDeviceName: sessionDeviceName,
      loaded: true,
    );
    unawaited(
      AppIconService.syncLauncherIcon(
        enabled: dynamicAppIcon,
        accent: accent,
      ),
    );
    _onVolumeLoaded?.call(state.volume);
    _onPlaybackSettingsLoaded?.call(state);
    _onDownloadSettingsLoaded?.call(state);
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
          await _persistSetting(_kDownloadsCustomRootUri, resolved.uri);
          await _persistSetting(_kDownloadsCustomRootLabel, resolved.label);
        }
      }());
    }
  }

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await ref.read(appDatabaseProvider).setSetting(_kTheme, mode.id);
  }

  Future<void> setAccent(AppAccent accent) async {
    state = state.copyWith(accent: accent);
    await ref.read(appDatabaseProvider).setSetting(_kAccent, accent.id);
    if (!ref.mounted) return;
    if (state.dynamicAppIcon) {
      await AppIconService.syncLauncherIcon(enabled: true, accent: accent);
    }
  }

  Future<void> setDynamicAppIcon(bool enabled) async {
    state = state.copyWith(dynamicAppIcon: enabled);
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kDynamicAppIcon, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await AppIconService.syncLauncherIcon(
      enabled: enabled,
      accent: state.accent,
    );
  }

  Future<void> setAmbienceStyle(AmbienceStyle style) async {
    state = state.copyWith(ambienceStyle: style);
    await ref.read(appDatabaseProvider).setSetting(_kAmbience, style.id);
  }

  Future<void> setAudioQuality(AudioQualityPreset preset) async {
    state = state.copyWith(
      audioQuality: preset,
      clearServerTranscodeProfile: true,
    );
    final db = ref.read(appDatabaseProvider);
    await db.setSetting(_kQuality, preset.id);
    await db.deleteSetting(_kServerTranscodeProfile);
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
    await ref.read(appDatabaseProvider).setSetting(_kReplayGain, mode.id);
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).applyPlaybackPreferences();
  }

  Future<void> setReplayGainPreAmpDb(double db) async {
    final clamped = db.isFinite ? db.clamp(-6.0, 6.0).toDouble() : 0.0;
    state = state.copyWith(replayGainPreAmpDb: clamped);
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kReplayGainPreAmp, clamped.toStringAsFixed(1));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).applyPlaybackPreferences();
  }

  Future<void> setGaplessEnabled(bool enabled) async {
    state = state.copyWith(gaplessEnabled: enabled);
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kGapless, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).applyPlaybackPreferences();
  }

  Future<void> setAudioDeviceId(String deviceId) async {
    final normalized = deviceId.trim().isEmpty ? 'auto' : deviceId.trim();
    state = state.copyWith(audioDeviceId: normalized);
    await _persistSetting(_kAudioDeviceId, normalized);
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setAudioDevice(normalized);
  }

  Future<void> setSessionDeviceName(String name) async {
    final trimmed = name.trim();
    final effective = trimmed.isEmpty ? defaultSessionDeviceName() : trimmed;
    state = state.copyWith(sessionDeviceName: effective);
    await _persistSetting(_kSessionDeviceName, trimmed);
  }

  Future<void> setEqualizerConfig(EqualizerConfig config) async {
    state = state.copyWith(equalizerConfig: config);
    await _persistSetting(_kEqualizerConfig, jsonEncode(config.toJson()));
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setEqualizer(config);
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final clamped = seconds.clamp(0, 12);
    state = state.copyWith(crossfadeSeconds: clamped);
    await _persistSetting(_kCrossfadeSeconds, '$clamped');
    if (!ref.mounted) return;
    await ref.read(playbackControllerProvider).setCrossfadeSeconds(clamped);
  }

  Future<void> setAdaptiveQuality(bool enabled) async {
    state = state.copyWith(adaptiveQuality: enabled);
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kAdaptiveQuality, enabled ? 'true' : 'false');
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setNetworkCondition(NetworkCondition condition) async {
    _hasLiveNetworkCondition = true;
    state = state.copyWith(networkCondition: condition);
    if (condition != NetworkCondition.offline) {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_kNetworkCondition, condition.id);
    }
    if (!ref.mounted) return;
    await ref
        .read(playbackControllerProvider)
        .applyPlaybackPreferences(qualityChanged: true);
  }

  Future<void> setAutoExtendEnabled(bool enabled) async {
    state = state.copyWith(autoExtendEnabled: enabled);
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kAutoExtend, enabled ? 'true' : 'false');
  }

  Future<void> setVolume(double volume01) async {
    _hasUserVolume = true;
    final clamped = volume01.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    await ref
        .read(appDatabaseProvider)
        .setSetting(_kVolume, clamped.toStringAsFixed(2));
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
    if (normalized > 0) {
      await ref.read(downloadManagerProvider).enforceStorageCap();
    }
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
      ref.read(appDatabaseProvider).setSetting(key, value);

  Future<void> setWakeLockEnabled(bool enabled) async {
    state = state.copyWith(wakeLockEnabled: enabled);
    await _persistSetting(_kWakeLock, enabled ? 'true' : 'false');
  }

  Future<void> setDesktopCustomTitleBar(bool enabled) async {
    state = state.copyWith(desktopCustomTitleBar: enabled);
    await _persistSetting(_kDesktopCustomTitleBar, enabled ? 'true' : 'false');
    unawaited(DesktopWindow.setFrameless(enabled));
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
    await _persistSetting(_kShowDesktopTopSearchBar, v ? 'true' : 'false');
  }

  Future<void> setLibraryTableView(bool v) async {
    state = state.copyWith(libraryTableView: v);
    await _persistSetting(_kLibraryTableView, v ? 'true' : 'false');
  }

  Future<void> setRightPanelOpen(bool v) async {
    state = state.copyWith(rightPanelOpen: v);
    await _persistSetting(_kRightPanelOpen, v ? 'true' : 'false');
  }

  Future<void> setRightPanelWidth(double v) async {
    final clamped = v.isFinite ? v.clamp(200.0, 800.0).toDouble() : 340.0;
    state = state.copyWith(rightPanelWidth: clamped);
    await _persistSetting(_kRightPanelWidth, clamped.toStringAsFixed(1));
  }

  Future<void> setExpandedPlayerLayout(String v) async {
    final normalized = v == 'docked_specs' ? 'docked_specs' : 'immersive';
    state = state.copyWith(expandedPlayerLayout: normalized);
    await _persistSetting(_kExpandedPlayerLayout, normalized);
  }

  Future<void> setExpandedShowAudioSpecs(bool v) async {
    state = state.copyWith(expandedShowAudioSpecs: v);
    await _persistSetting(_kExpandedShowAudioSpecs, v ? 'true' : 'false');
  }

  Future<void> setExpandedShowBottomBar(bool v) async {
    state = state.copyWith(expandedShowBottomBar: v);
    await _persistSetting(_kExpandedShowBottomBar, v ? 'true' : 'false');
  }

  Future<void> setExpandedShowSidePanel(bool v) async {
    state = state.copyWith(expandedShowSidePanel: v);
    await _persistSetting(_kExpandedShowSidePanel, v ? 'true' : 'false');
  }

  Future<void> setExpandedDefaultPanelTab(String v) async {
    final normalized = v == 'queue' ? 'queue' : 'lyrics';
    state = state.copyWith(expandedDefaultPanelTab: normalized);
    await _persistSetting(_kExpandedDefaultPanelTab, normalized);
  }

  Future<void> setExpandedShowVisualizer(bool v) async {
    state = state.copyWith(expandedShowVisualizer: v);
    await _persistSetting(_kExpandedShowVisualizer, v ? 'true' : 'false');
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);

@immutable
class ServersState {
  const ServersState({
    this.servers = const [],
    this.activeServer,
    this.loaded = false,
    this.reachable = true,
    this.scanStatus,
  });

  final List<ServerConfig> servers;
  final ServerConfig? activeServer;
  final bool loaded;
  final bool reachable;
  final ScanStatus? scanStatus;

  ServersState copyWith({
    List<ServerConfig>? servers,
    ServerConfig? activeServer,
    bool clearActive = false,
    bool? loaded,
    bool? reachable,
    ScanStatus? scanStatus,
    bool clearScan = false,
  }) => ServersState(
    servers: servers ?? this.servers,
    activeServer: clearActive ? null : (activeServer ?? this.activeServer),
    loaded: loaded ?? this.loaded,
    reachable: reachable ?? this.reachable,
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
  bool _reloadRequested = false;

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
    final key =
        '${srv.id}|${srv.baseUrl}|${srv.authMode.id}|${srv.username}|${srv.credential}';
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
    );
    _startReachabilityMonitor();
    if (switched) {
      await ref.read(playbackControllerProvider).onServerSwitched();
      if (!ref.mounted) return;
    }
    if (active != null) {
      unawaited(refreshActiveStatus(fullProbe: true));
      unawaited(
        ref
            .read(playbackControllerProvider)
            .loadServerQueueFromServer(force: switched),
      );
    }
  }

  void _startReachabilityMonitor() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(refreshActiveStatus(fullProbe: false)),
    );
  }

  Future<ServerConfig> _applyProbeToServer(
    ServerConfig srv,
    ServerProbeResult probe,
  ) {
    final nextExts = probe.extensions.isNotEmpty
        ? probe.extensions
        : (probe.openSubsonic ? const <OpenSubsonicExtension>[] : srv.extensions);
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
            : (nextExts.isEmpty ? srv.onzokuVersion : ''),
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
    final inflight = _pendingRefresh;
    if (inflight != null) return inflight;
    final next = _doRefreshActiveStatus(fullProbe: fullProbe).whenComplete(() {
      _pendingRefresh = null;
    });
    _pendingRefresh = next;
    return next;
  }

  Future<void> _doRefreshActiveStatus({required bool fullProbe}) async {
    final srv = state.activeServer;
    if (srv == null) return;
    final wasReachable = state.reachable;
    final logger = ref.read(appLoggerProvider);
    final client = _clientForProbe(srv, logger);
    final needsFullProbe =
        fullProbe || !wasReachable || _probedServerId != srv.id;

    try {
      if (!needsFullProbe) {
        await client.ping();
        if (!ref.mounted || state.activeServer?.id != srv.id) return;
        if (!state.reachable) {
          state = state.copyWith(reachable: true);
        }
        return;
      }

      final probe = await client.probeServer();
      if (!ref.mounted || state.activeServer?.id != srv.id) return;
      _probedServerId = srv.id;
      final latestSrv = state.activeServer!;
      final updated = await _applyProbeToServer(latestSrv, probe);
      if (!ref.mounted || state.activeServer?.id != srv.id) return;
      final metaChanged = _serverMetadataChanged(latestSrv, updated);
      if (metaChanged) {
        final db = ref.read(appDatabaseProvider);
        await db.upsertServer(updated);
        if (!ref.mounted || state.activeServer?.id != srv.id) return;
        ref.read(serverCacheProvider).invalidatePrefix(updated.id, 'lyrics::');
        ref.read(serverCacheProvider).invalidate(updated.id, 'supportsUpload');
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
      state = state.copyWith(reachable: true, scanStatus: scan);
      if (!wasReachable) {
        logger.info('[servers] Server "${srv.name}" is reachable again');
      }
    } on SubsonicException catch (e) {
      if (e.isNetworkError && ref.mounted) {
        if (state.activeServer?.id != srv.id) return;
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
    final prevId = state.activeServer?.id;
    final prevBaseUrl = state.activeServer?.baseUrl;
    final normalized = draft.copyWith(
      baseUrl: normalizeServerUrl(draft.baseUrl),
    );
    final logger = ref.read(appLoggerProvider);
    final client = SubsonicClient(normalized, logger: logger);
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
    if (!ref.mounted) return verified;
    if (prevId != null && prevId != verified.id) {
      ref.read(serverCacheProvider).invalidateServer(prevId);
    }
    clearSessionTokenCache(verified.id);
    ref.read(serverCacheProvider).invalidateServer(verified.id);
    ref.read(lyricsSelectionProvider.notifier).clear();
    ref.read(lyricsTimingOffsetProvider.notifier).reset();
    logger.info(
      '[servers] Connected to "${verified.name}" (${verified.serverType} ${verified.serverVersion})',
    );
    if (reload) {
      await load(force: true);
      if (!ref.mounted) return verified;
    }
    if (prevId == verified.id && prevBaseUrl != verified.baseUrl) {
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
    if (target != null) {
      final probeClient = SubsonicClient(target, logger: logger);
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
    ref.read(lyricsTimingOffsetProvider.notifier).reset();
    await load(force: true);
  }

  Future<void> removeServer(String serverId) async {
    final existing = state.servers.where((s) => s.id == serverId).firstOrNull;
    final label = existing != null ? '"${existing.name}" ($serverId)' : serverId;
    final db = ref.read(appDatabaseProvider);
    await db.deleteServer(serverId);
    clearSessionTokenCache(serverId);
    if (!ref.mounted) return;
    ref.read(serverCacheProvider).invalidateServer(serverId);
    ref.read(appLoggerProvider).info('[servers] Removed server $label');
    await load(force: true);
  }
}

final serversProvider = NotifierProvider<ServersNotifier, ServersState>(
  ServersNotifier.new,
);

final activeServerProvider = Provider<ServerConfig?>(
  (ref) => ref.watch(serversProvider.select((s) => s.activeServer)),
);

final subsonicClientProvider = Provider<SubsonicClient?>((ref) {
  final srv = ref.watch(activeServerProvider);
  if (srv == null) return null;
  final extFormPost = ref.watch(settingsProvider.select((s) => s.extFormPost));
  final client = SubsonicClient(
    srv,
    preferFormPost: extFormPost && srv.supportsExtension('formPost'),
    logger: ref.read(appLoggerProvider),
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

/// Shared playlists provider so Home and Library reuse the same playlist fetch.
final playlistsProvider = FutureProvider<List<Playlist>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<List<Playlist>>(srv.id, 'playlists');
  if (cached != null) return cached;

  final playlists = await _withRetries(() => client.getPlaylists());
  cache.set(srv.id, 'playlists', playlists);
  return playlists;
});

/// Standalone starred items provider so Home and other screens can watch
/// starred tracks/albums/artists without triggering unpaginated `getArtists()`.
final starredProvider = FutureProvider<SearchResult>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const SearchResult();
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<SearchResult>(srv.id, 'starred');
  if (cached != null) return cached;

  final starred = await _withRetries(() => client.getStarred2());
  cache.set(srv.id, 'starred', starred);
  return starred;
});

final homeFeedProvider = FutureProvider<HomeFeedData>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const HomeFeedData();
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<HomeFeedData>(srv.id, 'homeFeed');
  if (cached != null) return cached;

  try {
    final playlistsFuture = ref.watch(playlistsProvider.future);
    final results = await _withRetries(() async {
      final fHero = client
          .getRandomSongs(size: 10)
          .catchError((_) => const <Track>[]);
      final fRecent = client.getAlbumList2(type: 'recent', size: 15);
      final fFreq = client.getAlbumList2(type: 'frequent', size: 15);
      final fNew = client.getAlbumList2(type: 'newest', size: 15);
      final fRand = client.getAlbumList2(type: 'random', size: 15);
      return (
        await fHero,
        await fRecent,
        await fFreq,
        await fNew,
        await fRand,
        await playlistsFuture,
      );
    });
    final data = HomeFeedData(
      heroSongs: results.$1,
      recent: results.$2,
      frequent: results.$3,
      newest: results.$4,
      random: results.$5,
      playlists: results.$6,
    );
    cache.set(srv.id, 'homeFeed', data);
    return data;
  } catch (e) {
    ref.read(appLoggerProvider).error('Home fetch failed: $e');
    rethrow;
  }
});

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
}

final libraryOverviewProvider = FutureProvider<LibraryOverviewData>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const LibraryOverviewData();
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<LibraryOverviewData>(srv.id, 'libraryOverview');
  if (cached != null) return cached;

  try {
    final playlistsFuture = ref.watch(playlistsProvider.future);
    final starredFuture = ref.watch(starredProvider.future);
    final data = await _withRetries(() async {
      final (albums, artists, playlists, starred) = await (
        client.getAlbumList2(type: 'alphabeticalByName', size: 80),
        client.getArtists(),
        playlistsFuture,
        starredFuture,
      ).wait;
      return LibraryOverviewData(
        albums: albums,
        artists: artists,
        playlists: playlists,
        starred: starred,
      );
    });
    cache.set(srv.id, 'libraryOverview', data);
    return data;
  } catch (e) {
    ref.read(appLoggerProvider).error('Library fetch failed: $e');
    rethrow;
  }
});

@immutable
class AlbumDetailBundle {
  const AlbumDetailBundle({required this.album, required this.info});
  final Album album;
  final AlbumInfo info;
}

final albumDetailProvider = FutureProvider.family<AlbumDetailBundle, String>(
  (ref, albumId) async {
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    if (srv == null || client == null) {
      throw const SubsonicException(code: 0, message: 'No active server');
    }
    final cache = ref.read(serverCacheProvider);
    final key = 'album::$albumId';
    final cached = cache.get<AlbumDetailBundle>(srv.id, key);
    if (cached != null) return cached;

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
    cache.set(srv.id, key, bundle);
    return bundle;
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
      top = await client.getTopSongs(artist.name, count: 10);
    } on SubsonicException {
      // Optional top tracks endpoint.
    }
    final bundle = ArtistDetailBundle(artist: artist, info: info, topSongs: top);
    cache.set(srv.id, key, bundle);
    return bundle;
  },
);

final playlistDetailProvider = FutureProvider.family<Playlist, String>(
  (ref, playlistId) async {
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    if (srv == null || client == null) {
      throw const SubsonicException(code: 0, message: 'No active server');
    }
    final cache = ref.read(serverCacheProvider);
    final key = 'playlist::$playlistId';
    final cached = cache.get<Playlist>(srv.id, key);
    if (cached != null) return cached;

    final pl = await _withRetries(() => client.getPlaylist(playlistId));
    cache.set(srv.id, key, pl);
    return pl;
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
  if (srv == null || client == null || query.isEmpty) return const SearchResult();
  return _withRetries(() => client.search3(query));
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

/// True when the OS reports no active network interface (`ConnectivityResult.none`).
final isDeviceOfflineProvider = Provider<bool>(
  (ref) => ref.watch(
    settingsProvider.select(
      (s) => s.networkCondition == NetworkCondition.offline,
    ),
  ),
);

/// Platform audio engine provider; overridden with `FakePlayerService` in tests.
final playerServiceProvider = Provider<PlayerService>((ref) {
  final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  final service = isMobile
      ? MobileAudioPlayerService(
          getActiveServer: () => ref.read(activeServerProvider),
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
    if (ref.read(settingsProvider).networkCondition != next) {
      unawaited(ref.read(settingsProvider.notifier).setNetworkCondition(next));
    }
    if (next == NetworkCondition.wifi) {
      final dm = ref.read(downloadManagerProvider);
      if (dm.state.waitingForWifi) {
        unawaited(dm.resumeIfNetworkAllows());
      }
    } else if (next == NetworkCondition.cellular) {
      final dm = ref.read(downloadManagerProvider);
      if (!ref.read(settingsProvider).wifiOnlyDownloads &&
          dm.state.waitingForWifi) {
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

  Future<void> toggleFavoriteById(String trackId) async {
    if (!ref.mounted || trackId.isEmpty) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final current = ref.read(playbackControllerProvider).state.currentTrack;
    final wasStarred = current?.id == trackId && current!.starred.isNotEmpty;
    try {
      if (wasStarred) {
        await client.unstar(id: trackId);
      } else {
        await client.star(id: trackId);
      }
    } catch (e) {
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
      isOffline: () =>
          !ref.mounted || ref.read(subsonicClientProvider) == null,
      onToggleFavorite: toggleFavoriteById,
      onStartMix: startSimilarMixById,
      getCurrentTrackId: () => ref.mounted
          ? ref.read(playbackControllerProvider).state.currentTrack?.id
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
      isOffline: () =>
          !ref.mounted || ref.read(subsonicClientProvider) == null,
      playbackStateStream: ctrl.stream,
      logger: logger,
    );
    carplay.init();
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
    getQualityPreset: () {
      final s = ref.read(settingsProvider);
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        return s.mobileAudioQuality;
      }
      return s.audioQuality;
    },
    getServerTranscodeProfile: () {
      final s = ref.read(settingsProvider);
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        return s.mobileServerTranscodeProfile;
      }
      return s.serverTranscodeProfile;
    },
    getMobileServerTranscodeProfile: () =>
        ref.read(settingsProvider).mobileServerTranscodeProfile,
    getCapMb: () {
      final s = ref.read(settingsProvider);
      return s.offlineMaxStorageBytes > 0 ? 0 : s.downloadCapMb;
    },
    maxStorageBytes: initialSettings.offlineMaxStorageBytes,
    wifiOnlyDownloads: initialSettings.wifiOnlyDownloads,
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

  if (!initialSettings.loaded) {
    settingsNotifier.registerDownloadSettingsSync(syncDownloadPolicy);
  }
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

final playbackControllerProvider = Provider<PlaybackController>((ref) {
  final player = ref.watch(playerServiceProvider);
  final cast = ref.watch(castControllerProvider);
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
        ref.read(downloadManagerProvider).state.localAudioPath(trackId),
    getLocalCoverPath: (track) =>
        ref.read(downloadManagerProvider).state.localCoverPathFor(
          track.coverArt.isNotEmpty ? track.coverArt : track.id,
        ),
    prefetchCoverArt: (uri, sizeBucket) =>
        ref.read(coverDiskCacheProvider).prefetch(uri, sizeBucket),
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
    logger: ref.read(appLoggerProvider),
  );
  final initialSettings = ref.read(settingsProvider);
  final settingsNotifier = ref.read(settingsProvider.notifier);
  void onVolumeLoaded(double vol) => unawaited(ctrl.setVolume(vol));
  void onPlaybackSettingsLoaded(SettingsState s) {
    unawaited(ctrl.setAudioDevice(s.audioDeviceId));
    unawaited(ctrl.setEqualizer(s.equalizerConfig));
    unawaited(ctrl.setCrossfadeSeconds(s.crossfadeSeconds));
  }

  if (initialSettings.loaded) {
    unawaited(ctrl.setVolume(initialSettings.volume));
    onPlaybackSettingsLoaded(initialSettings);
  } else {
    settingsNotifier.registerVolumeSync(onVolumeLoaded);
    settingsNotifier.registerPlaybackSettingsSync(onPlaybackSettingsLoaded);
  }
  ref.onDispose(() {
    settingsNotifier.registerVolumeSync(null);
    settingsNotifier.registerPlaybackSettingsSync(null);
    unawaited(ctrl.dispose());
  });
  return ctrl;
});

final sharedSessionControllerProvider = Provider<SharedSessionController>((ref) {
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
    getAudioOutputs: () => toSessionAudioOutputs(playback.audioDevices),
    getActiveOutputId: () => playback.selectedAudioDeviceId,
    deviceId: initialDeviceId,
    deviceName: initialDeviceName,
    logger: ref.read(appLoggerProvider),
  );

  playback.attachSharedSession(ctrl);
  ctrl.syncServer(ref.read(activeServerProvider));

  ref.listen<ServerConfig?>(activeServerProvider, (_, next) {
    ctrl.syncServer(next);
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

  ref.onDispose(() {
    unawaited(audioDevicesSub.cancel());
    playback.attachSharedSession(null);
    ctrl.dispose();
  });

  return ctrl;
});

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

/// Structured lyrics (v2 enhanced when supported & enabled) cached per `(server, trackId, mode)`
/// with offline downloaded-track and public-share fallbacks.
final trackLyricsProvider =
    FutureProvider.family<List<StructuredLyrics>, String>((ref, trackId) async {
  if (trackId.isEmpty) return const [];
  final srv = ref.watch(activeServerProvider);
  final share = ref.watch(publicShareSessionProvider);
  final lyricsFlags = ref.watch(
    settingsProvider.select((s) => (s.extSongLyrics, s.extSongLyricsV2)),
  );
  final offlineEntry = ref.watch(
    downloadsProvider.select(
      (d) => srv != null && d.serverId == srv.id ? d.tracks[trackId] : null,
    ),
  );
  final offlineJson = offlineEntry?.lyricsJson;
  final offlineLyrics = (offlineJson != null && offlineJson.isNotEmpty)
      ? (offlineEntry?.decodeLyrics() ?? const [])
      : const <StructuredLyrics>[];

  final logger = ref.read(appLoggerProvider);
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

  final offlineHasWordSync = offlineLyrics.any((l) => l.hasCues);
  if (offlineLyrics.isNotEmpty && (!useEnhanced || offlineHasWordSync)) {
    return offlineLyrics;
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
    cache.set(
      srv.id,
      key,
      res,
      ttl: storedOnlyFallback ? const Duration(seconds: 20) : null,
    );
    if (res.isNotEmpty &&
        offlineEntry != null &&
        (!storedOnlyFallback || offlineLyrics.isEmpty)) {
      unawaited(
        ref.read(appDatabaseProvider).updateDownloadLyricsJson(
              srv.id,
              trackId,
              jsonEncode([for (final l in res) l.toJson()]),
            ),
      );
    }
    return res.isNotEmpty ? res : offlineLyrics;
  } on SubsonicException catch (e) {
    logger.warn('[lyrics] Fetch failed track=$trackId: $e');
    return offlineLyrics;
  } catch (e) {
    logger.error('[lyrics] Unexpected fetch error track=$trackId: $e');
    final row = await ref
        .read(appDatabaseProvider)
        .getDownloadedTrack(srv.id, trackId);
    if (row != null && (row.lyricsJson ?? '').isNotEmpty) {
      return OfflineTrackEntry(
        track: Track(id: trackId, title: ''),
        status: DownloadTaskStatus.completed,
        localPath: row.localPath,
        coverPath: row.coverPath,
        lyricsJson: row.lyricsJson,
        qualityPreset: row.qualityPreset,
        format: row.format,
        bitRate: row.bitRate,
        fileBytes: row.fileBytes,
        bytesReceived: row.bytesReceived,
        totalBytes: row.totalBytes,
        addedAt: row.addedAt,
        lastPlayedAt: row.lastPlayedAt,
      ).decodeLyrics();
    }
    return offlineLyrics;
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

/// Daily deterministic Quick Picks row: tries Onzoku's server-side `getQuickPicks`
/// first when connected to Onzoku, falling back cleanly to local generation.
final quickPicksProvider = FutureProvider<List<QuickPick>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  final cache = ref.read(serverCacheProvider);
  final cached = cache.get<List<QuickPick>>(srv.id, 'quickPicks');
  if (cached != null) return cached;

  final logger = ref.read(appLoggerProvider);
  if (srv.isOnzoku) {
    try {
      final serverPicks = await client.getOnzokuQuickPicks();
      if (!ref.mounted) return const [];
      if (serverPicks.isNotEmpty) {
        cache.set(srv.id, 'quickPicks', serverPicks);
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
    pool = await client.getRandomSongs(size: 60);
  } on SubsonicException {
    // Offline/empty fallback handled below.
  } catch (_) {
    // Offline/empty fallback handled below.
  }
  if (!ref.mounted) return const [];
  final picks = buildQuickPicks(
    recent: home.recent,
    frequent: home.frequent,
    newest: home.newest,
    poolTracks: pool,
    day: DateTime.now(),
    serverId: srv.id,
    username: srv.username,
  );
  if (picks.isNotEmpty) {
    cache.set(srv.id, 'quickPicks', picks);
  }
  return picks;
});

/// Existing shares for the active user.
final sharesProvider = FutureProvider<List<ShareInfo>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  try {
    return await client.getShares();
  } on SubsonicException {
    return const [];
  }
});

/// Music folders for target upload selection.
final musicFoldersProvider = FutureProvider<List<MusicFolder>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  try {
    return await client.getMusicFolders();
  } on SubsonicException {
    return const [];
  }
});

/// Cached per-server capability check for `upload.view`.
final uploadSupportedProvider = FutureProvider<bool>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return false;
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
      try {
        final res = await client.listOnzokuTranscodeProfiles();
        return res.profiles.where((p) => p.enabled).toList(growable: false);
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
  try {
    return await client.getOnzokuUploadLibrary();
  } on SubsonicException {
    return null;
  }
});

/// Admin-only list of per-user upload libraries on Onzoku (`owner.isNotEmpty`).
final onzokuAdminLibrariesProvider = FutureProvider<List<OnzokuLibraryItem>>((
  ref,
) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null || !srv.isOnzoku || !srv.isAdmin) {
    return const [];
  }
  try {
    final all = await client.getOnzokuLibraries();
    return all.where((l) => l.isUserOwned).toList(growable: false);
  } on SubsonicException {
    return const [];
  }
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
  final coverId = track.coverArt.isNotEmpty
      ? track.coverArt
      : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
  final localLookupKey = coverId.isNotEmpty ? coverId : track.id;
  final localPath = ref.watch(
    downloadsProvider.select((d) => d.localCoverPathFor(localLookupKey)),
  );
  if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
    final localKey = 'file::$localPath';
    return ref
        .read(ambienceExtractorProvider)
        .extract(localKey, FileImage(File(localPath)), imageUrl: localPath);
  }
  if (coverId.isEmpty) return Future<AmbiencePalette?>.value(null);
  final isAbsoluteUrl =
      coverId.startsWith('http://') || coverId.startsWith('https://');
  if (srv == null && !isAbsoluteUrl) {
    return Future<AmbiencePalette?>.value(null);
  }
  final uri = buildCoverArtUri(srv, coverId, size: 128);
  if (uri == null) return Future<AmbiencePalette?>.value(null);
  final url = uri.toString();
  final extractor = ref.read(ambienceExtractorProvider);
  final first = await extractor.extract(url, NetworkImage(url), imageUrl: url);
  if (first != null) return first;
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
  if (disposed) return null;
  return extractor.extract(url, NetworkImage(url), imageUrl: url);
}

/// Dynamic artwork palette extracted for the active playing track.
final playerAmbiencePaletteProvider = FutureProvider<AmbiencePalette?>((
  ref,
) async {
  final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
  if (track == null) return null;
  return _extractTrackAmbience(ref, track);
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
  final coordinator = DesktopIntegrationCoordinator(
    controller: ctrl,
    getActiveServer: () => ref.read(activeServerProvider),
    getSubsonicClient: () => ref.read(subsonicClientProvider),
    onVolumeSaved: (vol) => ref.read(settingsProvider.notifier).setVolume(vol),
    onQuitRequested: () async => exit(0),
    enabled: enabled,
  );

  void syncSettings(SettingsState s) {
    unawaited(
      coordinator.applySettings(
        wakeLockEnabled: s.wakeLockEnabled,
        discordConfig: s.discordRpcConfig,
      ),
    );
  }

  syncSettings(ref.read(settingsProvider));
  ref.listen<SettingsState>(settingsProvider, (_, next) => syncSettings(next));
  unawaited(coordinator.start());
  ref.onDispose(() {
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

  /// Downloads the platform release artifact for the latest check result.
  Future<void> downloadUpdate() async {
    final release = state.checkResult.release;
    if (release == null || state.downloading) return;
    final asset = release.pickAssetForCurrentPlatform();
    if (asset == null) {
      state = state.copyWith(
        downloadError: 'No matching installer asset found in release ${release.tagName}.',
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
      final file = await svc.downloadAsset(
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
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        downloading: false,
        downloadError: e.toString(),
      );
    }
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
