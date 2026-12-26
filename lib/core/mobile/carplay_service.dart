import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_carplay/flutter_carplay.dart';

import '../../l10n/l10n.dart';
import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../audio/playback_controller.dart';
import '../downloads/download_manager.dart';
import '../logging/app_logger.dart';

/// Quick action types surfaced in Kikite's CarPlay "For You" tab.
enum CarPlayQuickActionKind {
  quickPicks,
  starred,
  shuffleAll,
  downloads,
  shuffleDownloads,
  upNext,
  genres,
  radio,
  podcasts,
}

/// Pure data representation of a quick action row in the CarPlay "For You" tab.
@immutable
class CarPlayQuickAction {
  const CarPlayQuickAction({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.systemIcon,
  });

  final CarPlayQuickActionKind kind;
  final String title;
  final String subtitle;
  final String systemIcon;
}

/// Pure data snapshot backing Kikite's 4-tab CarPlay root hierarchy.
@immutable
class CarPlayRootTabData {
  const CarPlayRootTabData({
    required this.isOffline,
    required this.quickActions,
    required this.recentAlbums,
    required this.albums,
    required this.artists,
    required this.playlists,
    this.queueTracks = const [],
    this.currentQueueIndex = -1,
    this.genres = const [],
    this.radioStations = const [],
    this.podcastChannels = const [],
  });

  final bool isOffline;
  final List<CarPlayQuickAction> quickActions;
  final List<Album> recentAlbums;
  final List<Album> albums;
  final List<Artist> artists;
  final List<Playlist> playlists;
  final List<Track> queueTracks;
  final int currentQueueIndex;
  final List<SubsonicGenre> genres;
  final List<InternetRadioStation> radioStations;
  final List<PodcastChannel> podcastChannels;
}

/// Pure data snapshot backing an album, playlist, or downloads drill-down list.
@immutable
class CarPlayTrackListData {
  const CarPlayTrackListData({
    required this.title,
    required this.tracks,
    this.showShuffleRow = true,
  });

  final String title;
  final List<Track> tracks;
  final bool showShuffleRow;
}

/// Manages Apple CarPlay templates, Now Playing custom controls, and Siri
/// `INPlayMediaIntent` playback requests for Kikite on iOS.
///
/// Designed with full dependency injection and pure data builders so browsing,
/// offline fallback, Kikite quick actions, and Siri search can be unit-tested
/// on any platform without a CarPlay simulator.
class CarPlayService {
  CarPlayService({
    required this.getClient,
    required this.getServer,
    required this.getDownloads,
    required this.playTracks,
    this.onToggleFavorite,
    this.onToggleShuffle,
    this.onStartSimilarMix,
    this.getQueue,
    this.getCurrentQueueIndex,
    this.onJumpToQueueIndex,
    this.onPlayRadioStation,
    required this.isOffline,
    this.playbackStateStream,
    this.localeCodeProvider,
    this.logger,
  });

  /// Maximum items per CarPlay list to respect vehicle head-unit limits.
  static const int maxItems = 100;
  static const int _recentLimit = 20;
  static const MethodChannel _siriChannel = MethodChannel('kikite/siri');

  final SubsonicClient? Function() getClient;
  final ServerConfig? Function() getServer;
  final DownloadManager? Function() getDownloads;
  final Future<void> Function(
    List<Track> tracks, {
    int startIndex,
    bool shuffle,
  })
  playTracks;
  final Future<void> Function(Track track)? onToggleFavorite;
  final Future<void> Function()? onToggleShuffle;
  final Future<void> Function(Track track)? onStartSimilarMix;
  final List<Track> Function()? getQueue;
  final int Function()? getCurrentQueueIndex;
  final Future<void> Function(int index)? onJumpToQueueIndex;
  final Future<void> Function(InternetRadioStation station)? onPlayRadioStation;
  final bool Function() isOffline;
  final Stream<PlaybackState>? playbackStateStream;
  final String? Function()? localeCodeProvider;
  final AppLogger? logger;

  String? _localeCodeOverride;

  /// Updates the display locale used for CarPlay tabs, labels, and empty views.
  void setLocaleCode(String? code) {
    if (_localeCodeOverride == code) return;
    _localeCodeOverride = code;
    if (_initialized && !_disposed) {
      unawaited(_refreshRootTemplate());
    }
  }

  AppLocalizations _resolveL10n() {
    final code = _localeCodeOverride ?? localeCodeProvider?.call();
    final locale = parseAppLocaleCode(code) ?? const Locale('en');
    return lookupAppLocalizations(locale);
  }

  FlutterCarplay? _carplay;
  StreamSubscription<PlaybackState>? _playbackSub;
  PlaybackState? _latestPlaybackState;
  String? _lastNowPlayingTrackId;
  bool? _lastNowPlayingStarred;
  bool? _lastNowPlayingShuffled;
  bool _initialized = false;
  bool _disposed = false;
  bool _isConnected = false;
  int _rootRefreshGeneration = 0;

  bool get isInitialized => _initialized;
  bool get isConnected => _isConnected;

  /// Initializes CarPlay and Siri listeners on iOS. No-op on non-iOS platforms.
  void init() {
    if (_initialized || _disposed) return;
    if (kIsWeb || !Platform.isIOS) return;

    _initialized = true;
    logger?.info('[carplay] Initializing Apple CarPlay service');

    _carplay = FlutterCarplay()
      ..addListenerOnConnectionChange(_handleConnectionChange);

    _siriChannel.setMethodCallHandler(_handleSiriMethodCall);
    unawaited(_consumePendingSiriSearch());

    _playbackSub = playbackStateStream?.listen(_handlePlaybackStateChanged);

    unawaited(_refreshRootTemplate());
    unawaited(_syncNowPlayingButtons(_latestPlaybackState));
  }

