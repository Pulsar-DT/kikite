import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/desktop/window_controls.dart';
import '../../core/downloads/download_folder_service.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/updates/update_checker.dart' hide compareSemver;
import '../../l10n/l10n.dart';
import '../../shared/desktop_window_chrome.dart';
import '../downloads/downloads_screen.dart';
import '../onzoku/onzoku_manager_screen.dart';
import '../workspace/workspace_layout.dart';
import 'sections/about_settings_section.dart';
import 'sections/advanced_settings_section.dart';
import 'sections/appearance_settings_section.dart';
import 'sections/discord_settings_section.dart';
import 'sections/downloads_settings_section.dart';
import 'sections/local_library_settings_section.dart';
import 'sections/playback_settings_section.dart';
import 'sections/player_layouts_settings_section.dart';
import 'sections/server_settings_section.dart';
import 'settings_widgets.dart';

enum _SettingsCategory {
  server(
    label: 'Server & Account',
    description:
        'Manage connected servers, account, library scans, and shares.',
    icon: LucideIcons.server,
  ),
  localLibrary(
    label: 'Local Music',
    description:
        'Manage local music folders, scanning, and M3U playlists on this device.',
    icon: LucideIcons.folderOpen,
  ),
  appearance(
    label: 'Appearance',
    description: 'Theme, accent palette, ambience, and window chrome.',
    icon: LucideIcons.palette,
  ),
  playerLayouts(
    label: 'Player Layouts',
    description:
        'Presets, sub-layouts, aspect ratios, colors, sharing, and player display options.',
    icon: LucideIcons.layoutGrid,
  ),
  playback(
    label: 'Playback & Audio',
    description:
        'Streaming quality, ReplayGain, crossfade, equalizer, output device, and sleep timer.',
    icon: LucideIcons.volume2,
  ),
  downloads(
    label: 'Offline & Downloads',
    description:
        'Download location, storage cap, Wi-Fi rules, and offline track management.',
    icon: LucideIcons.hardDriveDownload,
  ),
  discord(
    label: 'Discord',
    description: 'Desktop local IPC Rich Presence.',
    icon: LucideIcons.radio,
  ),
  advanced(
    label: 'Advanced',
    description:
        'OpenSubsonic protocol extensions, keyboard shortcuts, diagnostic logs, and lyrics conformance.',
    icon: LucideIcons.slidersHorizontal,
  ),
  about(
    label: 'About & Updates',
    description: 'App version, automatic updates, and project links.',
    icon: LucideIcons.info,
  );

  const _SettingsCategory({
    required this.label,
    required this.description,
    required this.icon,
  });

  final String label;
  final String description;
  final IconData icon;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    _SettingsCategory.server => l10n.settingsCategoryServer,
    _SettingsCategory.localLibrary => l10n.settingsCategoryLocalLibrary,
    _SettingsCategory.appearance => l10n.settingsCategoryAppearance,
    _SettingsCategory.playerLayouts =>
      l10n.localeName == 'en' ? label : l10n.settingsCategoryPlayerLayouts,
    _SettingsCategory.playback => l10n.settingsCategoryPlayback,
    _SettingsCategory.downloads => l10n.settingsCategoryDownloads,
    _SettingsCategory.discord =>
      l10n.localeName == 'en' ? label : l10n.settingsCategoryDiscord,
    _SettingsCategory.advanced => l10n.settingsCategoryAdvanced,
    _SettingsCategory.about =>
      l10n.localeName == 'en' ? label : l10n.settingsCategoryAbout,
  };

  String localizedDescription(AppLocalizations l10n) => switch (this) {
    _SettingsCategory.server => l10n.settingsCategoryServerDesc,
    _SettingsCategory.localLibrary => l10n.settingsCategoryLocalLibraryDesc,
    _SettingsCategory.appearance => l10n.settingsCategoryAppearanceDesc,
    _SettingsCategory.playerLayouts => l10n.settingsCategoryPlayerLayoutsDesc,
    _SettingsCategory.playback => l10n.settingsCategoryPlaybackDesc,
    _SettingsCategory.downloads => l10n.settingsCategoryDownloadsDesc,
    _SettingsCategory.discord => l10n.settingsCategoryDiscordDesc,
    _SettingsCategory.advanced => l10n.settingsCategoryAdvancedDesc,
    _SettingsCategory.about => l10n.settingsCategoryAboutDesc,
  };
}

class _SettingSearchEntry {
  const _SettingSearchEntry({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.keywords,
    this.directAction,
    this.isExternalLink = false,
  });

  final String title;
  final String subtitle;
  final _SettingsCategory category;
  final IconData icon;
  final String keywords;
  final VoidCallback? directAction;
  final bool isExternalLink;

  bool matches(String query, AppLocalizations l10n) {
    final tokens = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty);
    if (tokens.isEmpty) return true;
    final haystack =
        '${title.toLowerCase()} ${subtitle.toLowerCase()} ${category.label.toLowerCase()} ${category.localizedLabel(l10n).toLowerCase()} ${keywords.toLowerCase()}';
    return tokens.every(haystack.contains);
  }
}