  /// Releases CarPlay listeners, Siri channel handler, and playback subscriptions.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _playbackSub?.cancel();
    _playbackSub = null;
    if (_initialized) {
      _siriChannel.setMethodCallHandler(null);
      _carplay?.removeListenerOnConnectionChange();
      _carplay?.closeConnection();
      _carplay = null;
      _initialized = false;
    }
    _isConnected = false;
  }

  void _handleConnectionChange(ConnectionStatusTypes status) {
    if (_disposed) return;
    final connected = status == ConnectionStatusTypes.connected;
    logger?.info('[carplay] Connection status -> ${status.name}');
    _isConnected = connected;
    if (connected) {
      unawaited(_refreshRootTemplate());
      unawaited(_syncNowPlayingButtons(_latestPlaybackState));
    }
  }

  Future<void> _consumePendingSiriSearch() async {
    if (_disposed) return;
    try {
      final pending = await _siriChannel.invokeMethod<dynamic>(
        'getPendingSiriSearch',
      );
      if (_disposed || pending is! Map) return;
      final query = (pending['query'] ?? '').toString();
      final mediaType = (pending['mediaType'] ?? 'any').toString();
      final shuffle = pending['shuffle'] == true;
      await handleSiriPlayFromSearch(
        query: query,
        mediaType: mediaType,
        shuffle: shuffle,
      );
    } on MissingPluginException {
      // Ignore in tests or platforms without native Siri handler.
    } on PlatformException catch (e) {
      logger?.warn('[carplay] Failed to consume pending Siri search: $e');
    } catch (e) {
      logger?.warn('[carplay] Unexpected error consuming pending Siri search: $e');
    }
  }

  Future<dynamic> _handleSiriMethodCall(MethodCall call) async {
    if (call.method != 'playFromSearch') return null;
    final args = call.arguments;
    if (args is Map) {
      final query = (args['query'] ?? '').toString();
      final mediaType = (args['mediaType'] ?? 'any').toString();
      final shuffle = args['shuffle'] == true;
      return handleSiriPlayFromSearch(
        query: query,
        mediaType: mediaType,
        shuffle: shuffle,
      );
    }
    return false;
  }

  void _handlePlaybackStateChanged(PlaybackState state) {
    _latestPlaybackState = state;
    final track = state.currentTrack;
    final trackId = track?.id;
    final isStarred = track != null && track.starred.isNotEmpty;
    final isShuffled = state.queue.shuffled;

    final trackChanged = trackId != _lastNowPlayingTrackId;
    final starredChanged = isStarred != _lastNowPlayingStarred;
    final shuffleChanged = isShuffled != _lastNowPlayingShuffled;

    if (trackChanged || starredChanged || shuffleChanged) {
      _lastNowPlayingTrackId = trackId;
      _lastNowPlayingStarred = isStarred;
      _lastNowPlayingShuffled = isShuffled;
      unawaited(_syncNowPlayingButtons(state));
    }
  }

  /// Builds the Kikite-specific Now Playing buttons for [CPNowPlayingTemplate]:
  /// 1. Star / Favorite (`heart` / `heart.fill`)
  /// 2. Shuffle (`CPNowPlayingShuffleButton`)
  /// 3. Instant Mix / Similar Radio (`dot.radiowaves.left.and.right`)
  List<CPNowPlayingButton> buildNowPlayingButtons(PlaybackState? state) {
    final currentTrack = state?.currentTrack;
    final isStarred = currentTrack != null && currentTrack.starred.isNotEmpty;
    return [
      CPNowPlayingImageButton(
        image: isStarred ? 'sfsymbol:heart.fill' : 'sfsymbol:heart',
        onPress: () {
          final track = _latestPlaybackState?.currentTrack ?? currentTrack;
          if (track != null && onToggleFavorite != null) {
            unawaited(onToggleFavorite!(track));
          }
        },
      ),
      CPNowPlayingShuffleButton(
        onPress: () {
          if (onToggleShuffle != null) {
            unawaited(onToggleShuffle!());
          }
        },
      ),
      CPNowPlayingImageButton(
        image: 'sfsymbol:dot.radiowaves.left.and.right',
        onPress: () {
          final track = _latestPlaybackState?.currentTrack ?? currentTrack;
          if (track != null) {
            unawaited(startSimilarMix(track));
          }
        },
      ),
    ];
  }

  Future<void> _syncNowPlayingButtons(PlaybackState? state) async {
    if (!_initialized || _disposed) return;
    try {
      await FlutterCarplay.setNowPlayingButtons(buildNowPlayingButtons(state));
      await FlutterCarplay.updateNowPlayingShuffleState(
        isShuffled: state?.queue.shuffled ?? false,
      );
    } catch (e) {
      logger?.warn('[carplay] Failed to update Now Playing buttons: $e');
    }
  }

  /// Builds the data for all 4 CarPlay root tabs (For You, Albums, Artists, Playlists),
  /// seamlessly adapting between online (Subsonic/Onzoku) and offline (`DownloadManager`) mode.
  Future<CarPlayRootTabData> buildRootTabData() async {
    final l10n = _resolveL10n();
    final client = getClient();
    final offline = isOffline() || client == null;
    final downloads = getDownloads()?.state;
    final downloadedTracks = _completedTracksFrom(downloads);
    final queueTracks = loadUpNextQueue();
    final currentQueueIndex =
        getCurrentQueueIndex?.call() ??
        _latestPlaybackState?.queue.currentIndex ??
        -1;

    if (offline) {
      final offlineAlbums = _buildOfflineAlbums(
        downloads,
        downloadedTracks,
        unknownAlbumTitle: l10n.coreCUnknownAlbum,
      );
      final offlineArtists = _buildOfflineArtists(downloadedTracks);
      final offlinePlaylists = _buildOfflinePlaylists(downloads);
      final offlineGenres = _buildOfflineGenres(downloadedTracks);

      final quickActions = <CarPlayQuickAction>[
        CarPlayQuickAction(
          kind: CarPlayQuickActionKind.shuffleDownloads,
          title: l10n.coreCAutoShuffleDownloads,
          subtitle: downloadedTracks.isEmpty
              ? l10n.coreCCarPlayNoOfflineTracksYet
              : l10n.coreCCarPlayDownloadedTracksCount(downloadedTracks.length),
          systemIcon: 'shuffle',
        ),
        CarPlayQuickAction(
          kind: CarPlayQuickActionKind.downloads,
          title: l10n.navDownloads,
          subtitle: l10n.coreCCarPlayTracksAvailableOffline(
            downloadedTracks.length,
          ),
          systemIcon: 'arrow.down.circle.fill',
        ),
        if (queueTracks.isNotEmpty)
          CarPlayQuickAction(
            kind: CarPlayQuickActionKind.upNext,
            title: l10n.playerUpNext,
            subtitle: l10n.trackCountLabel(queueTracks.length),
            systemIcon: 'list.bullet',
          ),
        if (offlineGenres.isNotEmpty)
          CarPlayQuickAction(
            kind: CarPlayQuickActionKind.genres,
            title: l10n.libraryGenres,
            subtitle: '${offlineGenres.length}',
            systemIcon: 'guitars',
          ),
      ];

      return CarPlayRootTabData(
        isOffline: true,
        quickActions: quickActions,
        recentAlbums: offlineAlbums.take(_recentLimit).toList(growable: false),
        albums: offlineAlbums.take(maxItems).toList(growable: false),
        artists: offlineArtists.take(maxItems).toList(growable: false),
        playlists: offlinePlaylists.take(maxItems).toList(growable: false),
        queueTracks: queueTracks,
        currentQueueIndex: currentQueueIndex,
        genres: offlineGenres.take(maxItems).toList(growable: false),
      );
    }

    final results = await Future.wait<Object?>([
      _safeFetch(
        () => client.getAlbumList2(type: 'recent', size: _recentLimit),
        const <Album>[],
      ),
      _safeFetch(
        () => client.getAlbumList2(type: 'alphabeticalByName', size: maxItems),
        const <Album>[],
      ),
      _safeFetch(() => client.getArtists(), const <Artist>[]),
      _safeFetch(() => client.getPlaylists(), const <Playlist>[]),
      _safeFetch(() => client.getGenres(), const <SubsonicGenre>[]),
      _safeFetch(
        () => client.getInternetRadioStations(),
        const <InternetRadioStation>[],
      ),
      _safeFetch(
        () => client.getPodcasts(includeEpisodes: true),
        const <PodcastChannel>[],
      ),
    ]);

    final recentAlbums = (results[0] as List<Album>)
        .take(_recentLimit)
        .toList(growable: false);
    final albums = (results[1] as List<Album>)
        .take(maxItems)
        .toList(growable: false);
    final artists = (results[2] as List<Artist>)
        .take(maxItems)
        .toList(growable: false);
    final playlists = (results[3] as List<Playlist>)
        .take(maxItems)
        .toList(growable: false);
    final genres = (results[4] as List<SubsonicGenre>)
        .where((g) => g.value.trim().isNotEmpty)
        .take(maxItems)
        .toList(growable: false);
    final radioStations = (results[5] as List<InternetRadioStation>)
        .where((s) => s.streamUrl.trim().isNotEmpty)
        .take(maxItems)
        .toList(growable: false);
    final podcastChannels = (results[6] as List<PodcastChannel>)
        .take(maxItems)
        .toList(growable: false);

    final isOnzoku = getServer()?.isOnzoku == true;
    final quickActions = <CarPlayQuickAction>[
      CarPlayQuickAction(
        kind: CarPlayQuickActionKind.quickPicks,
        title: l10n.coreCAutoQuickPicks,
        subtitle: isOnzoku
            ? l10n.coreCCarPlayDailyOnzokuPicks
            : l10n.coreCCarPlayInstantPersonalMix,
        systemIcon: 'wand.and.stars',
      ),
      CarPlayQuickAction(
        kind: CarPlayQuickActionKind.starred,
        title: l10n.coreCAutoStarredTracks,
        subtitle: l10n.coreCAutoYourFavoriteSongs,
        systemIcon: 'heart.fill',
      ),
      CarPlayQuickAction(
        kind: CarPlayQuickActionKind.shuffleAll,
        title: l10n.coreCAutoShuffleAll,
        subtitle: l10n.coreCCarPlayInstantLibraryRadio,
        systemIcon: 'shuffle',
      ),
      CarPlayQuickAction(
        kind: CarPlayQuickActionKind.downloads,
        title: l10n.navDownloads,
        subtitle: downloadedTracks.isEmpty
            ? l10n.downloadsEmptyTitle
            : l10n.coreCCarPlayTracksReadyOffline(downloadedTracks.length),
        systemIcon: 'arrow.down.circle.fill',
      ),
      if (queueTracks.isNotEmpty)
        CarPlayQuickAction(
          kind: CarPlayQuickActionKind.upNext,
          title: l10n.playerUpNext,
          subtitle: l10n.trackCountLabel(queueTracks.length),
          systemIcon: 'list.bullet',
        ),
      if (genres.isNotEmpty)
        CarPlayQuickAction(
          kind: CarPlayQuickActionKind.genres,
          title: l10n.libraryGenres,
          subtitle: '${genres.length}',
          systemIcon: 'guitars',
        ),
      if (radioStations.isNotEmpty)
        CarPlayQuickAction(
          kind: CarPlayQuickActionKind.radio,
          title: l10n.radioTitle,
          subtitle: l10n.radioLiveBadge,
          systemIcon: 'dot.radiowaves.left.and.right',
        ),
      if (podcastChannels.isNotEmpty)
        CarPlayQuickAction(
          kind: CarPlayQuickActionKind.podcasts,
          title: l10n.podcastsTitle,
          subtitle: '${podcastChannels.length}',
          systemIcon: 'mic.fill',
        ),
    ];

    return CarPlayRootTabData(
      isOffline: false,
      quickActions: quickActions,
      recentAlbums: recentAlbums,
      albums: albums,
      artists: artists,
      playlists: playlists,
      queueTracks: queueTracks,
      currentQueueIndex: currentQueueIndex,
      genres: genres,
      radioStations: radioStations,
      podcastChannels: podcastChannels,
    );
  }

  /// Loads tracks for the "Quick Picks" quick action (Onzoku `getOnzokuQuickPicks`
  /// with `getRandomSongs(size: 25)` fallback, or downloaded tracks offline).
  Future<List<Track>> loadQuickPicksTracks() async {
    final client = getClient();
    if (!isOffline() && client != null) {
      if (getServer()?.isOnzoku == true) {
        try {
          final picks = await client.getOnzokuQuickPicks();
          final seen = <String>{};
          final tracks = <Track>[];
          for (final pick in picks) {
            if (pick.seedTrack.id.isNotEmpty && seen.add(pick.seedTrack.id)) {
              tracks.add(pick.seedTrack);
            }
            for (final t in pick.heuristicPool) {
              if (t.id.isNotEmpty && seen.add(t.id)) {
                tracks.add(t);
              }
            }
          }
          if (tracks.isNotEmpty) return tracks;
        } catch (e) {
          logger?.warn(
            '[carplay] getOnzokuQuickPicks failed, falling back to random: $e',
          );
        }
      }
      final random = await _safeFetch(
        () => client.getRandomSongs(size: 25),
        const <Track>[],
      );
      if (random.isNotEmpty) return random;
    }
    return loadDownloadedTracks();
  }

  /// Plays Kikite Quick Picks immediately. Returns `true` if playback started.
  Future<bool> playQuickPicks() async {
    final tracks = await loadQuickPicksTracks();
    if (tracks.isEmpty) return false;
    await playTracks(tracks, startIndex: 0, shuffle: false);
    return true;
  }

  /// Loads starred tracks from server (or starred downloaded tracks offline).
  Future<List<Track>> loadStarredTracks() async {
    final client = getClient();
    if (!isOffline() && client != null) {
      final starred = await _safeFetch(
        () => client.getStarred2(),
        const SearchResult(),
      );
      if (starred.songs.isNotEmpty) return starred.songs;
    }
    return loadDownloadedTracks()
        .where((t) => t.starred.isNotEmpty)
        .toList(growable: false);
  }

  /// Plays starred tracks. Returns `true` if playback started.
  Future<bool> playStarredTracks({bool shuffle = false}) async {
    final tracks = await loadStarredTracks();
    if (tracks.isEmpty) return false;
    await playTracks(tracks, startIndex: 0, shuffle: shuffle);
    return true;
  }

  /// Shuffles random library tracks (online) or downloaded tracks (offline).
  Future<bool> playShuffleAll() async {
    final client = getClient();
    List<Track> tracks = const [];
    if (!isOffline() && client != null) {
      tracks = await _safeFetch(
        () => client.getRandomSongs(size: 40),
        const <Track>[],
      );
    }
    if (tracks.isEmpty) {
      tracks = loadDownloadedTracks();
    }
    if (tracks.isEmpty) return false;
    await playTracks(tracks, startIndex: 0, shuffle: true);
    return true;
  }

  /// Returns all completed offline-downloaded tracks.
  List<Track> loadDownloadedTracks() =>
      _completedTracksFrom(getDownloads()?.state);

  /// Returns the current live "Up Next" queue tracks (capped at [maxItems]).
  List<Track> loadUpNextQueue() {
    final tracks =
        getQueue?.call() ??
        _latestPlaybackState?.queue.items
            .map((item) => item.track)
            .toList(growable: false) ??
        const <Track>[];
    return tracks.take(maxItems).toList(growable: false);
  }

  /// Jumps directly to [index] in the current queue. Returns `true` on success.
  Future<bool> jumpToQueueIndex(int index) async {
    final queue = loadUpNextQueue();
    if (index < 0 || index >= queue.length) return false;
    final jump = onJumpToQueueIndex;
    if (jump != null) {
      await jump(index);
      return true;
    }
    await playTracks(queue, startIndex: index, shuffle: false);
    return true;
  }

  /// Loads browsable genres (online via `getGenres`, or derived from downloads offline).
  Future<List<SubsonicGenre>> loadGenres() async {
    final client = getClient();
    if (!isOffline() && client != null) {
      final online = await _safeFetch(
        () => client.getGenres(),
        const <SubsonicGenre>[],
      );
      final valid = online
          .where((g) => g.value.trim().isNotEmpty)
          .take(maxItems)
          .toList(growable: false);
      if (valid.isNotEmpty) return valid;
    }
    return _buildOfflineGenres(loadDownloadedTracks())
        .take(maxItems)
        .toList(growable: false);
  }

  /// Builds track list data for a [genre] drill-down view.
  Future<CarPlayTrackListData> buildGenreTrackItems(String genre) async {
    final trimmed = genre.trim();
    final client = getClient();
    if (!isOffline() && client != null && trimmed.isNotEmpty) {
      final songs = await _safeFetch(
        () => client.getSongsByGenre(trimmed, count: 50),
        const <Track>[],
      );
      if (songs.isNotEmpty) {
        return CarPlayTrackListData(
          title: trimmed,
          tracks: songs.take(maxItems).toList(growable: false),
        );
      }
    }
    final needle = trimmed.toLowerCase();
    final offlineTracks = loadDownloadedTracks()
        .where((t) => t.genre.trim().toLowerCase() == needle)
        .take(maxItems)
        .toList(growable: false);
    return CarPlayTrackListData(title: trimmed, tracks: offlineTracks);
  }

  /// Loads internet radio stations from the server (empty when offline or unsupported).
  Future<List<InternetRadioStation>> loadRadioStations() async {
    final client = getClient();
    if (isOffline() || client == null) return const [];
    final stations = await _safeFetch(
      () => client.getInternetRadioStations(),
      const <InternetRadioStation>[],
    );
    return stations
        .where((s) => s.streamUrl.trim().isNotEmpty)
        .take(maxItems)
        .toList(growable: false);
  }

  /// Plays a live [InternetRadioStation]. Returns `true` if playback started.
  Future<bool> playRadioStation(InternetRadioStation station) async {
    if (isOffline()) return false;
    final streamUrl = station.streamUrl.trim();
    if (streamUrl.isEmpty) return false;
    final handler = onPlayRadioStation;
    if (handler != null) {
      await handler(station);
      return true;
    }
    final track = Track(
      id: 'radio:${station.id.isNotEmpty ? station.id : streamUrl}',
      title: station.name.trim().isNotEmpty ? station.name.trim() : streamUrl,
      artist: _resolveL10n().radioTitle,
      album: station.homePageUrl.trim(),
      coverArt: station.coverArt.trim(),
      duration: 0,
      path: streamUrl,
    );
    await playTracks([track], startIndex: 0, shuffle: false);
    return true;
  }

  /// Loads subscribed podcast channels from the server (empty when offline or unsupported).
  Future<List<PodcastChannel>> loadPodcastChannels() async {
    final client = getClient();
    if (isOffline() || client == null) return const [];
    final channels = await _safeFetch(
      () => client.getPodcasts(includeEpisodes: true),
      const <PodcastChannel>[],
    );
    return channels.take(maxItems).toList(growable: false);
  }

  /// Loads playable episodes for a [PodcastChannel] (empty when offline).
  Future<List<PodcastEpisode>> loadPodcastEpisodes(
    PodcastChannel channel,
  ) async {
    if (isOffline()) return const [];
    var episodes = _playablePodcastEpisodes(channel.episodes);
    if (episodes.isEmpty) {
      final client = getClient();
      if (client != null) {
        final fetched = await _safeFetch(
          () => client.getPodcasts(includeEpisodes: true, id: channel.id),
          const <PodcastChannel>[],
        );
        if (fetched.isNotEmpty) {
          episodes = _playablePodcastEpisodes(fetched.first.episodes);
        }
      }
    }
    return episodes.take(maxItems).toList(growable: false);
  }

  /// Plays a podcast episode at [index] in [channel]. Returns `true` if playback started.
  Future<bool> playPodcastEpisode(PodcastChannel channel, int index) async {
    if (isOffline()) return false;
    final episodes = await loadPodcastEpisodes(channel);
    if (episodes.isEmpty) return false;
    final tracks = [
      for (final ep in episodes)
        Track(
          id: ep.track.id,
          title: ep.track.title,
          artist: ep.track.artist,
          album: ep.track.album.isNotEmpty ? ep.track.album : channel.title,
          coverArt: ep.track.coverArt.isNotEmpty
              ? ep.track.coverArt
              : channel.coverArt,
          duration: ep.track.duration,
          year: ep.track.year,
          genre: ep.track.genre,
          bitRate: ep.track.bitRate,
          suffix: ep.track.suffix,
          contentType: ep.track.contentType,
          size: ep.track.size,
          path: ep.track.path,
        ),
    ];
    final safeIndex = index.clamp(0, tracks.length - 1);
    await playTracks(tracks, startIndex: safeIndex, shuffle: false);
    return true;
  }

  /// Starts an Instant Mix / Similar Radio seeded from [track].
  /// Uses [onStartSimilarMix] when provided; otherwise queries `getSimilarSongs2`.
  Future<bool> startSimilarMix(Track track) async {
    if (onStartSimilarMix != null) {
      await onStartSimilarMix!(track);
      return true;
    }
    final client = getClient();
    if (isOffline() || client == null) return false;
    final similar = await _safeFetch(
      () => client.getSimilarSongs2(track.id, count: 25),
      const <Track>[],
    );
    if (similar.isEmpty) return false;
    final queue = <Track>[
      track,
      for (final t in similar)
        if (t.id != track.id) t,
    ];
    await playTracks(queue, startIndex: 0, shuffle: false);
    return true;
  }

  /// Builds track list data for an [album] drill-down view.
  Future<CarPlayTrackListData> buildAlbumTrackItems(Album album) async {
    final client = getClient();
    final offline = isOffline() || client == null;

    if (!offline) {
      if (album.songs.isNotEmpty) {
        return CarPlayTrackListData(
          title: album.name,
          tracks: album.songs.take(maxItems).toList(growable: false),
        );
      }
      final full = await _safeFetch<Album?>(
        () => client.getAlbum(album.id),
        null,
      );
      if (full != null && full.songs.isNotEmpty) {
        return CarPlayTrackListData(
          title: full.name.isNotEmpty ? full.name : album.name,
          tracks: full.songs.take(maxItems).toList(growable: false),
        );
      }
    }

    final downloads = getDownloads()?.state;
    final tracks = _offlineTracksForAlbum(downloads, album);
    return CarPlayTrackListData(
      title: album.name,
      tracks: tracks.take(maxItems).toList(growable: false),
    );
  }

  /// Builds track list data for a [playlist] drill-down view.
  Future<CarPlayTrackListData> buildPlaylistTrackItems(
    Playlist playlist,
  ) async {
    final client = getClient();
    final offline = isOffline() || client == null;

    if (!offline) {
      if (playlist.entries.isNotEmpty) {
        return CarPlayTrackListData(
          title: playlist.name,
          tracks: playlist.entries.take(maxItems).toList(growable: false),
        );
      }
      final full = await _safeFetch<Playlist?>(
        () => client.getPlaylist(playlist.id),
        null,
      );
      if (full != null && full.entries.isNotEmpty) {
        return CarPlayTrackListData(
          title: full.name.isNotEmpty ? full.name : playlist.name,
          tracks: full.entries.take(maxItems).toList(growable: false),
        );
      }
    }

    final downloads = getDownloads()?.state;
    final tracks = _offlineTracksForPlaylist(downloads, playlist);
    return CarPlayTrackListData(
      title: playlist.name,
      tracks: tracks.take(maxItems).toList(growable: false),
    );
  }

  /// Loads albums for an [artist] drill-down view.
  Future<List<Album>> loadArtistAlbums(Artist artist) async {
    final client = getClient();
    final offline = isOffline() || client == null;

    if (!offline) {
      if (artist.albums.isNotEmpty) {
        return artist.albums.take(maxItems).toList(growable: false);
      }
      final full = await _safeFetch<Artist?>(
        () => client.getArtist(artist.id),
        null,
      );
      if (full != null) {
        return full.albums.take(maxItems).toList(growable: false);
      }
    }

    final downloads = getDownloads()?.state;
    final completed = _completedTracksFrom(downloads);
    final allOfflineAlbums = _buildOfflineAlbums(
      downloads,
      completed,
      unknownAlbumTitle: _resolveL10n().coreCUnknownAlbum,
    );
    final lowerName = artist.name.toLowerCase();
    return allOfflineAlbums
        .where(
          (a) =>
              (artist.id.isNotEmpty && a.artistId == artist.id) ||
              a.artist.toLowerCase() == lowerName,
        )
        .take(maxItems)
        .toList(growable: false);
  }

  /// Handles a Siri `INPlayMediaIntent` voice search request.
  /// Returns `true` if matching tracks were found and playback started.
  Future<bool> handleSiriPlayFromSearch({
    required String query,
    String mediaType = 'any',
    bool shuffle = false,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return playShuffleAll();
    }

    final client = getClient();
    if (!isOffline() && client != null) {
      final result = await _safeFetch(
        () => client.search3(
          trimmed,
          artistCount: 5,
          albumCount: 5,
          songCount: 25,
        ),
        const SearchResult(),
      );

      if (mediaType == 'album' && result.albums.isNotEmpty) {
        final data = await buildAlbumTrackItems(result.albums.first);
        if (data.tracks.isNotEmpty) {
          await playTracks(data.tracks, startIndex: 0, shuffle: shuffle);
          return true;
        }
      }

      if (mediaType == 'artist' && result.artists.isNotEmpty) {
        final artist = result.artists.first;
        final top = await _safeFetch(
          () => client.getTopSongs(artist.name, count: 25),
          const <Track>[],
        );
        if (top.isNotEmpty) {
          await playTracks(top, startIndex: 0, shuffle: shuffle);
          return true;
        }
        final albums = await loadArtistAlbums(artist);
        if (albums.isNotEmpty) {
          final data = await buildAlbumTrackItems(albums.first);
          if (data.tracks.isNotEmpty) {
            await playTracks(data.tracks, startIndex: 0, shuffle: shuffle);
            return true;
          }
        }
      }

      if (result.songs.isNotEmpty) {
        await playTracks(result.songs, startIndex: 0, shuffle: shuffle);
        return true;
      }

      if (result.albums.isNotEmpty) {
        final data = await buildAlbumTrackItems(result.albums.first);
        if (data.tracks.isNotEmpty) {
          await playTracks(data.tracks, startIndex: 0, shuffle: shuffle);
          return true;
        }
      }

      if (result.artists.isNotEmpty) {
        final albums = await loadArtistAlbums(result.artists.first);
        if (albums.isNotEmpty) {
          final data = await buildAlbumTrackItems(albums.first);
          if (data.tracks.isNotEmpty) {
            await playTracks(data.tracks, startIndex: 0, shuffle: shuffle);
            return true;
          }
        }
      }
    }

    // Offline / local fallback search across downloaded tracks.
    final needle = trimmed.toLowerCase();
    final localMatches = loadDownloadedTracks()
        .where(
          (t) =>
              t.title.toLowerCase().contains(needle) ||
              t.artist.toLowerCase().contains(needle) ||
              t.album.toLowerCase().contains(needle),
        )
        .toList(growable: false);
    if (localMatches.isNotEmpty) {
      await playTracks(localMatches, startIndex: 0, shuffle: shuffle);
      return true;
    }

    return false;
  }

  /// Refreshes and installs Kikite's 4-tab [CPTabBarTemplate] as the CarPlay root.
  Future<void> refreshRootTemplate() => _refreshRootTemplate();

  Future<void> _refreshRootTemplate() async {
    if (!_initialized || _disposed) return;
    final gen = ++_rootRefreshGeneration;
    try {
      final data = await buildRootTabData();
      if (_disposed || gen != _rootRefreshGeneration) return;

      final root = CPTabBarTemplate(
        templates: [
          _buildForYouTab(data),
          _buildAlbumsTab(data.albums),
          _buildArtistsTab(data.artists),
          _buildPlaylistsTab(data.playlists),
        ],
      );
      if (_disposed || gen != _rootRefreshGeneration) return;
      await FlutterCarplay.setRootTemplate(rootTemplate: root, animated: false);
    } catch (e) {
      logger?.warn('[carplay] Failed to set root template: $e');
    }
  }

  CPListTemplate _buildForYouTab(CarPlayRootTabData data) {
    final l10n = _resolveL10n();
    final quickItems = <CPListItem>[
      for (final action in data.quickActions)
        CPListItem(
          text: action.title,
          detailText: action.subtitle,
          image: 'sfsymbol:${action.systemIcon}',
          accessoryType:
              action.kind == CarPlayQuickActionKind.downloads ||
                  action.kind == CarPlayQuickActionKind.upNext ||
                  action.kind == CarPlayQuickActionKind.genres ||
                  action.kind == CarPlayQuickActionKind.radio ||
                  action.kind == CarPlayQuickActionKind.podcasts
              ? CPListItemAccessoryType.disclosureIndicator
              : CPListItemAccessoryType.none,
          onPress: (complete, _) async {
            try {
              await _handleQuickActionPress(action.kind);
            } catch (e) {
              logger?.warn('[carplay] Quick action ${action.kind.name} failed: $e');
            } finally {
              complete();
            }
          },
        ),
    ];

    final recentItems = <CPListItem>[
      for (final album in data.recentAlbums) _buildAlbumItem(album),
    ];

    final sections = <CPListSection>[
      CPListSection(header: l10n.coreCCarPlayQuickActions, items: quickItems),
      if (recentItems.isNotEmpty)
        CPListSection(
          header: data.isOffline
              ? l10n.coreCAutoDownloadedAlbums
              : l10n.miscRecentlyPlayedTitle,
          items: recentItems,
        ),
    ];

    return CPListTemplate(
      title: l10n.coreCAutoForYou,
      tabTitle: l10n.coreCAutoForYou,
      systemIcon: 'sparkles',
      sections: sections,
      emptyViewTitleVariants: [l10n.libraryEmpty],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayForYouEmptySubtitle],
    );
  }

  Future<void> _handleQuickActionPress(CarPlayQuickActionKind kind) async {
    switch (kind) {
      case CarPlayQuickActionKind.quickPicks:
        if (await playQuickPicks()) {
          await FlutterCarplay.showSharedNowPlaying(animated: true);
        }
      case CarPlayQuickActionKind.starred:
        if (await playStarredTracks()) {
          await FlutterCarplay.showSharedNowPlaying(animated: true);
        }
      case CarPlayQuickActionKind.shuffleAll:
        if (await playShuffleAll()) {
          await FlutterCarplay.showSharedNowPlaying(animated: true);
        }
      case CarPlayQuickActionKind.shuffleDownloads:
        final tracks = loadDownloadedTracks();
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: true);
          await FlutterCarplay.showSharedNowPlaying(animated: true);
        }
      case CarPlayQuickActionKind.downloads:
        await _pushDownloadsTemplate();
      case CarPlayQuickActionKind.upNext:
        await _pushUpNextTemplate();
      case CarPlayQuickActionKind.genres:
        await _pushGenresTemplate();
      case CarPlayQuickActionKind.radio:
        await _pushRadioStationsTemplate();
      case CarPlayQuickActionKind.podcasts:
        await _pushPodcastChannelsTemplate();
    }
  }

  CPListTemplate _buildAlbumsTab(List<Album> albums) {
    final l10n = _resolveL10n();
    return CPListTemplate(
      title: l10n.libraryAlbums,
      tabTitle: l10n.libraryAlbums,
      systemIcon: 'square.stack',
      sections: [
        CPListSection(items: [for (final album in albums) _buildAlbumItem(album)]),
      ],
      emptyViewTitleVariants: [l10n.coreCCarPlayNoAlbums],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoAlbumsSubtitle],
    );
  }

  CPListTemplate _buildArtistsTab(List<Artist> artists) {
    final l10n = _resolveL10n();
    return CPListTemplate(
      title: l10n.libraryArtists,
      tabTitle: l10n.libraryArtists,
      systemIcon: 'music.mic',
      sections: [
        CPListSection(
          items: [
            for (final artist in artists)
              CPListItem(
                text: artist.name,
                detailText: artist.albumCount > 0
                    ? l10n.albumCountLabel(artist.albumCount)
                    : null,
                image: _resolveCoverImage(artist.preferredCoverId),
                accessoryType: CPListItemAccessoryType.disclosureIndicator,
                onPress: (complete, _) async {
                  try {
                    await _pushArtistAlbumsTemplate(artist);
                  } catch (e) {
                    logger?.warn('[carplay] Artist press failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.coreCCarPlayNoArtists],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoArtistsSubtitle],
    );
  }

  CPListTemplate _buildPlaylistsTab(List<Playlist> playlists) {
    final l10n = _resolveL10n();
    return CPListTemplate(
      title: l10n.libraryPlaylists,
      tabTitle: l10n.libraryPlaylists,
      systemIcon: 'music.note.list',
      sections: [
        CPListSection(
          items: [
            for (final playlist in playlists)
              CPListItem(
                text: playlist.name,
                detailText: playlist.songCount > 0
                    ? l10n.trackCountLabel(playlist.songCount)
                    : null,
                image: _resolveCoverImage(playlist.displayCoverArt),
                accessoryType: CPListItemAccessoryType.disclosureIndicator,
                onPress: (complete, _) async {
                  try {
                    await _pushPlaylistTracksTemplate(playlist);
                  } catch (e) {
                    logger?.warn('[carplay] Playlist press failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.coreCCarPlayNoPlaylists],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoPlaylistsSubtitle],
    );
  }

  CPListItem _buildAlbumItem(Album album) {
    return CPListItem(
      text: album.name,
      detailText: album.formattedArtist.isNotEmpty
          ? album.formattedArtist
          : null,
      image: _resolveCoverImage(album.coverArt),
      accessoryType: CPListItemAccessoryType.disclosureIndicator,
      onPress: (complete, _) async {
        try {
          await _pushAlbumTracksTemplate(album);
        } catch (e) {
          logger?.warn('[carplay] Album press failed: $e');
        } finally {
          complete();
        }
      },
    );
  }

  Future<void> _pushAlbumTracksTemplate(Album album) async {
    final data = await buildAlbumTrackItems(album);
    await _pushTrackListTemplate(data);
  }

  Future<void> _pushPlaylistTracksTemplate(Playlist playlist) async {
    final data = await buildPlaylistTrackItems(playlist);
    await _pushTrackListTemplate(data);
  }

  Future<void> _pushDownloadsTemplate() async {
    final tracks = loadDownloadedTracks().take(maxItems).toList(growable: false);
    await _pushTrackListTemplate(
      CarPlayTrackListData(title: _resolveL10n().navDownloads, tracks: tracks),
    );
  }

  Future<void> _pushUpNextTemplate() async {
    final l10n = _resolveL10n();
    final queue = loadUpNextQueue();
    final currentIndex =
        getCurrentQueueIndex?.call() ??
        _latestPlaybackState?.queue.currentIndex ??
        -1;
    final template = CPListTemplate(
      title: l10n.playerUpNext,
      sections: [
        CPListSection(
          items: [
            for (var i = 0; i < queue.length; i++)
              CPListItem(
                text: queue[i].title,
                detailText: queue[i].formattedArtist.isNotEmpty
                    ? queue[i].formattedArtist
                    : queue[i].album,
                image: _resolveCoverImage(queue[i].coverArt),
                isPlaying: i == currentIndex,
                onPress: (complete, _) async {
                  try {
                    if (await jumpToQueueIndex(i)) {
                      await FlutterCarplay.showSharedNowPlaying(animated: true);
                    }
                  } catch (e) {
                    logger?.warn('[carplay] Up Next jump failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.coreCCarPlayNoTracks],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoTracksSubtitle],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  Future<void> _pushGenresTemplate() async {
    final l10n = _resolveL10n();
    final genres = await loadGenres();
    final template = CPListTemplate(
      title: l10n.libraryGenres,
      sections: [
        CPListSection(
          items: [
            for (final genre in genres)
              CPListItem(
                text: genre.value,
                detailText: genre.songCount > 0
                    ? l10n.trackCountLabel(genre.songCount)
                    : null,
                image: 'sfsymbol:guitars',
                accessoryType: CPListItemAccessoryType.disclosureIndicator,
                onPress: (complete, _) async {
                  try {
                    final data = await buildGenreTrackItems(genre.value);
                    await _pushTrackListTemplate(data);
                  } catch (e) {
                    logger?.warn('[carplay] Genre press failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.libraryEmpty],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoTracksSubtitle],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  Future<void> _pushRadioStationsTemplate() async {
    final l10n = _resolveL10n();
    final stations = await loadRadioStations();
    final template = CPListTemplate(
      title: l10n.radioTitle,
      sections: [
        CPListSection(
          items: [
            for (final station in stations)
              CPListItem(
                text: station.name.trim().isNotEmpty
                    ? station.name.trim()
                    : station.streamUrl,
                detailText: station.homePageUrl.trim().isNotEmpty
                    ? station.homePageUrl.trim()
                    : l10n.radioLiveBadge,
                image:
                    _resolveCoverImage(station.coverArt) ??
                    'sfsymbol:dot.radiowaves.left.and.right',
                onPress: (complete, _) async {
                  try {
                    if (await playRadioStation(station)) {
                      await FlutterCarplay.showSharedNowPlaying(animated: true);
                    }
                  } catch (e) {
                    logger?.warn('[carplay] Radio station press failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.radioNoStations],
      emptyViewSubtitleVariants: [l10n.radioNoStationsHint],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  Future<void> _pushPodcastChannelsTemplate() async {
    final l10n = _resolveL10n();
    final channels = await loadPodcastChannels();
    final template = CPListTemplate(
      title: l10n.podcastsTitle,
      sections: [
        CPListSection(
          items: [
            for (final channel in channels)
              CPListItem(
                text: channel.title.trim().isNotEmpty
                    ? channel.title.trim()
                    : channel.url,
                detailText: channel.episodes.isNotEmpty
                    ? l10n.miscPodcastEpisodeCount(
                        _playablePodcastEpisodes(channel.episodes).length,
                      )
                    : null,
                image:
                    _resolveCoverImage(channel.coverArt) ?? 'sfsymbol:mic.fill',
                accessoryType: CPListItemAccessoryType.disclosureIndicator,
                onPress: (complete, _) async {
                  try {
                    await _pushPodcastEpisodesTemplate(channel);
                  } catch (e) {
                    logger?.warn('[carplay] Podcast channel press failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.podcastsNoSubscriptions],
      emptyViewSubtitleVariants: [l10n.miscPodcastNoSubscriptionsHint],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  Future<void> _pushPodcastEpisodesTemplate(PodcastChannel channel) async {
    final l10n = _resolveL10n();
    final episodes = await loadPodcastEpisodes(channel);
    final template = CPListTemplate(
      title: channel.title.trim().isNotEmpty ? channel.title.trim() : channel.url,
      sections: [
        CPListSection(
          items: [
            for (var i = 0; i < episodes.length; i++)
              CPListItem(
                text: episodes[i].title,
                detailText: episodes[i].artist.isNotEmpty
                    ? episodes[i].artist
                    : channel.title,
                image: _resolveCoverImage(
                  episodes[i].coverArt.isNotEmpty
                      ? episodes[i].coverArt
                      : channel.coverArt,
                ),
                onPress: (complete, _) async {
                  try {
                    if (await playPodcastEpisode(channel, i)) {
                      await FlutterCarplay.showSharedNowPlaying(animated: true);
                    }
                  } catch (e) {
                    logger?.warn('[carplay] Podcast episode press failed: $e');
                  } finally {
                    complete();
                  }
                },
              ),
          ],
        ),
      ],
      emptyViewTitleVariants: [l10n.podcastsNoEpisodes],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoTracksSubtitle],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  Future<void> _pushArtistAlbumsTemplate(Artist artist) async {
    final l10n = _resolveL10n();
    final albums = await loadArtistAlbums(artist);
    final template = CPListTemplate(
      title: artist.name,
      sections: [
        CPListSection(items: [for (final album in albums) _buildAlbumItem(album)]),
      ],
      emptyViewTitleVariants: [l10n.coreCCarPlayNoAlbums],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayArtistNoAlbumsSubtitle],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  Future<void> _pushTrackListTemplate(CarPlayTrackListData data) async {
    final l10n = _resolveL10n();
    final tracks = data.tracks;
    final currentTrackId = _latestPlaybackState?.currentTrack?.id;
    final sections = <CPListSection>[];

    if (data.showShuffleRow && tracks.isNotEmpty) {
      sections.add(
        CPListSection(
          items: [
            CPListItem(
              text: l10n.commonShuffle,
              detailText: l10n.trackCountLabel(tracks.length),
              image: 'sfsymbol:shuffle',
              onPress: (complete, _) async {
                try {
                  await playTracks(tracks, startIndex: 0, shuffle: true);
                  await FlutterCarplay.showSharedNowPlaying(animated: true);
                } catch (e) {
                  logger?.warn('[carplay] Shuffle track list failed: $e');
                } finally {
                  complete();
                }
              },
            ),
          ],
        ),
      );
    }

    sections.add(
      CPListSection(
        items: [
          for (var i = 0; i < tracks.length; i++)
            CPListItem(
              text: tracks[i].title,
              detailText: tracks[i].formattedArtist.isNotEmpty
                  ? tracks[i].formattedArtist
                  : tracks[i].album,
              image: _resolveCoverImage(tracks[i].coverArt),
              isPlaying: currentTrackId != null && tracks[i].id == currentTrackId,
              onPress: (complete, _) async {
                try {
                  await playTracks(tracks, startIndex: i, shuffle: false);
                  await FlutterCarplay.showSharedNowPlaying(animated: true);
                } catch (e) {
                  logger?.warn('[carplay] Track press failed: $e');
                } finally {
                  complete();
                }
              },
            ),
        ],
      ),
    );

    final template = CPListTemplate(
      title: data.title,
      sections: sections,
      emptyViewTitleVariants: [l10n.coreCCarPlayNoTracks],
      emptyViewSubtitleVariants: [l10n.coreCCarPlayNoTracksSubtitle],
    );
    await FlutterCarplay.push(template: template, animated: true);
  }

  String? _resolveCoverImage(String coverId) {
    if (coverId.isEmpty) return null;
    final localCover = getDownloads()?.state.localCoverPathFor(coverId);
    if (localCover != null && localCover.isNotEmpty) {
      return localCover.startsWith('file://')
          ? localCover
          : 'file://$localCover';
    }
    if (isOffline()) return null;
    final uri = buildCoverArtUri(getServer(), coverId, size: 256);
    return uri?.toString();
  }

  Future<T> _safeFetch<T>(Future<T> Function() fetch, T fallback) async {
    try {
      return await fetch();
    } catch (e) {
      logger?.warn('[carplay] Fetch failed: $e');
      return fallback;
    }
  }

  static List<Track> _completedTracksFrom(DownloadsState? state) {
    if (state == null) return const [];
    return [for (final entry in state.completedTracks) entry.track];
  }

  static List<SubsonicGenre> _buildOfflineGenres(List<Track> completedTracks) {
    final counts = <String, int>{};
    final displayNames = <String, String>{};
    for (final track in completedTracks) {
      final raw = track.genre.trim();
      if (raw.isEmpty) continue;
      final key = raw.toLowerCase();
      displayNames.putIfAbsent(key, () => raw);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final genres = [
      for (final entry in counts.entries)
        SubsonicGenre(
          value: displayNames[entry.key]!,
          songCount: entry.value,
        ),
    ]..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return genres;
  }

  static List<PodcastEpisode> _playablePodcastEpisodes(
    List<PodcastEpisode> episodes,
  ) {
    return episodes
        .where(
          (e) =>
              e.streamId.isNotEmpty ||
              e.status == 'completed' ||
              (e.status.isEmpty && e.id.isNotEmpty),
        )
        .toList(growable: false);
  }

  static List<Album> _buildOfflineAlbums(
    DownloadsState? downloads,
    List<Track> completedTracks, {
    String unknownAlbumTitle = 'Unknown Album',
  }) {
    final byId = <String, Album>{};
    if (downloads != null) {
      for (final container in downloads.albums) {
        final matchingTracks = <Track>[];
        for (final tid in container.trackIds) {
          final entry = downloads.tracks[tid];
          if (entry != null && entry.status == DownloadTaskStatus.completed) {
            matchingTracks.add(entry.track);
          }
        }
        if (matchingTracks.isEmpty) continue;
        final first = matchingTracks.first;
        byId[container.id] = Album(
          id: container.id,
          name: container.title,
          artist: container.subtitle.isNotEmpty
              ? container.subtitle
              : first.artist,
          artistId: first.artistId,
          coverArt: container.coverId.isNotEmpty
              ? container.coverId
              : first.coverArt,
          songCount: matchingTracks.length,
          songs: matchingTracks,
        );
      }
    }

    // Group any standalone downloaded tracks by albumId / album name.
    final grouped = <String, List<Track>>{};
    for (final track in completedTracks) {
      final key = track.albumId.isNotEmpty ? track.albumId : track.album;
      if (key.isEmpty || byId.containsKey(key)) continue;
      grouped.putIfAbsent(key, () => []).add(track);
    }
    for (final entry in grouped.entries) {
      final first = entry.value.first;
      byId[entry.key] = Album(
        id: entry.key,
        name: first.album.isNotEmpty ? first.album : unknownAlbumTitle,
        artist: first.artist,
        artistId: first.artistId,
        coverArt: first.coverArt,
        songCount: entry.value.length,
        songs: entry.value,
      );
    }

    return byId.values.toList(growable: false);
  }

  static List<Artist> _buildOfflineArtists(List<Track> completedTracks) {
    final albumSetsByArtist = <String, Set<String>>{};
    final artistByKey = <String, Artist>{};

    for (final track in completedTracks) {
      final name = track.artist.trim();
      if (name.isEmpty) continue;
      final key = track.artistId.isNotEmpty
          ? track.artistId
          : name.toLowerCase();
      final albumKey = track.albumId.isNotEmpty ? track.albumId : track.album;
      if (albumKey.isNotEmpty) {
        albumSetsByArtist.putIfAbsent(key, () => {}).add(albumKey);
      }
      artistByKey.putIfAbsent(
        key,
        () => Artist(
          id: track.artistId.isNotEmpty ? track.artistId : key,
          name: name,
          coverArt: track.coverArt,
        ),
      );
    }

    final artists = [
      for (final entry in artistByKey.entries)
        Artist(
          id: entry.value.id,
          name: entry.value.name,
          albumCount: albumSetsByArtist[entry.key]?.length ?? 0,
          coverArt: entry.value.coverArt,
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return artists;
  }

  static List<Playlist> _buildOfflinePlaylists(DownloadsState? downloads) {
    if (downloads == null) return const [];
    final out = <Playlist>[];
    for (final container in downloads.playlists) {
      final entries = <Track>[];
      for (final tid in container.trackIds) {
        final entry = downloads.tracks[tid];
        if (entry != null && entry.status == DownloadTaskStatus.completed) {
          entries.add(entry.track);
        }
      }
      if (entries.isEmpty) continue;
      out.add(
        Playlist(
          id: container.id,
          name: container.title,
          coverArt: container.coverId,
          songCount: entries.length,
          entries: entries,
        ),
      );
    }
    return out;
  }

  static List<Track> _offlineTracksForAlbum(
    DownloadsState? downloads,
    Album album,
  ) {
    if (album.songs.isNotEmpty) return album.songs;
    if (downloads == null) return const [];
    for (final c in downloads.albums) {
      if (c.id == album.id) {
        final tracks = <Track>[];
        for (final tid in c.trackIds) {
          final entry = downloads.tracks[tid];
          if (entry != null && entry.status == DownloadTaskStatus.completed) {
            tracks.add(entry.track);
          }
        }
        if (tracks.isNotEmpty) return tracks;
      }
    }
    return [
      for (final entry in downloads.completedTracks)
        if ((album.id.isNotEmpty && entry.track.albumId == album.id) ||
            (album.name.isNotEmpty && entry.track.album == album.name))
          entry.track,
    ];
  }

  static List<Track> _offlineTracksForPlaylist(
    DownloadsState? downloads,
    Playlist playlist,
  ) {
    if (playlist.entries.isNotEmpty) return playlist.entries;
    if (downloads == null) return const [];
    for (final c in downloads.playlists) {
      if (c.id == playlist.id) {
        return [
          for (final tid in c.trackIds)
            if (downloads.tracks[tid] != null &&
                downloads.tracks[tid]!.status == DownloadTaskStatus.completed)
              downloads.tracks[tid]!.track,
        ];
      }
    }
    return const [];
  }
}