/// Adaptive Settings screen:
/// - Desktop / Wide (`width >= 840`): two-pane preferences with flat left
///   category rail + wide fluid editorial content pane.
/// - Mobile / Compact (`width < 840`): Category Hub base page with 1-click
///   Server Admin for admins, row-level search, and dedicated category sub-pages.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _rightPaneScrollCtrl = ScrollController();
  _SettingsCategory _selectedCategory = _SettingsCategory.server;
  String _filter = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    _rightPaneScrollCtrl.dispose();
    super.dispose();
  }

  List<_SettingsCategory> _availableCategories(ServerConfig? srv) => [
    _SettingsCategory.server,
    if (!kIsWeb) _SettingsCategory.localLibrary,
    _SettingsCategory.appearance,
    _SettingsCategory.playerLayouts,
    _SettingsCategory.playback,
    if (DownloadStorage.isSupported) _SettingsCategory.downloads,
    if (isDesktopOS) _SettingsCategory.discord,
    _SettingsCategory.advanced,
    _SettingsCategory.about,
  ];

  void _openOnzokuManager({String? tab}) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final path = (tab != null && tab.isNotEmpty) ? '/onzoku?tab=$tab' : '/onzoku';
      unawaited(router.push(path));
    } else {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OnzokuManagerScreen(initialTab: tab),
          ),
        ),
      );
    }
  }

  String _categorySubtitle(
    BuildContext context,
    _SettingsCategory cat,
    SettingsState settings,
    ServersState srvState,
    DownloadsState dl,
    List<SavedPlayerLayoutPreset> savedPresets,
    LocalLibraryIndex localIdx,
  ) {
    final l10n = context.l10n;
    final srv = srvState.activeServer;
    return switch (cat) {
      _SettingsCategory.server =>
        srv == null
            ? l10n.settingsNoServerConnected
            : srv.isLocal
            ? '${srv.name} · ${l10n.settingsLocalFoldersBadge}'
            : (srv.username.isNotEmpty
                  ? '${srv.name} · ${srv.username}'
                  : srv.name),
      _SettingsCategory.localLibrary =>
        localIdx.folderCount == 0
            ? l10n.settingsNoFoldersAdded
            : '${l10n.trackCountLabel(localIdx.trackCount)} · '
                  '${l10n.folderCountLabel(localIdx.enabledFolderCount)}',
      _SettingsCategory.appearance =>
        settings.followSystemTheme
            ? '${l10n.commonAuto} (${settings.lightThemeMode.label} / ${settings.darkThemeMode.label}) · ${settings.accent.label}'
            : '${settings.themeMode.label} · ${settings.accent.label}',
      _SettingsCategory.playerLayouts => playerLayoutLabel(
        settings.expandedPlayerLayout,
        savedPresets: savedPresets,
      ),
      _SettingsCategory.playback =>
        '${settings.serverTranscodeProfile?.label ?? settings.audioQuality.label}${settings.gaplessEnabled ? ' · Gapless' : ''}',
      _SettingsCategory.downloads =>
        '${formatDownloadBytes(dl.totalCompletedBytes)} used · ${l10n.trackCountLabel(dl.completedTracks.length)}',
      _SettingsCategory.discord =>
        settings.discordRpcEnabled
            ? l10n.settingsConnected
            : l10n.settingsRichPresence,
      _SettingsCategory.advanced =>
        isDesktopOS
            ? l10n.settingsAdvancedDesktopSubtitle
            : l10n.settingsAdvancedMobileSubtitle,
      _SettingsCategory.about => 'v${UpdateChecker.defaultAppVersion}',
    };
  }

  Widget _buildCategoryContent(
    _SettingsCategory cat, {
    required bool isDesktop,
  }) {
    return switch (cat) {
      _SettingsCategory.server => ServerSettingsSection(
        onOpenLocalLibrary: !kIsWeb
            ? () {
                if (isDesktop) {
                  _selectCategory(_SettingsCategory.localLibrary);
                } else {
                  _openMobileCategory(_SettingsCategory.localLibrary);
                }
              }
            : null,
      ),
      _SettingsCategory.localLibrary => const LocalLibrarySettingsSection(),
      _SettingsCategory.appearance => const AppearanceSettingsSection(),
      _SettingsCategory.playerLayouts => const PlayerLayoutsSettingsSection(),
      _SettingsCategory.playback => const PlaybackSettingsSection(),
      _SettingsCategory.downloads => const DownloadsSettingsSection(),
      _SettingsCategory.discord => const DiscordSettingsSection(
        showServer: false,
        showLocal: true,
      ),
      _SettingsCategory.advanced => const AdvancedSettingsSection(),
      _SettingsCategory.about => const AboutSettingsSection(),
    };
  }

  List<_SettingSearchEntry> _buildSearchEntries(
    BuildContext context,
    ServersState srvState,
    List<_SettingsCategory> availableCategories,
  ) {
    final l10n = context.l10n;
    final srv = srvState.activeServer;
    final isLocal = srv?.isLocal == true;
    final isOnzoku = srv?.isOnzoku == true;
    final hasLocalLibrary = availableCategories.contains(
      _SettingsCategory.localLibrary,
    );
    final hasDownloads = availableCategories.contains(
      _SettingsCategory.downloads,
    );
    final hasDiscord = availableCategories.contains(_SettingsCategory.discord);

    return [
      // Server & Account
      _SettingSearchEntry(
        title: srv?.name ?? l10n.settingsConnectedServer,
        subtitle: isLocal
            ? l10n.settingsLocalFoldersActiveSubtitle
            : l10n.settingsSwitchServersSubtitle,
        category: _SettingsCategory.server,
        icon: isLocal ? LucideIcons.folderOpen : LucideIcons.server,
        keywords: 'server onzoku opensubsonic url api token switch connect local',
      ),
      if (srv != null && !isLocal) ...[
        _SettingSearchEntry(
          title: l10n.settingsAccount,
          subtitle: l10n.settingsAccountSubtitle,
          category: _SettingsCategory.server,
          icon: LucideIcons.userCog,
          keywords: 'account username password email profile',
        ),
        _SettingSearchEntry(
          title: l10n.settingsLibraryScanStatus,
          subtitle: l10n.settingsLibraryScanStatusSubtitle,
          category: _SettingsCategory.server,
          icon: LucideIcons.scanSearch,
          keywords: 'library scan index folders start scan',
        ),
        _SettingSearchEntry(
          title: l10n.settingsUploadMusic,
          subtitle: l10n.settingsUploadMusicSubtitle,
          category: _SettingsCategory.server,
          icon: LucideIcons.upload,
          keywords: 'upload music files archive flac mp3',
        ),
        _SettingSearchEntry(
          title: l10n.settingsManageShares,
          subtitle: l10n.settingsManageSharesSubtitle,
          category: _SettingsCategory.server,
          icon: LucideIcons.share2,
          keywords: 'shares links public revoke copy',
        ),
        if (srv.isOnzoku)
          _SettingSearchEntry(
            title: l10n.settingsApiKeys,
            subtitle: l10n.settingsApiKeysSubtitle,
            category: _SettingsCategory.server,
            icon: LucideIcons.keyRound,
            keywords: 'api keys personal token generate revoke auth',
          ),
        if (kIsWeb)
          _SettingSearchEntry(
            title: l10n.settingsOpenInKikiteApp,
            subtitle: l10n.settingsOpenInKikiteAppSubtitle,
            category: _SettingsCategory.server,
            icon: LucideIcons.externalLink,
            keywords: 'open kikite app native desktop mobile deep link',
          ),
        if (srv.canOpenAdmin)
          _SettingSearchEntry(
            title: l10n.settingsServerAdmin,
            subtitle: l10n.settingsServerAdminSubtitle,
            category: _SettingsCategory.server,
            icon: LucideIcons.shield,
            keywords:
                'server admin users keys sonic transcode logs onzoku',
            directAction: () => context.push('/admin'),
          ),
        _SettingSearchEntry(
          title: l10n.commonSignOut,
          subtitle: l10n.settingsSignOutSubtitle,
          category: _SettingsCategory.server,
          icon: LucideIcons.logOut,
          keywords: 'sign out logout disconnect remove server session',
        ),
      ],

      // Local Music Folders
      if (hasLocalLibrary) ...[
        _SettingSearchEntry(
          title: l10n.settingsLocalFoldersManageTitle,
          subtitle: l10n.settingsLocalFoldersManageSubtitle,
          category: _SettingsCategory.localLibrary,
          icon: LucideIcons.folderOpen,
          keywords: 'local music folders directory offline library storage',
        ),
        _SettingSearchEntry(
          title: l10n.onboardingAddFolder,
          subtitle: l10n.settingsAddFolderSubtitle,
          category: _SettingsCategory.localLibrary,
          icon: LucideIcons.folderPlus,
          keywords: 'add music folder local directory pick drag drop',
        ),
        _SettingSearchEntry(
          title: l10n.settingsRescanLocalLibrary,
          subtitle: l10n.settingsRescanLocalLibrarySubtitle,
          category: _SettingsCategory.localLibrary,
          icon: LucideIcons.refreshCw,
          keywords: 'rescan local library scan refresh tracks metadata index',
        ),
        _SettingSearchEntry(
          title: l10n.settingsImportM3u,
          subtitle: l10n.settingsImportM3uSubtitle,
          category: _SettingsCategory.localLibrary,
          icon: LucideIcons.upload,
          keywords: 'import m3u m3u8 playlist local music',
        ),
      ],

      // Onzoku Manager shortcuts (searchable when connected to Onzoku)
      if (isOnzoku) ...[
        _SettingSearchEntry(
          title: l10n.settingsOnzokuManager,
          subtitle: l10n.settingsOnzokuManagerSubtitle,
          category: _SettingsCategory.server,
          icon: LucideIcons.sparkles,
          keywords: 'onzoku manager studio tools tagging sonic lyrics integrations',
          directAction: () => _openOnzokuManager(),
        ),
        _SettingSearchEntry(
          title: 'Tagging queue',
          subtitle: 'Review and apply pending Beets import and library matches',
          category: _SettingsCategory.server,
          icon: LucideIcons.tags,
          keywords: 'tagging queue beets review import library matches apply',
          directAction: () => _openOnzokuManager(tab: 'tagging'),
        ),
        _SettingSearchEntry(
          title: 'Edit song/album/artist tags',
          subtitle: 'Search existing library items to edit metadata tags directly',
          category: _SettingsCategory.server,
          icon: LucideIcons.tag,
          keywords: 'edit song album artist tags metadata library search',
          directAction: () => _openOnzokuManager(tab: 'tagging'),
        ),
        _SettingSearchEntry(
          title: 'Beets auto-tagger',
          subtitle: 'Enqueue existing songs, albums, or artists for Beets matching',
          category: _SettingsCategory.server,
          icon: LucideIcons.sparkles,
          keywords: 'beets auto-tagger auto tag musicbrainz acoustid',
          directAction: () => _openOnzokuManager(tab: 'tagging'),
        ),
        _SettingSearchEntry(
          title: 'Lyrics sources & provider ranking',
          subtitle: 'Configure Onzoku lyrics providers, trace, and synced editor',
          category: _SettingsCategory.server,
          icon: LucideIcons.micVocal,
          keywords: 'lyrics sources providers lrclib lrc.red netease embedded ranking trace editor',
          directAction: () => _openOnzokuManager(tab: 'lyrics'),
        ),
        _SettingSearchEntry(
          title: 'Sonic analysis & library stats',
          subtitle: 'Run audio analysis and inspect BPM, energy, brightness, and moods',
          category: _SettingsCategory.server,
          icon: LucideIcons.audioWaveform,
          keywords: 'sonic analysis analyze re-analyze library audio features stats bpm energy mood',
          directAction: () => _openOnzokuManager(tab: 'sonic'),
        ),
        _SettingSearchEntry(
          title: 'ListenBrainz & MusicBrainz',
          subtitle: 'Scrobbling, feedback sync, and MusicBrainz metadata enrichment',
          category: _SettingsCategory.server,
          icon: LucideIcons.plug,
          keywords: 'listenbrainz scrobble feedback sync musicbrainz enrichment integrations',
          directAction: () => _openOnzokuManager(tab: 'integrations'),
        ),
        _SettingSearchEntry(
          title: 'Server-side Discord Presence',
          subtitle: 'Broadcast playback to Discord directly from Onzoku',
          category: _SettingsCategory.server,
          icon: LucideIcons.radio,
          keywords: 'discord server presence gateway qr token onzoku status cover art',
          directAction: () => _openOnzokuManager(tab: 'discord'),
        ),
      ],

      // Appearance
      _SettingSearchEntry(
        title: l10n.settingsLanguage,
        subtitle: l10n.settingsLanguageSubtitle,
        category: _SettingsCategory.appearance,
        icon: LucideIcons.globe,
        keywords:
            'language locale translation i18n l10n english chinese 简体中文 繁體中文 日本語 한국어 español français deutsch português русский',
      ),
      _SettingSearchEntry(
        title: l10n.settingsTheme,
        subtitle: l10n.settingsThemeSubtitle,
        category: _SettingsCategory.appearance,
        icon: LucideIcons.palette,
        keywords: 'theme dark light amoled midnight surface palette',
      ),
      _SettingSearchEntry(
        title: l10n.settingsAccentColor,
        subtitle: l10n.settingsAccentColorSubtitle,
        category: _SettingsCategory.appearance,
        icon: LucideIcons.paintbrush,
        keywords: 'accent color teal violet blue tint highlight',
      ),
      _SettingSearchEntry(
        title: l10n.settingsBackgroundAmbience,
        subtitle: l10n.settingsBackgroundAmbienceSubtitle,
        category: _SettingsCategory.appearance,
        icon: LucideIcons.sparkles,
        keywords: 'background ambience blur gradient solid artwork backdrop',
      ),
      const _SettingSearchEntry(
        title: 'Player layouts & presets',
        subtitle: 'Presets, sub-layouts, aspect ratios, colors & base64 sharing',
        category: _SettingsCategory.playerLayouts,
        icon: LucideIcons.layoutGrid,
        keywords:
            'player layout presets modular editor workspace custom export import base64 aspect ratio colors sub-layouts',
      ),
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        _SettingSearchEntry(
          title: l10n.settingsDynamicAppIcon,
          subtitle: l10n.settingsDynamicAppIconSubtitle,
          category: _SettingsCategory.appearance,
          icon: LucideIcons.sparkles,
          keywords: 'dynamic app icon launcher android',
        ),
      if (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows)
        _SettingSearchEntry(
          title: l10n.settingsTopSearchBar,
          subtitle: l10n.settingsTopSearchBarSubtitle,
          category: _SettingsCategory.appearance,
          icon: LucideIcons.search,
          keywords: 'desktop top bar search command floating',
        ),
      if (isDesktopOS)
        _SettingSearchEntry(
          title: l10n.settingsCustomTitleBar,
          subtitle: l10n.settingsCustomTitleBarSubtitle,
          category: _SettingsCategory.appearance,
          icon: LucideIcons.appWindow,
          keywords: 'custom window titlebar frameless chrome border',
        ),
      if (isDesktopOS)
        _SettingSearchEntry(
          title: l10n.settingsMinimizeToTray,
          subtitle: l10n.settingsMinimizeToTraySubtitle,
          category: _SettingsCategory.appearance,
          icon: LucideIcons.panelBottomClose,
          keywords: 'minimize system tray close background status icon',
        ),

      // Playback & Audio
      const _SettingSearchEntry(
        title: 'Streaming quality',
        subtitle: 'Audio bitrate, transcoding format, and lossless playback',
        category: _SettingsCategory.playback,
        icon: LucideIcons.volume2,
        keywords: 'streaming quality bitrate lossless flac mp3 opus aac transcode',
      ),
      _SettingSearchEntry(
        title: l10n.settingsReplayGain,
        subtitle: l10n.settingsReplayGainSubtitle,
        category: _SettingsCategory.playback,
        icon: LucideIcons.gauge,
        keywords: 'replaygain preamp pre-amp loudness normalize volume gain',
      ),
      _SettingSearchEntry(
        title: l10n.settingsGaplessPlayback,
        subtitle: l10n.settingsGaplessPlaybackSubtitle,
        category: _SettingsCategory.playback,
        icon: LucideIcons.infinity,
        keywords: 'gapless seamless transitions playback',
      ),
      const _SettingSearchEntry(
        title: 'Crossfade',
        subtitle: 'Smoothly fade between consecutive tracks',
        category: _SettingsCategory.playback,
        icon: LucideIcons.waves,
        keywords: 'crossfade fade overlap seconds transitions',
      ),
      if (isDesktopOS) ...[
        _SettingSearchEntry(
          title: l10n.settingsAudioOutputDevice,
          subtitle: l10n.settingsAudioOutputDeviceSubtitle,
          category: _SettingsCategory.playback,
          icon: LucideIcons.speaker,
          keywords: 'audio output device speaker dac headphones sink',
        ),
        const _SettingSearchEntry(
          title: '10-band equalizer',
          subtitle: 'Adjust frequency bands and EQ presets',
          category: _SettingsCategory.playback,
          icon: LucideIcons.slidersVertical,
          keywords: 'equalizer eq 10-band bands frequency preset bass treble',
        ),
        _SettingSearchEntry(
          title: l10n.settingsPreventSleep,
          subtitle: l10n.settingsPreventSleepSubtitle,
          category: _SettingsCategory.playback,
          icon: LucideIcons.coffee,
          keywords: 'prevent sleep wake lock wakelock inhibit desktop',
        ),
      ],
      _SettingSearchEntry(
        title: l10n.settingsAutoExtendQueue,
        subtitle: l10n.settingsAutoExtendQueueSubtitle,
        category: _SettingsCategory.playback,
        icon: LucideIcons.listPlus,
        keywords: 'auto extend queue radio autoplay similar tracks',
      ),
      _SettingSearchEntry(
        title: l10n.settingsDeviceName,
        subtitle: 'Name shown to other devices in listening sessions',
        category: _SettingsCategory.playback,
        icon: LucideIcons.monitorSpeaker,
        keywords: 'device name session listen along handoff',
      ),
      if (isMobilePlatform) ...[
        _SettingSearchEntry(
          title: l10n.settingsNetworkAdaptiveQuality,
          subtitle: 'Use independent mobile data streaming quality',
          category: _SettingsCategory.playback,
          icon: LucideIcons.signal,
          keywords: 'network adaptive quality cellular mobile data wifi',
        ),
        _SettingSearchEntry(
          title: l10n.settingsKeepScreenOn,
          subtitle: l10n.settingsKeepScreenOnSubtitle,
          category: _SettingsCategory.playback,
          icon: LucideIcons.sun,
          keywords: 'keep screen on wake lock wakelock sleep mobile',
        ),
      ],
      _SettingSearchEntry(
        title: l10n.playerSleepTimer,
        subtitle: 'Automatically pause playback after a duration or track',
        category: _SettingsCategory.playback,
        icon: LucideIcons.timer,
        keywords: 'sleep timer pause countdown end of track',
      ),

      // Offline & Downloads
      if (hasDownloads) ...[
        _SettingSearchEntry(
          title: l10n.settingsOfflineStorageLimit,
          subtitle: l10n.settingsOfflineStorageLimitSubtitle,
          category: _SettingsCategory.downloads,
          icon: LucideIcons.hardDrive,
          keywords: 'offline storage limit cap eviction gb cache',
        ),
        _SettingSearchEntry(
          title: l10n.downloadsWifiOnly,
          subtitle: 'Defer offline downloads when on metered mobile data',
          category: _SettingsCategory.downloads,
          icon: LucideIcons.wifi,
          keywords: 'wifi wi-fi only downloads metered cellular',
        ),
        _SettingSearchEntry(
          title: l10n.settingsAutoDownloadStarred,
          subtitle: l10n.settingsAutoDownloadStarredSubtitle,
          category: _SettingsCategory.downloads,
          icon: LucideIcons.heart,
          keywords: 'auto download starred favorites offline',
        ),
        _SettingSearchEntry(
          title: l10n.settingsOfflineStorageAndDownloads,
          subtitle: 'Manage downloaded tracks and cached storage',
          category: _SettingsCategory.downloads,
          icon: LucideIcons.hardDriveDownload,
          keywords: 'offline downloads manage storage tracks',
        ),
        if (DownloadFolderService.isSupported &&
            !(!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS))
          const _SettingSearchEntry(
            title: 'Downloads folder',
            subtitle: 'Choose a custom folder for downloaded offline tracks',
            category: _SettingsCategory.downloads,
            icon: LucideIcons.folder,
            keywords: 'downloads folder directory location path custom',
          ),
      ],

      // Discord (Desktop local IPC)
      if (hasDiscord && isDesktopOS) ...[
        _SettingSearchEntry(
          title: l10n.settingsCategoryDiscord,
          subtitle: l10n.settingsDiscordRpcSubtitle,
          category: _SettingsCategory.discord,
          icon: LucideIcons.radio,
          keywords:
              'discord rich presence rpc local ipc desktop client id timestamps cover art',
        ),
      ],

      // Advanced
      _SettingSearchEntry(
        title: l10n.settingsOpenSubsonicExtensions,
        subtitle: 'Protocol capabilities and per-feature client toggles',
        category: _SettingsCategory.advanced,
        icon: LucideIcons.puzzle,
        keywords:
            'opensubsonic extensions formPost songLyrics v2 word sync sonicSimilarity indexBasedQueue playbackReport transcodeOffset',
      ),
      if (isDesktopOS)
        _SettingSearchEntry(
          title: l10n.settingsKeyboardShortcuts,
          subtitle: l10n.settingsKeyboardShortcutsSubtitle,
          category: _SettingsCategory.advanced,
          icon: LucideIcons.keyboard,
          keywords: 'keyboard shortcuts hotkeys keys space arrows',
        ),
      _SettingSearchEntry(
        title: l10n.settingsAppLogs,
        subtitle: l10n.settingsAppLogsSubtitle,
        category: _SettingsCategory.advanced,
        icon: LucideIcons.terminal,
        keywords: 'app logs diagnostics debug export crash',
      ),
      _SettingSearchEntry(
        title: l10n.settingsCheckLyricsConformance,
        subtitle: 'Validate current track structured lyrics & cue offsets',
        category: _SettingsCategory.advanced,
        icon: LucideIcons.micVocal,
        keywords: 'lyrics conformance validate structured cue word sync',
      ),

      // About & Updates
      _SettingSearchEntry(
        title: l10n.appTitle,
        subtitle: 'v${UpdateChecker.defaultAppVersion} · App version info',
        category: _SettingsCategory.about,
        icon: LucideIcons.info,
        keywords: 'about kikite version build client',
      ),
      if (!kIsWeb) ...[
        _SettingSearchEntry(
          title: l10n.settingsCheckUpdatesAuto,
          subtitle: l10n.settingsCheckUpdatesAutoSubtitle,
          category: _SettingsCategory.about,
          icon: LucideIcons.refreshCw,
          keywords: 'updates automatic background check releases',
        ),
        const _SettingSearchEntry(
          title: 'App updates',
          subtitle: 'Check, download, and install updates (Shizuku on Android)',
          category: _SettingsCategory.about,
          icon: LucideIcons.download,
          keywords: 'app updates check download install shizuku apk release',
        ),
      ],
      _SettingSearchEntry(
        title: l10n.settingsGitHubRepo,
        subtitle: 'github.com/Pulsar-DT/kikite',
        category: _SettingsCategory.about,
        icon: LucideIcons.code,
        keywords: 'github repository source code open source',
        isExternalLink: true,
        directAction: () => unawaited(
          openSettingsExternalLink(
            context,
            'https://github.com/Pulsar-DT/kikite',
          ),
        ),
      ),
      _SettingSearchEntry(
        title: l10n.settingsReleases,
        subtitle: l10n.settingsReleasesSubtitle,
        category: _SettingsCategory.about,
        icon: LucideIcons.tag,
        keywords: 'github releases changelog download builds notes',
        isExternalLink: true,
        directAction: () => unawaited(
          openSettingsExternalLink(
            context,
            'https://github.com/Pulsar-DT/kikite/releases',
          ),
        ),
      ),
      _SettingSearchEntry(
        title: l10n.settingsReportIssue,
        subtitle: l10n.settingsReportIssueSubtitle,
        category: _SettingsCategory.about,
        icon: LucideIcons.bug,
        keywords: 'github report issue bug feature request feedback',
        isExternalLink: true,
        directAction: () => unawaited(
          openSettingsExternalLink(
            context,
            'https://github.com/Pulsar-DT/kikite/issues',
          ),
        ),
      ),
    ];
  }

  void _selectCategory(_SettingsCategory cat) {
    setState(() {
      _selectedCategory = cat;
      if (_filter.isNotEmpty) {
        _searchCtrl.clear();
        _filter = '';
      }
    });
    if (_rightPaneScrollCtrl.hasClients) {
      _rightPaneScrollCtrl.jumpTo(0);
    }
  }

  void _openMobileCategory(_SettingsCategory cat) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _SettingsCategoryPage(
            category: cat,
            body: _buildCategoryContent(cat, isDesktop: false),
          ),
        ),
      ),
    );
  }

  void _exitSettings() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      router?.go('/');
    }
  }

  Widget _buildSearchField(BuildContext context, {bool compact = false}) {
    final c = context.colors;
    final l10n = context.l10n;
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _filter = v),
      style: TextStyle(fontSize: compact ? 13 : 14, color: c.text),
      decoration: InputDecoration(
        hintText: l10n.settingsSearchHint,
        isDense: compact,
        filled: true,
        fillColor: compact ? c.bg : c.elevated.withValues(alpha: 0.6),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 9 : 11,
        ),
        prefixIcon: Icon(
          LucideIcons.search,
          size: compact ? 15 : 17,
          color: c.dim,
        ),
        prefixIconConstraints: compact
            ? const BoxConstraints(minWidth: 34, minHeight: 34)
            : null,
        suffixIcon: _filter.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _filter = '');
                },
                icon: Icon(LucideIcons.x, size: 15, color: c.dim),
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          borderSide: BorderSide(color: c.line.withValues(alpha: 0.75)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          borderSide: BorderSide(color: c.accent),
        ),
      ),
    );
  }

  Widget _buildSearchResultsList(
    BuildContext context,
    List<_SettingSearchEntry> results, {
    required bool isDesktop,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    if (results.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 0 : AppTokens.spaceMd,
          vertical: isDesktop ? 48 : AppTokens.spaceLg,
        ),
        child: Text(
          'No settings match "${_filter.trim()}".',
          style: TextStyle(color: c.dim, fontSize: 14),
        ),
      );
    }

    return SettingsEditorialList(
      children: [
        for (final entry in results)
          SettingsActionRow(
            icon: entry.icon,
            title: entry.title,
            subtitle: '${entry.category.localizedLabel(l10n)} · ${entry.subtitle}',
            trailing: entry.isExternalLink
                ? Icon(LucideIcons.externalLink, size: 15, color: c.dim)
                : null,
            onTap: () {
              if (entry.directAction != null) {
                entry.directAction!();
              } else if (isDesktop) {
                _selectCategory(entry.category);
              } else {
                _openMobileCategory(entry.category);
              }
            },
          ),
      ],
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context,
    double width,
    ServersState srvState, {
    required bool customTitleBar,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final srv = srvState.activeServer;
    final categories = _availableCategories(srv);
    final effectiveSelected = categories.contains(_selectedCategory)
        ? _selectedCategory
        : categories.first;
    final isSearching = _filter.trim().isNotEmpty;
    final searchResults = isSearching
        ? _buildSearchEntries(context, srvState, categories)
              .where((e) => e.matches(_filter, l10n))
              .toList()
        : const <_SettingSearchEntry>[];
    final matchedCategories = {for (final r in searchResults) r.category};
    final contentHPad = width >= 1280 ? 48.0 : 36.0;

    final splitBody = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left Category Rail — flat surface + 1px hairline border
        Container(
          key: const Key('settings-desktop-rail'),
          width: 244,
          decoration: BoxDecoration(
            color: c.shellSurface,
            border: Border(right: BorderSide(color: c.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!customTitleBar)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 14, 10),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: l10n.commonBack,
                        onPressed: _exitSettings,
                        icon: const Icon(
                          LucideIcons.chevronLeft,
                          size: 18,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          l10n.settingsTitle,
                          style: TextStyle(
                            color: c.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: _buildSearchField(context, compact: true),
              ),
                    Divider(height: 1, color: c.line),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          if (srv != null && srv.isOnzoku) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
                              child: Material(
                                key: const Key('settings-rail-onzoku-manager'),
                                color: c.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                child: InkWell(
                                  onTap: () => _openOnzokuManager(),
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radiusMd,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.radiusMd,
                                      ),
                                      border: Border.all(
                                        color: c.accent.withValues(alpha: 0.32),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        ServerBrandIcon(
                                          isOnzoku: true,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                l10n.settingsOnzokuManager,
                                                style: TextStyle(
                                                  color: c.text,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                'Tagging, sonic, uploads & extensions',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: c.dim,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          LucideIcons.arrowUpRight,
                                          size: 14,
                                          color: c.accent,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 4,
                              ),
                              child: Divider(
                                height: 1,
                                color: c.line.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                          if (srv != null && srv.canOpenAdmin) ...[
                            _DesktopCategoryRailItem(
                              icon: LucideIcons.shield,
                              label: l10n.settingsServerAdmin,
                              selected: false,
                              dimmed: false,
                              accentIcon: true,
                              onTap: () => context.push('/admin'),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              child: Divider(
                                height: 1,
                                color: c.line.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                          for (final cat in categories)
                            _DesktopCategoryRailItem(
                              icon: cat.icon,
                              label: cat.localizedLabel(l10n),
                              selected: !isSearching && effectiveSelected == cat,
                              dimmed:
                                  isSearching &&
                                  !matchedCategories.contains(cat),
                              onTap: () => _selectCategory(cat),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Right Content Pane — generous fluid padding, left-aligned max measure ~960px
              Expanded(
                child: ListView(
                  key: const Key('settings-desktop-content'),
                  controller: _rightPaneScrollCtrl,
                  padding: EdgeInsets.symmetric(
                    horizontal: contentHPad,
                    vertical: 28,
                  ),
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: isSearching
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SettingsCategoryHeader(
                                    title: 'Search results',
                                    description:
                                        'Matching settings for "${_filter.trim()}"',
                                  ),
                                  _buildSearchResultsList(
                                    context,
                                    searchResults,
                                    isDesktop: true,
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SettingsCategoryHeader(
                                    title: effectiveSelected.localizedLabel(
                                      l10n,
                                    ),
                                    description: effectiveSelected
                                        .localizedDescription(l10n),
                                  ),
                                  _buildCategoryContent(
                                    effectiveSelected,
                                    isDesktop: true,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

    return SettingsLayoutScope(
      isDesktop: true,
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: customTitleBar
              ? Column(
                  children: [
                    DesktopStandaloneTitleBar(
                      title: l10n.settingsTitle,
                      onBack: _exitSettings,
                      backTooltip: l10n.commonBack,
                    ),
                    Expanded(child: splitBody),
                  ],
                )
              : splitBody,
        ),
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    SettingsState settings,
    ServersState srvState,
    DownloadsState dl,
    List<SavedPlayerLayoutPreset> savedPresets,
    LocalLibraryIndex localIdx, {
    required bool customTitleBar,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final srv = srvState.activeServer;
    final categories = _availableCategories(srv);
    final isSearching = _filter.trim().isNotEmpty;
    final searchResults = isSearching
        ? _buildSearchEntries(context, srvState, categories)
              .where((e) => e.matches(_filter, l10n))
              .toList()
        : const <_SettingSearchEntry>[];

    final listBody = ListView(
          padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                AppTokens.spaceSm,
                AppTokens.spaceMd,
                AppTokens.spaceSm,
              ),
              child: _buildSearchField(context, compact: false),
            ),
            if (isSearching)
              _buildSearchResultsList(
                context,
                searchResults,
                isDesktop: false,
              )
            else ...[
              if (srv != null && srv.isOnzoku) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceMd,
                    AppTokens.spaceXs,
                    AppTokens.spaceMd,
                    AppTokens.spaceSm,
                  ),
                  child: Material(
                    key: const Key('settings-hub-onzoku-manager'),
                    color: c.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                    child: InkWell(
                      onTap: () => _openOnzokuManager(),
                      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusLg,
                          ),
                          border: Border.all(
                            color: c.accent.withValues(alpha: 0.32),
                          ),
                        ),
                        child: Row(
                          children: [
                            ServerBrandIcon(isOnzoku: true, size: 22),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.settingsOnzokuManager,
                                    style: TextStyle(
                                      color: c.text,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tagging, uploads, sonic, lyrics & integrations',
                                    style: TextStyle(
                                      color: c.dim,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              LucideIcons.arrowUpRight,
                              size: 18,
                              color: c.accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Divider(height: 1, thickness: 1, color: c.line),
              ],
              if (srv != null && srv.canOpenAdmin) ...[
                SettingsEditorialList(
                  children: [
                    SettingsActionRow(
                      key: const Key('settings-hub-server-admin'),
                      icon: LucideIcons.shield,
                      iconColor: c.accent,
                      title: l10n.settingsServerAdmin,
                      subtitle: l10n.settingsServerAdminSubtitle,
                      onTap: () => context.push('/admin'),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Divider(height: 1, thickness: 1, color: c.line),
              ],
              SettingsEditorialList(
                children: [
                  for (final cat in categories)
                    SettingsActionRow(
                      key: Key('settings-hub-cat-${cat.name}'),
                      icon: cat.icon,
                      title: cat.localizedLabel(l10n),
                      subtitle: _categorySubtitle(
                        context,
                        cat,
                        settings,
                        srvState,
                        dl,
                        savedPresets,
                        localIdx,
                      ),
                      onTap: () => _openMobileCategory(cat),
                    ),
                ],
              ),
            ],
          ],
        );

    return SettingsLayoutScope(
      isDesktop: false,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: customTitleBar
            ? null
            : AppBar(
                backgroundColor: c.bg,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  tooltip: l10n.commonBack,
                  onPressed: _exitSettings,
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                title: Text(l10n.settingsTitle),
              ),
        body: customTitleBar
            ? Column(
                children: [
                  DesktopStandaloneTitleBar(
                    title: l10n.settingsTitle,
                    onBack: _exitSettings,
                    backTooltip: l10n.commonBack,
                  ),
                  Expanded(child: listBody),
                ],
              )
            : listBody,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final srvState = ref.watch(serversProvider);
    final dl = ref.watch(downloadsProvider);
    final localIdx = ref.watch(localLibraryIndexProvider);
    final savedPresets = ref.watch(
      workspaceLayoutProvider.select((s) => s.savedPresets),
    );
    final customTitleBar =
        DesktopWindow.isSupported && settings.effectiveDesktopCustomTitleBar;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return _buildDesktopLayout(
            context,
            constraints.maxWidth,
            srvState,
            customTitleBar: customTitleBar,
          );
        }
        return _buildMobileLayout(
          context,
          settings,
          srvState,
          dl,
          savedPresets,
          localIdx,
          customTitleBar: customTitleBar,
        );
      },
    );
  }
}

class _SettingsCategoryPage extends ConsumerWidget {
  const _SettingsCategoryPage({required this.category, required this.body});

  final _SettingsCategory category;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final customTitleBar = isDesktopCustomTitleBarActive(ref);
    final content = ListView(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
      children: [body],
    );
    return SettingsLayoutScope(
      isDesktop: false,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: customTitleBar
            ? null
            : AppBar(
                backgroundColor: c.bg,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  tooltip: l10n.commonBack,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                ),
                title: Text(category.localizedLabel(l10n)),
              ),
        body: customTitleBar
            ? Column(
                children: [
                  DesktopStandaloneTitleBar(
                    title: category.localizedLabel(l10n),
                    onBack: () => Navigator.of(context).pop(),
                    backTooltip: l10n.commonBack,
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
    );
  }
}

class _DesktopCategoryRailItem extends StatelessWidget {
  const _DesktopCategoryRailItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.dimmed,
    required this.onTap,
    this.accentIcon = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;
  final bool accentIcon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 3,
                height: selected ? 22 : 0,
                decoration: BoxDecoration(
                  color: selected ? c.accent : Colors.transparent,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(2),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Icon(
                icon,
                size: 16,
                color: selected || accentIcon
                    ? c.accent
                    : (dimmed ? c.faint : c.dim),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? c.accent
                        : (dimmed ? c.faint : c.text),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
