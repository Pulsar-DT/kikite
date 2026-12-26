import 'dart:ui' show Locale;

import 'package:audio_service/audio_service.dart' as asvc;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;

import '../../l10n/l10n.dart';
import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../downloads/download_manager.dart';
import '../logging/app_logger.dart';
import '../mix/mix_engine.dart';

/// Release Android `ContentProvider` authority registered in `AndroidManifest.xml`
/// for proxying and caching Android Auto cover art.
const String releaseAndroidAutoArtAuthority = 'com.pulsar.kikite.media';

/// Debug Android `ContentProvider` authority (`applicationIdSuffix = ".dev"`).
const String debugAndroidAutoArtAuthority = 'com.pulsar.kikite.dev.media';

/// Default Android `ContentProvider` authority resolved for the current build mode.
String get defaultAndroidAutoArtAuthority =>
    kDebugMode ? debugAndroidAutoArtAuthority : releaseAndroidAutoArtAuthority;

/// MethodChannel bridge for configuring Android's `MediaItemContentProvider`
/// (dynamic authority resolution and allowed server origin allowlisting).
abstract final class AndroidMediaProviderBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.pulsar.kikite/media_art',
  );

  /// Resolves the active `MediaItemContentProvider` authority from Android,
  /// falling back to [defaultAndroidAutoArtAuthority] when unavailable.
  static Future<String> resolveAuthority() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return defaultAndroidAutoArtAuthority;
    }
    try {
      final result = await _channel.invokeMethod<String>('getArtAuthority');
      if (result != null && result.trim().isNotEmpty) {
        return result.trim();
      }
    } catch (_) {
      // Gracefully fall back when the native channel is unavailable (e.g. tests).
    }
    return defaultAndroidAutoArtAuthority;
  }

  /// Pushes normalized server origins (`scheme://authority`) to Android's
  /// `MediaItemContentProvider.setAllowedOrigins`. Gracefully no-ops if unavailable.
  static Future<void> setAllowedOrigins(Iterable<String> serverUrls) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final origins = normalizeAllowedOrigins(serverUrls);
    try {
      await _channel.invokeMethod<void>('setAllowedOrigins', origins);
    } catch (_) {
      // Gracefully no-op when the native channel is unavailable (e.g. tests).
    }
  }

  /// Extracts unique normalized `scheme://authority` origins from [serverUrls].
  static List<String> normalizeAllowedOrigins(Iterable<String> serverUrls) {
    final origins = <String>{};
    for (final raw in serverUrls) {
      final normalized = normalizeServerUrl(raw);
      if (normalized.isEmpty) continue;
      final uri = Uri.tryParse(normalized);
      if (uri == null || uri.host.isEmpty) continue;
      final scheme = uri.scheme.toLowerCase();
      if (scheme != 'http' && scheme != 'https') continue;
      origins.add('$scheme://${uri.authority.toLowerCase()}');
    }
    return origins.toList(growable: false);
  }
}

/// Android Auto media browser content style hint keys and values.
abstract final class AndroidAutoContentStyle {
  static const String browsableHint =
      'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT';
  static const String playableHint =
      'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT';
  static const String groupTitleHint =
      'android.media.browse.CONTENT_STYLE_GROUP_TITLE_HINT';

  static const int listItemHintValue = 1;
  static const int gridItemHintValue = 2;
}

/// Custom Android Auto Now-Playing action names handled by [KikiteMobileAudioHandler].
abstract final class AndroidAutoCustomActions {
  static const String toggleFavorite = 'kikite_toggle_favorite';
  static const String startMix = 'kikite_start_mix';
}

/// Canonical media IDs and prefixes for Kikite's Android Auto browse tree.
abstract final class AndroidAutoMediaIds {
  static const String root = asvc.AudioService.browsableRootId;
  static const String forYou = 'kikite:for_you';
  static const String albums = 'kikite:albums';
  static const String artists = 'kikite:artists';
  static const String playlists = 'kikite:playlists';
  static const String upNext = 'kikite:up_next';
  static const String genres = 'kikite:genres';
  static const String radio = 'kikite:radio';
  static const String podcasts = 'kikite:podcasts';

  static const String quickPicks = 'kikite:quick_picks';
  static const String quickPickPrefix = 'kikite:quick_pick:';
  static const String starred = 'kikite:starred';
  static const String starredTrackPrefix = 'kikite:starred_track:';
  static const String shuffleAll = 'kikite:shuffle_all';
  static const String downloads = 'kikite:downloads';
  static const String shuffleDownloads = 'kikite:shuffle_downloads';
  static const String upNextTrackPrefix = 'kikite:up_next_track:';
  static const String genrePrefix = 'kikite:genre:';
  static const String genreShufflePrefix = 'kikite:genre_shuffle:';
  static const String genreTrackPrefix = 'kikite:genre_track:';
  static const String radioStationPrefix = 'kikite:radio_station:';
  static const String podcastChannelPrefix = 'kikite:podcast_channel:';
  static const String podcastEpisodePrefix = 'kikite:podcast_episode:';

  static const String albumPrefix = 'kikite:album:';
  static const String albumShufflePrefix = 'kikite:album_shuffle:';
  static const String artistPrefix = 'kikite:artist:';
  static const String playlistPrefix = 'kikite:playlist:';
  static const String playlistShufflePrefix = 'kikite:playlist_shuffle:';
  static const String albumTrackPrefix = 'kikite:album_track:';
  static const String playlistTrackPrefix = 'kikite:playlist_track:';
  static const String trackPrefix = 'kikite:track:';

  static String quickPickId(String id) => '$quickPickPrefix$id';
  static String starredTrackId(int index) => '$starredTrackPrefix$index';
  static String upNextTrackId(int index) => '$upNextTrackPrefix$index';
  static String genreId(String genre) =>
      '$genrePrefix${Uri.encodeComponent(genre)}';
  static String genreShuffleId(String genre) =>
      '$genreShufflePrefix${Uri.encodeComponent(genre)}';
  static String genreTrackId(String genre, int index) =>
      '$genreTrackPrefix${Uri.encodeComponent(genre)}:$index';
  static String radioStationId(String id) => '$radioStationPrefix$id';
  static String podcastChannelId(String channelId) =>
      '$podcastChannelPrefix$channelId';
  static String podcastEpisodeId(String channelId, int index) =>
      '$podcastEpisodePrefix$channelId:$index';
  static String albumId(String id) => '$albumPrefix$id';
  static String albumShuffleId(String id) => '$albumShufflePrefix$id';
  static String artistId(String id) => '$artistPrefix$id';
  static String playlistId(String id) => '$playlistPrefix$id';
  static String playlistShuffleId(String id) => '$playlistShufflePrefix$id';
  static String albumTrackId(String albumId, int index) =>
      '$albumTrackPrefix$albumId:$index';
  static String playlistTrackId(String playlistId, int index) =>
      '$playlistTrackPrefix$playlistId:$index';
  static String trackId(String id) => '$trackPrefix$id';
}

/// Converts a remote `http(s)` or local `file://` artwork URI into a `content://`
/// URI served by `MediaItemContentProvider` so Android Auto can load and cache it.
Uri? buildAndroidAutoArtUri(
  Uri? artUri, {
  String? authority,
}) {
  if (artUri == null) return null;
  final resolvedAuthority = authority ?? defaultAndroidAutoArtAuthority;
  final scheme = artUri.scheme.toLowerCase();
  if (scheme == 'http' || scheme == 'https') {
    if (artUri.authority.isEmpty) return null;
    final path = artUri.path.isEmpty ? '/' : artUri.path;
    return Uri(
      scheme: 'content',
      host: resolvedAuthority,
      path: path,
      query: artUri.hasQuery ? artUri.query : null,
      fragment: '$scheme://${artUri.authority}',
    );
  }
  if (scheme == 'file') {
    final path = artUri.path;
    if (path.isEmpty) return null;
    return Uri(
      scheme: 'content',
      host: resolvedAuthority,
      path: path,
    );
  }
  if (scheme == 'content') {
    return artUri;
  }
  return null;
}

/// Interface for Android Auto MediaBrowser browse, search, playback, and custom actions.
abstract interface class AndroidAutoMediaHandler {
  Future<List<asvc.MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]);

  Future<asvc.MediaItem?> getMediaItem(String mediaId);

  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]);

  Future<List<asvc.MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]);

  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]);

  Future<void> handleCustomAction(
    String name, [
    Map<String, dynamic>? extras,
  ]);
}

/// Kikite + Onzoku Android Auto browse, search, and playback delegate.
class AndroidAutoBrowseDelegate implements AndroidAutoMediaHandler {
  AndroidAutoBrowseDelegate({
    required this.getClient,
    required this.getServer,
    this.getDownloads,
    this.getDownloadsState,
    required this.playTracks,
    bool Function()? isOffline,
    this.onToggleFavorite,
    this.onStartMix,
    this.getCurrentTrackId,
    this.getCurrentTrack,
    this.getQueue,
    this.getCurrentQueueIndex,
    this.onJumpToQueueIndex,
    this.onPlayRadioStation,
    String? contentProviderAuthority,
    this.localeCodeProvider,
    this.logger,
  }) : isOffline = isOffline ?? _defaultOnline,
       contentProviderAuthority =
           contentProviderAuthority ?? defaultAndroidAutoArtAuthority;

  static bool _defaultOnline() => false;

  static const int _maxArtists = 250;
  static const Map<String, dynamic> _listStyleExtras = {
    AndroidAutoContentStyle.browsableHint:
        AndroidAutoContentStyle.listItemHintValue,
    AndroidAutoContentStyle.playableHint:
        AndroidAutoContentStyle.listItemHintValue,
  };

  final SubsonicClient? Function() getClient;
  final ServerConfig? Function() getServer;
  final DownloadManager? Function()? getDownloads;
  final DownloadsState? Function()? getDownloadsState;
  final Future<void> Function(
    List<Track> tracks, {
    int startIndex,
    bool shuffle,
  })
  playTracks;
  final bool Function() isOffline;
  final Future<void> Function(String trackId)? onToggleFavorite;
  final Future<void> Function(String trackId)? onStartMix;
  final String? Function()? getCurrentTrackId;
  final Track? Function()? getCurrentTrack;
  final List<Track> Function()? getQueue;
  final int Function()? getCurrentQueueIndex;
  final Future<void> Function(int index)? onJumpToQueueIndex;
  final Future<void> Function(InternetRadioStation station)? onPlayRadioStation;
  final String contentProviderAuthority;
  final String? Function()? localeCodeProvider;
  final AppLogger? logger;

  String? _localeCodeOverride;

  /// Updates the display locale used for Android Auto browse titles and labels.
  void setLocaleCode(String? code) {
    _localeCodeOverride = code;
  }

  AppLocalizations _resolveL10n() {
    final code = _localeCodeOverride ?? localeCodeProvider?.call();
    final locale = parseAppLocaleCode(code) ?? const Locale('en');
    return lookupAppLocalizations(locale);
  }

  final Map<String, QuickPick> _cachedQuickPicks = {};
  final Map<String, InternetRadioStation> _cachedRadioStations = {};
  final Map<String, PodcastChannel> _cachedPodcastChannels = {};

  DownloadsState get _downloadsState =>
      getDownloadsState?.call() ??
      getDownloads?.call()?.state ??
      const DownloadsState();

  bool get _effectiveOffline => isOffline() || getClient() == null;

  @override
  Future<List<asvc.MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    try {
      if (parentMediaId == AndroidAutoMediaIds.root) {
        return _rootCategories();
      }
      if (parentMediaId == asvc.AudioService.recentRootId) {
        return _loadRecentItems();
      }
      if (parentMediaId == AndroidAutoMediaIds.forYou) {
        return await _loadForYou();
      }
      if (parentMediaId == AndroidAutoMediaIds.quickPicks) {
        return await _loadQuickPicks();
      }
      if (parentMediaId == AndroidAutoMediaIds.starred) {
        return await _loadStarredItems();
      }
      if (parentMediaId == AndroidAutoMediaIds.downloads) {
        return _loadDownloadsItems();
      }
      if (parentMediaId == AndroidAutoMediaIds.albums) {
        return await _loadAlbums();
      }
      if (parentMediaId == AndroidAutoMediaIds.artists) {
        return await _loadArtists();
      }
      if (parentMediaId == AndroidAutoMediaIds.playlists) {
        return await _loadPlaylists();
      }
      if (parentMediaId == AndroidAutoMediaIds.upNext) {
        return _loadUpNextItems();
      }
      if (parentMediaId == AndroidAutoMediaIds.genres) {
        return await _loadGenres();
      }
      if (parentMediaId == AndroidAutoMediaIds.radio) {
        return await _loadRadioStations();
      }
      if (parentMediaId == AndroidAutoMediaIds.podcasts) {
        return await _loadPodcastChannels();
      }
      if (parentMediaId.startsWith(AndroidAutoMediaIds.genrePrefix)) {
        final genre = _decodeComponentSafe(
          parentMediaId.substring(AndroidAutoMediaIds.genrePrefix.length),
        );
        return await _loadGenreTrackItems(genre);
      }
      if (parentMediaId.startsWith(AndroidAutoMediaIds.podcastChannelPrefix)) {
        final channelId = parentMediaId.substring(
          AndroidAutoMediaIds.podcastChannelPrefix.length,
        );
        return await _loadPodcastEpisodeItems(channelId);
      }
      if (parentMediaId.startsWith(AndroidAutoMediaIds.albumPrefix)) {
        final albumId = parentMediaId.substring(
          AndroidAutoMediaIds.albumPrefix.length,
        );
        return await _loadAlbumTrackItems(albumId);
      }
      if (parentMediaId.startsWith(AndroidAutoMediaIds.artistPrefix)) {
        final artistId = parentMediaId.substring(
          AndroidAutoMediaIds.artistPrefix.length,
        );
        return await _loadArtistAlbums(artistId);
      }
      if (parentMediaId.startsWith(AndroidAutoMediaIds.playlistPrefix)) {
        final playlistId = parentMediaId.substring(
          AndroidAutoMediaIds.playlistPrefix.length,
        );
        return await _loadPlaylistTrackItems(playlistId);
      }
      return const [];
    } catch (e) {
      logger?.warn('[android-auto] getChildren($parentMediaId) failed: $e');
      return const [];
    }
  }

  @override
  Future<asvc.MediaItem?> getMediaItem(String mediaId) async {
    try {
      for (final rootItem in _rootCategories()) {
        if (rootItem.id == mediaId) return rootItem;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.trackPrefix)) {
        final trackId = mediaId.substring(
          AndroidAutoMediaIds.trackPrefix.length,
        );
        final track = await _resolveTrack(trackId);
        return track == null ? null : _trackToMediaItem(track, id: mediaId);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.albumTrackPrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.albumTrackPrefix.length),
        );
        if (parsed == null) return null;
        final tracks = await _loadAlbumTracks(parsed.$1);
        if (parsed.$2 < 0 || parsed.$2 >= tracks.length) return null;
        return _trackToMediaItem(tracks[parsed.$2], id: mediaId);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.playlistTrackPrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.playlistTrackPrefix.length),
        );
        if (parsed == null) return null;
        final tracks = await _loadPlaylistTracks(parsed.$1);
        if (parsed.$2 < 0 || parsed.$2 >= tracks.length) return null;
        return _trackToMediaItem(tracks[parsed.$2], id: mediaId);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.upNextTrackPrefix)) {
        final idx = int.tryParse(
          mediaId.substring(AndroidAutoMediaIds.upNextTrackPrefix.length),
        );
        final queue = getQueue?.call() ?? const <Track>[];
        if (idx == null || idx < 0 || idx >= queue.length) return null;
        return _trackToMediaItem(queue[idx], id: mediaId);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.genreTrackPrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.genreTrackPrefix.length),
        );
        if (parsed == null) return null;
        final genre = _decodeComponentSafe(parsed.$1);
        final tracks = await _loadGenreTracks(genre);
        if (parsed.$2 < 0 || parsed.$2 >= tracks.length) return null;
        return _trackToMediaItem(tracks[parsed.$2], id: mediaId);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.radioStationPrefix)) {
        final stationId = mediaId.substring(
          AndroidAutoMediaIds.radioStationPrefix.length,
        );
        final station = await _resolveRadioStation(stationId);
        return station == null ? null : _radioStationToMediaItem(station);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.podcastEpisodePrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.podcastEpisodePrefix.length),
        );
        if (parsed == null) return null;
        final episodes = await _loadPodcastEpisodes(parsed.$1);
        if (parsed.$2 < 0 || parsed.$2 >= episodes.length) return null;
        final channel = _cachedPodcastChannels[parsed.$1];
        return _podcastEpisodeToMediaItem(
          episodes[parsed.$2],
          channelId: parsed.$1,
          index: parsed.$2,
          channel: channel,
        );
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.podcastChannelPrefix)) {
        final channelId = mediaId.substring(
          AndroidAutoMediaIds.podcastChannelPrefix.length,
        );
        final channel = await _resolvePodcastChannel(channelId);
        return channel == null ? null : _podcastChannelToMediaItem(channel);
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.albumPrefix)) {
        final albumId = mediaId.substring(
          AndroidAutoMediaIds.albumPrefix.length,
        );
        final client = getClient();
        if (!_effectiveOffline && client != null) {
          final album = await client.getAlbum(albumId);
          return _albumToMediaItem(album);
        }
        final offlineAlbums = _offlineAlbums();
        for (final album in offlineAlbums) {
          if (album.id == albumId) return _albumToMediaItem(album);
        }
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.playlistPrefix)) {
        final playlistId = mediaId.substring(
          AndroidAutoMediaIds.playlistPrefix.length,
        );
        final client = getClient();
        if (!_effectiveOffline && client != null) {
          final playlist = await client.getPlaylist(playlistId);
          return _playlistToMediaItem(playlist);
        }
      }
      return null;
    } catch (e) {
      logger?.warn('[android-auto] getMediaItem($mediaId) failed: $e');
      return null;
    }
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    try {
      if (mediaId == AndroidAutoMediaIds.shuffleAll) {
        await _playShuffleAll();
        return;
      }
      if (mediaId == AndroidAutoMediaIds.shuffleDownloads) {
        await _playShuffleDownloads();
        return;
      }
      if (mediaId == AndroidAutoMediaIds.starred) {
        final tracks = await _loadStarredTracks();
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.starredTrackPrefix)) {
        final idx = int.tryParse(
          mediaId.substring(AndroidAutoMediaIds.starredTrackPrefix.length),
        );
        final tracks = await _loadStarredTracks();
        if (tracks.isNotEmpty) {
          final safeIndex = (idx ?? 0).clamp(0, tracks.length - 1);
          await playTracks(tracks, startIndex: safeIndex, shuffle: false);
        }
        return;
      }
      if (mediaId == AndroidAutoMediaIds.quickPicks) {
        await _playDefaultQuickPick();
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.quickPickPrefix)) {
        final pickId = mediaId.substring(
          AndroidAutoMediaIds.quickPickPrefix.length,
        );
        await _playQuickPickById(pickId);
        return;
      }
      if (mediaId == AndroidAutoMediaIds.upNext) {
        final queue = getQueue?.call() ?? const <Track>[];
        if (queue.isNotEmpty) {
          final currentIdx = (getCurrentQueueIndex?.call() ?? 0).clamp(
            0,
            queue.length - 1,
          );
          await _jumpToQueueIndex(currentIdx, queue);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.upNextTrackPrefix)) {
        final idx = int.tryParse(
          mediaId.substring(AndroidAutoMediaIds.upNextTrackPrefix.length),
        );
        final queue = getQueue?.call() ?? const <Track>[];
        if (idx != null && idx >= 0 && idx < queue.length) {
          await _jumpToQueueIndex(idx, queue);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.genreShufflePrefix)) {
        final genre = _decodeComponentSafe(
          mediaId.substring(AndroidAutoMediaIds.genreShufflePrefix.length),
        );
        final tracks = await _loadGenreTracks(genre);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: true);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.genreTrackPrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.genreTrackPrefix.length),
        );
        if (parsed == null) return;
        final genre = _decodeComponentSafe(parsed.$1);
        final tracks = await _loadGenreTracks(genre);
        if (tracks.isNotEmpty) {
          final safeIndex = parsed.$2.clamp(0, tracks.length - 1);
          await playTracks(tracks, startIndex: safeIndex, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.genrePrefix)) {
        final genre = _decodeComponentSafe(
          mediaId.substring(AndroidAutoMediaIds.genrePrefix.length),
        );
        final tracks = await _loadGenreTracks(genre);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.radioStationPrefix)) {
        final stationId = mediaId.substring(
          AndroidAutoMediaIds.radioStationPrefix.length,
        );
        await _playRadioStationById(stationId);
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.podcastEpisodePrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.podcastEpisodePrefix.length),
        );
        if (parsed == null) return;
        await _playPodcastEpisode(parsed.$1, parsed.$2);
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.podcastChannelPrefix)) {
        final channelId = mediaId.substring(
          AndroidAutoMediaIds.podcastChannelPrefix.length,
        );
        await _playPodcastEpisode(channelId, 0);
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.albumTrackPrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.albumTrackPrefix.length),
        );
        if (parsed == null) return;
        final tracks = await _loadAlbumTracks(parsed.$1);
        if (tracks.isNotEmpty) {
          final safeIndex = parsed.$2.clamp(0, tracks.length - 1);
          await playTracks(tracks, startIndex: safeIndex, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.albumShufflePrefix)) {
        final albumId = mediaId.substring(
          AndroidAutoMediaIds.albumShufflePrefix.length,
        );
        final tracks = await _loadAlbumTracks(albumId);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: true);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.albumPrefix)) {
        final albumId = mediaId.substring(
          AndroidAutoMediaIds.albumPrefix.length,
        );
        final tracks = await _loadAlbumTracks(albumId);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.playlistTrackPrefix)) {
        final parsed = _splitIdAndIndex(
          mediaId.substring(AndroidAutoMediaIds.playlistTrackPrefix.length),
        );
        if (parsed == null) return;
        final tracks = await _loadPlaylistTracks(parsed.$1);
        if (tracks.isNotEmpty) {
          final safeIndex = parsed.$2.clamp(0, tracks.length - 1);
          await playTracks(tracks, startIndex: safeIndex, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.playlistShufflePrefix)) {
        final playlistId = mediaId.substring(
          AndroidAutoMediaIds.playlistShufflePrefix.length,
        );
        final tracks = await _loadPlaylistTracks(playlistId);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: true);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.playlistPrefix)) {
        final playlistId = mediaId.substring(
          AndroidAutoMediaIds.playlistPrefix.length,
        );
        final tracks = await _loadPlaylistTracks(playlistId);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.trackPrefix)) {
        final trackId = mediaId.substring(
          AndroidAutoMediaIds.trackPrefix.length,
        );
        final track = await _resolveTrack(trackId);
        if (track != null) {
          await playTracks([track], startIndex: 0, shuffle: false);
        }
        return;
      }
      if (mediaId.startsWith(AndroidAutoMediaIds.artistPrefix)) {
        final artistId = mediaId.substring(
          AndroidAutoMediaIds.artistPrefix.length,
        );
        await _playArtist(artistId);
        return;
      }
    } catch (e) {
      logger?.warn('[android-auto] playFromMediaId($mediaId) failed: $e');
    }
  }

  @override
  Future<List<asvc.MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    try {
      final client = getClient();
      if (_effectiveOffline || client == null) {
        return _searchOfflineTracks(trimmed)
            .map(
              (t) => _trackToMediaItem(
                t,
                id: AndroidAutoMediaIds.trackId(t.id),
              ),
            )
            .toList(growable: false);
      }

      final result = await client.search3(
        trimmed,
        songCount: 25,
        albumCount: 10,
        artistCount: 5,
      );
      return [
        for (final track in result.songs)
          _trackToMediaItem(
            track,
            id: AndroidAutoMediaIds.trackId(track.id),
          ),
        for (final album in result.albums) _albumToMediaItem(album),
        for (final artist in result.artists) _artistToMediaItem(artist),
      ];
    } catch (e) {
      logger?.warn('[android-auto] search("$trimmed") failed: $e');
      return _searchOfflineTracks(trimmed)
          .map(
            (t) => _trackToMediaItem(
              t,
              id: AndroidAutoMediaIds.trackId(t.id),
            ),
          )
          .toList(growable: false);
    }
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final trimmed = query.trim();
    try {
      if (trimmed.isEmpty) {
        await _playShuffleAll();
        return;
      }

      final client = getClient();
      if (_effectiveOffline || client == null) {
        final offlineMatches = _searchOfflineTracks(trimmed);
        if (offlineMatches.isNotEmpty) {
          await playTracks(offlineMatches, startIndex: 0, shuffle: false);
        }
        return;
      }

      final result = await client.search3(
        trimmed,
        songCount: 25,
        albumCount: 10,
        artistCount: 5,
      );
      final focus = extras?['android.intent.extra.focus'] as String?;

      if (focus == 'vnd.android.cursor.item/artist' &&
          result.artists.isNotEmpty) {
        await _playArtist(
          result.artists.first.id,
          artistName: result.artists.first.name,
        );
        return;
      }
      if (focus == 'vnd.android.cursor.item/album' &&
          result.albums.isNotEmpty) {
        final tracks = await _loadAlbumTracks(result.albums.first.id);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: false);
          return;
        }
      }
      if (focus == 'vnd.android.cursor.item/audio' && result.songs.isNotEmpty) {
        await playTracks(result.songs, startIndex: 0, shuffle: false);
        return;
      }

      if (result.songs.isNotEmpty) {
        await playTracks(result.songs, startIndex: 0, shuffle: false);
        return;
      }
      if (result.albums.isNotEmpty) {
        final tracks = await _loadAlbumTracks(result.albums.first.id);
        if (tracks.isNotEmpty) {
          await playTracks(tracks, startIndex: 0, shuffle: false);
          return;
        }
      }
      if (result.artists.isNotEmpty) {
        await _playArtist(
          result.artists.first.id,
          artistName: result.artists.first.name,
        );
      }
    } catch (e) {
      logger?.warn('[android-auto] playFromSearch("$trimmed") failed: $e');
      final offlineMatches = _searchOfflineTracks(trimmed);
      if (offlineMatches.isNotEmpty) {
        try {
          await playTracks(offlineMatches, startIndex: 0, shuffle: false);
        } catch (fallbackErr) {
          logger?.warn(
            '[android-auto] playFromSearch offline fallback failed: $fallbackErr',
          );
        }
      }
    }
  }

  @override
  Future<void> handleCustomAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    try {
      final trackId =
          (extras?['trackId'] as String?) ?? getCurrentTrackId?.call();
      switch (name) {
        case AndroidAutoCustomActions.toggleFavorite:
          if (trackId != null && trackId.isNotEmpty) {
            await onToggleFavorite?.call(trackId);
          }
        case AndroidAutoCustomActions.startMix:
          if (trackId == null || trackId.isEmpty) return;
          final customMix = onStartMix;
          if (customMix != null) {
            await customMix(trackId);
            return;
          }
          final client = getClient();
          if (!_effectiveOffline && client != null) {
            final similar = await client.getSimilarSongs2(trackId, count: 30);
            if (similar.isNotEmpty) {
              await playTracks(similar, startIndex: 0, shuffle: false);
            }
          }
      }
    } catch (e) {
      logger?.warn('[android-auto] customAction($name) failed: $e');
    }
  }

  List<asvc.MediaItem> _rootCategories() {
    final l10n = _resolveL10n();
    return [
      asvc.MediaItem(
        id: AndroidAutoMediaIds.forYou,
        title: l10n.coreCAutoForYou,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.albums,
        title: l10n.libraryAlbums,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.artists,
        title: l10n.libraryArtists,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.playlists,
        title: l10n.libraryPlaylists,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.upNext,
        title: l10n.playerUpNext,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.genres,
        title: l10n.libraryGenres,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.radio,
        title: l10n.radioTitle,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.podcasts,
        title: l10n.podcastsTitle,
        playable: false,
        extras: _listStyleExtras,
      ),
    ];
  }

  Future<List<asvc.MediaItem>> _loadForYou() async {
    final l10n = _resolveL10n();
    if (_effectiveOffline) {
      return [
        asvc.MediaItem(
          id: AndroidAutoMediaIds.shuffleDownloads,
          title: l10n.coreCAutoShuffleDownloads,
          displaySubtitle: l10n.coreCAutoShuffleDownloadsSubtitle,
          playable: true,
        ),
        for (final album in _offlineAlbums())
          _albumToMediaItem(album, groupTitle: l10n.coreCAutoDownloadedAlbums),
      ];
    }

    final items = <asvc.MediaItem>[
      asvc.MediaItem(
        id: AndroidAutoMediaIds.quickPicks,
        title: l10n.coreCAutoQuickPicks,
        displaySubtitle: l10n.coreCAutoQuickPicksSubtitle,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.starred,
        title: l10n.coreCAutoStarredTracks,
        displaySubtitle: l10n.coreCAutoYourFavoriteSongs,
        playable: false,
        extras: _listStyleExtras,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.shuffleAll,
        title: l10n.coreCAutoShuffleAll,
        displaySubtitle: l10n.coreCAutoShuffleAllSubtitle,
        playable: true,
      ),
      asvc.MediaItem(
        id: AndroidAutoMediaIds.downloads,
        title: l10n.navDownloads,
        displaySubtitle: l10n.coreCAutoAvailableOffline,
        playable: false,
        extras: _listStyleExtras,
      ),
    ];

    final client = getClient();
    if (client != null) {
      try {
        final recentAlbums = await client.getAlbumList2(
          type: 'recent',
          size: 25,
        );
        for (final album in recentAlbums) {
          items.add(
            _albumToMediaItem(album, groupTitle: l10n.miscRecentlyPlayedTitle),
          );
        }
      } catch (e) {
        logger?.warn('[android-auto] Recent albums fetch failed: $e');
      }
    }
    return items;
  }

  Future<List<asvc.MediaItem>> _loadQuickPicks() async {
    final client = getClient();
    if (_effectiveOffline || client == null) {
      return _downloadsState.completedTracks
          .map(
            (e) => _trackToMediaItem(
              e.track,
              id: AndroidAutoMediaIds.trackId(e.track.id),
            ),
          )
          .toList(growable: false);
    }

    final server = getServer();
    if (server != null && server.isOnzoku) {
      try {
        final picks = await client.getOnzokuQuickPicks();
        if (picks.isNotEmpty) {
          _cachedQuickPicks
            ..clear()
            ..addEntries(picks.map((p) => MapEntry(p.id, p)));
          return [for (final pick in picks) _quickPickToMediaItem(pick)];
        }
      } catch (e) {
        logger?.warn(
          '[android-auto] Onzoku getOnzokuQuickPicks failed, falling back to random songs: $e',
        );
      }
    }

    try {
      final randomSongs = await client.getRandomSongs(size: 25);
      return [
        for (final track in randomSongs)
          _trackToMediaItem(
            track,
            id: AndroidAutoMediaIds.trackId(track.id),
          ),
      ];
    } catch (e) {
      logger?.warn(
        '[android-auto] getRandomSongs failed, falling back to downloads: $e',
      );
      return _downloadsState.completedTracks
          .map(
            (e) => _trackToMediaItem(
              e.track,
              id: AndroidAutoMediaIds.trackId(e.track.id),
            ),
          )
          .toList(growable: false);
    }
  }

  Future<List<Track>> _loadStarredTracks() async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final starred = await client.getStarred2();
        return starred.songs;
      } catch (e) {
        logger?.warn(
          '[android-auto] getStarred2 failed, falling back to offline starred: $e',
        );
      }
    }
    return [
      for (final e in _downloadsState.completedTracks)
        if (e.track.starred.isNotEmpty) e.track,
    ];
  }

  Future<List<asvc.MediaItem>> _loadStarredItems() async {
    final tracks = await _loadStarredTracks();
    return [
      for (var i = 0; i < tracks.length; i++)
        _trackToMediaItem(
          tracks[i],
          id: AndroidAutoMediaIds.starredTrackId(i),
        ),
    ];
  }

  List<asvc.MediaItem> _loadDownloadsItems() {
    final l10n = _resolveL10n();
    final completed = _downloadsState.completedTracks;
    final albums = _offlineAlbums();
    final items = <asvc.MediaItem>[];
    if (completed.isNotEmpty) {
      items.add(
        asvc.MediaItem(
          id: AndroidAutoMediaIds.shuffleDownloads,
          title: l10n.coreCAutoShuffleDownloads,
          displaySubtitle: l10n.coreCAutoShuffleDownloadsSubtitle,
          playable: true,
        ),
      );
    }
    for (final album in albums) {
      items.add(_albumToMediaItem(album, groupTitle: l10n.libraryAlbums));
    }
    if (albums.isEmpty) {
      for (final entry in completed) {
        items.add(
          _trackToMediaItem(
            entry.track,
            id: AndroidAutoMediaIds.trackId(entry.track.id),
          ),
        );
      }
    }
    return items;
  }

  List<asvc.MediaItem> _loadRecentItems() {
    final current = getCurrentTrack?.call();
    if (current != null && current.id.isNotEmpty) {
      return [
        _trackToMediaItem(
          current,
          id: AndroidAutoMediaIds.trackId(current.id),
        ),
      ];
    }
    final completed = _downloadsState.completedTracks;
    if (completed.isNotEmpty) {
      final latest = completed.first.track;
      return [
        _trackToMediaItem(
          latest,
          id: AndroidAutoMediaIds.trackId(latest.id),
        ),
      ];
    }
    final l10n = _resolveL10n();
    return [
      asvc.MediaItem(
        id: AndroidAutoMediaIds.shuffleAll,
        title: l10n.coreCAutoShuffleAll,
        displaySubtitle: l10n.coreCAutoShuffleAllSubtitle,
        playable: true,
      ),
    ];
  }

  Future<List<asvc.MediaItem>> _loadAlbums() async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final albums = await client.getAlbumList2(
          type: 'alphabeticalByName',
          size: 200,
        );
        return [for (final a in albums) _albumToMediaItem(a)];
      } catch (e) {
        logger?.warn(
          '[android-auto] getAlbumList2 failed, falling back to offline albums: $e',
        );
      }
    }
    final albums = _offlineAlbums()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [for (final a in albums) _albumToMediaItem(a)];
  }

  Future<List<asvc.MediaItem>> _loadArtists() async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final artists = await client.getArtists();
        return [
          for (final a in artists.take(_maxArtists)) _artistToMediaItem(a),
        ];
      } catch (e) {
        logger?.warn(
          '[android-auto] getArtists failed, falling back to offline artists: $e',
        );
      }
    }
    final artists = _offlineArtists();
    return [
      for (final a in artists.take(_maxArtists)) _artistToMediaItem(a),
    ];
  }

  Future<List<asvc.MediaItem>> _loadPlaylists() async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final playlists = await client.getPlaylists();
        return [for (final p in playlists) _playlistToMediaItem(p)];
      } catch (e) {
        logger?.warn(
          '[android-auto] getPlaylists failed, falling back to offline playlists: $e',
        );
      }
    }
    final offlinePlaylists = _downloadsState.playlists;
    if (offlinePlaylists.isNotEmpty) {
      return [
        for (final c in offlinePlaylists)
          asvc.MediaItem(
            id: AndroidAutoMediaIds.playlistId(c.id),
            title: c.title,
            displaySubtitle: c.subtitle,
            artUri: _resolveCoverArtUri(c.coverId),
            playable: false,
          ),
      ];
    }
    return [
      for (final entry in _downloadsState.completedTracks)
        _trackToMediaItem(
          entry.track,
          id: AndroidAutoMediaIds.trackId(entry.track.id),
        ),
    ];
  }

  List<asvc.MediaItem> _loadUpNextItems() {
    final queue = getQueue?.call() ?? const <Track>[];
    if (queue.isEmpty) return const [];
    final limit = queue.length > 100 ? 100 : queue.length;
    return [
      for (var i = 0; i < limit; i++)
        _trackToMediaItem(
          queue[i],
          id: AndroidAutoMediaIds.upNextTrackId(i),
        ),
    ];
  }

  Future<void> _jumpToQueueIndex(int index, List<Track> queue) async {
    final jump = onJumpToQueueIndex;
    if (jump != null) {
      await jump(index);
      return;
    }
    if (queue.isNotEmpty && index >= 0 && index < queue.length) {
      await playTracks(queue, startIndex: index, shuffle: false);
    }
  }

  Future<List<asvc.MediaItem>> _loadGenres() async {
    final l10n = _resolveL10n();
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final genres = await client.getGenres();
        final valid = genres
            .where((g) => g.value.trim().isNotEmpty)
            .take(200)
            .toList(growable: false);
        if (valid.isNotEmpty) {
          return [
            for (final g in valid)
              asvc.MediaItem(
                id: AndroidAutoMediaIds.genreId(g.value.trim()),
                title: g.value.trim(),
                displaySubtitle: g.songCount > 0
                    ? l10n.trackCountLabel(g.songCount)
                    : null,
                playable: false,
              ),
          ];
        }
      } catch (e) {
        logger?.warn(
          '[android-auto] getGenres failed, falling back to offline genres: $e',
        );
      }
    }
    final offlineGenres = _offlineGenres();
    return [
      for (final g in offlineGenres)
        asvc.MediaItem(
          id: AndroidAutoMediaIds.genreId(g.value),
          title: g.value,
          displaySubtitle: g.songCount > 0
              ? l10n.trackCountLabel(g.songCount)
              : null,
          playable: false,
        ),
    ];
  }

  Future<List<Track>> _loadGenreTracks(String genre) async {
    final trimmed = genre.trim();
    if (trimmed.isEmpty) return const [];
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final songs = await client.getSongsByGenre(trimmed, count: 50);
        if (songs.isNotEmpty) return songs;
      } catch (e) {
        logger?.warn(
          '[android-auto] getSongsByGenre($trimmed) failed, checking offline cache: $e',
        );
      }
    }
    return _offlineGenreTracks(trimmed);
  }

  Future<List<asvc.MediaItem>> _loadGenreTrackItems(String genre) async {
    final tracks = await _loadGenreTracks(genre);
    if (tracks.isEmpty) return const [];
    final l10n = _resolveL10n();
    return [
      asvc.MediaItem(
        id: AndroidAutoMediaIds.genreShuffleId(genre),
        title: l10n.commonShuffle,
        displaySubtitle: l10n.trackCountLabel(tracks.length),
        playable: true,
      ),
      for (var i = 0; i < tracks.length; i++)
        _trackToMediaItem(
          tracks[i],
          id: AndroidAutoMediaIds.genreTrackId(genre, i),
        ),
    ];
  }

  Future<List<asvc.MediaItem>> _loadRadioStations() async {
    final client = getClient();
    if (_effectiveOffline || client == null) return const [];
    try {
      final stations = await client.getInternetRadioStations();
      final valid = stations
          .where((s) => s.streamUrl.trim().isNotEmpty)
          .toList(growable: false);
      _cachedRadioStations
        ..clear()
        ..addEntries(
          valid.map(
            (s) => MapEntry(s.id.isNotEmpty ? s.id : s.streamUrl, s),
          ),
        );
      return [for (final s in valid) _radioStationToMediaItem(s)];
    } catch (e) {
      logger?.warn('[android-auto] getInternetRadioStations failed: $e');
      return const [];
    }
  }

  Future<InternetRadioStation?> _resolveRadioStation(String stationId) async {
    final cached = _cachedRadioStations[stationId];
    if (cached != null) return cached;
    final client = getClient();
    if (_effectiveOffline || client == null) return null;
    try {
      final stations = await client.getInternetRadioStations();
      final valid = stations.where((s) => s.streamUrl.trim().isNotEmpty);
      _cachedRadioStations
        ..clear()
        ..addEntries(
          valid.map(
            (s) => MapEntry(s.id.isNotEmpty ? s.id : s.streamUrl, s),
          ),
        );
      return _cachedRadioStations[stationId];
    } catch (e) {
      logger?.warn('[android-auto] _resolveRadioStation($stationId) failed: $e');
      return null;
    }
  }

  Future<void> _playRadioStationById(String stationId) async {
    if (_effectiveOffline) return;
    final station = await _resolveRadioStation(stationId);
    if (station == null) return;
    final handler = onPlayRadioStation;
    if (handler != null) {
      await handler(station);
      return;
    }
    final streamUrl = station.streamUrl.trim();
    if (streamUrl.isEmpty) return;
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
  }

  Future<List<asvc.MediaItem>> _loadPodcastChannels() async {
    final client = getClient();
    if (_effectiveOffline || client == null) return const [];
    try {
      final channels = await client.getPodcasts(includeEpisodes: true);
      _cachedPodcastChannels
        ..clear()
        ..addEntries(channels.map((c) => MapEntry(c.id, c)));
      return [for (final c in channels) _podcastChannelToMediaItem(c)];
    } catch (e) {
      logger?.warn('[android-auto] getPodcasts failed: $e');
      return const [];
    }
  }

  Future<PodcastChannel?> _resolvePodcastChannel(String channelId) async {
    final cached = _cachedPodcastChannels[channelId];
    if (cached != null) return cached;
    final client = getClient();
    if (_effectiveOffline || client == null) return null;
    try {
      final channels = await client.getPodcasts(
        includeEpisodes: true,
        id: channelId,
      );
      for (final c in channels) {
        _cachedPodcastChannels[c.id] = c;
      }
      return _cachedPodcastChannels[channelId];
    } catch (e) {
      logger?.warn('[android-auto] _resolvePodcastChannel($channelId) failed: $e');
      return null;
    }
  }

  Future<List<PodcastEpisode>> _loadPodcastEpisodes(String channelId) async {
    if (_effectiveOffline) return const [];
    var channel = _cachedPodcastChannels[channelId];
    if (channel == null || channel.episodes.isEmpty) {
      final client = getClient();
      if (client != null) {
        try {
          final channels = await client.getPodcasts(
            includeEpisodes: true,
            id: channelId,
          );
          for (final c in channels) {
            _cachedPodcastChannels[c.id] = c;
          }
          channel = _cachedPodcastChannels[channelId];
        } catch (e) {
          logger?.warn(
            '[android-auto] getPodcasts(id: $channelId) failed: $e',
          );
        }
      }
    }
    if (channel == null) return const [];
    return _playablePodcastEpisodes(channel.episodes);
  }

  Future<List<asvc.MediaItem>> _loadPodcastEpisodeItems(
    String channelId,
  ) async {
    final episodes = await _loadPodcastEpisodes(channelId);
    if (episodes.isEmpty) return const [];
    final channel = _cachedPodcastChannels[channelId];
    return [
      for (var i = 0; i < episodes.length; i++)
        _podcastEpisodeToMediaItem(
          episodes[i],
          channelId: channelId,
          index: i,
          channel: channel,
        ),
    ];
  }

  Future<void> _playPodcastEpisode(String channelId, int index) async {
    if (_effectiveOffline) return;
    final episodes = await _loadPodcastEpisodes(channelId);
    if (episodes.isEmpty) return;
    final channel = _cachedPodcastChannels[channelId];
    final tracks = [
      for (final ep in episodes) _podcastEpisodeToTrack(ep, channel: channel),
    ];
    final safeIndex = index.clamp(0, tracks.length - 1);
    await playTracks(tracks, startIndex: safeIndex, shuffle: false);
  }

  List<SubsonicGenre> _offlineGenres() {
    final counts = <String, int>{};
    final displayNames = <String, String>{};
    for (final entry in _downloadsState.completedTracks) {
      final raw = entry.track.genre.trim();
      if (raw.isEmpty) continue;
      final key = raw.toLowerCase();
      displayNames.putIfAbsent(key, () => raw);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final list = [
      for (final kv in counts.entries)
        SubsonicGenre(value: displayNames[kv.key]!, songCount: kv.value),
    ]..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return list;
  }

  List<Track> _offlineGenreTracks(String genre) {
    final needle = genre.trim().toLowerCase();
    return [
      for (final entry in _downloadsState.completedTracks)
        if (entry.track.genre.trim().toLowerCase() == needle) entry.track,
    ];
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

  static Track _podcastEpisodeToTrack(
    PodcastEpisode episode, {
    PodcastChannel? channel,
  }) {
    final base = episode.track;
    final album = base.album.isNotEmpty
        ? base.album
        : (channel?.title ?? '');
    final coverArt = base.coverArt.isNotEmpty
        ? base.coverArt
        : (channel?.coverArt ?? '');
    if (album == base.album && coverArt == base.coverArt) return base;
    return Track(
      id: base.id,
      title: base.title,
      artist: base.artist,
      album: album,
      coverArt: coverArt,
      duration: base.duration,
      year: base.year,
      genre: base.genre,
      bitRate: base.bitRate,
      suffix: base.suffix,
      contentType: base.contentType,
      size: base.size,
      path: base.path,
    );
  }

  asvc.MediaItem _radioStationToMediaItem(InternetRadioStation station) {
    final l10n = _resolveL10n();
    final key = station.id.isNotEmpty ? station.id : station.streamUrl;
    final title = station.name.trim().isNotEmpty
        ? station.name.trim()
        : station.streamUrl;
    return asvc.MediaItem(
      id: AndroidAutoMediaIds.radioStationId(key),
      title: title,
      artist: l10n.radioTitle,
      displaySubtitle: station.homePageUrl.trim().isNotEmpty
          ? station.homePageUrl.trim()
          : l10n.radioLiveBadge,
      artUri: _resolveCoverArtUri(station.coverArt),
      playable: true,
    );
  }

  asvc.MediaItem _podcastChannelToMediaItem(PodcastChannel channel) {
    final l10n = _resolveL10n();
    final title = channel.title.trim().isNotEmpty
        ? channel.title.trim()
        : channel.url;
    final playableCount = _playablePodcastEpisodes(channel.episodes).length;
    final subtitle = playableCount > 0
        ? l10n.miscPodcastEpisodeCount(playableCount)
        : (channel.description.trim().isNotEmpty
              ? channel.description.trim()
              : null);
    return asvc.MediaItem(
      id: AndroidAutoMediaIds.podcastChannelId(channel.id),
      title: title,
      displaySubtitle: subtitle,
      artUri: _resolveCoverArtUri(channel.coverArt),
      playable: false,
    );
  }

  asvc.MediaItem _podcastEpisodeToMediaItem(
    PodcastEpisode episode, {
    required String channelId,
    required int index,
    PodcastChannel? channel,
  }) {
    final track = _podcastEpisodeToTrack(episode, channel: channel);
    return _trackToMediaItem(
      track,
      id: AndroidAutoMediaIds.podcastEpisodeId(channelId, index),
    );
  }

  static String _decodeComponentSafe(String value) {
    try {
      return Uri.decodeComponent(value);
    } catch (_) {
      return value;
    }
  }

  Future<List<Track>> _loadAlbumTracks(String albumId) async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final album = await client.getAlbum(albumId);
        if (album.songs.isNotEmpty) return album.songs;
      } catch (e) {
        logger?.warn(
          '[android-auto] getAlbum($albumId) failed, checking offline cache: $e',
        );
      }
    }
    return _offlineAlbumTracks(albumId);
  }

  Future<List<asvc.MediaItem>> _loadAlbumTrackItems(String albumId) async {
    final tracks = await _loadAlbumTracks(albumId);
    if (tracks.isEmpty) return const [];
    final l10n = _resolveL10n();
    return [
      asvc.MediaItem(
        id: AndroidAutoMediaIds.albumShuffleId(albumId),
        title: l10n.coreCAutoShuffleAlbum,
        displaySubtitle: l10n.trackCountLabel(tracks.length),
        playable: true,
      ),
      for (var i = 0; i < tracks.length; i++)
        _trackToMediaItem(
          tracks[i],
          id: AndroidAutoMediaIds.albumTrackId(albumId, i),
        ),
    ];
  }

  Future<List<asvc.MediaItem>> _loadArtistAlbums(String artistId) async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final artist = await client.getArtist(artistId);
        return [for (final a in artist.albums) _albumToMediaItem(a)];
      } catch (e) {
        logger?.warn(
          '[android-auto] getArtist($artistId) failed, checking offline cache: $e',
        );
      }
    }
    final matching = _offlineAlbums().where(
      (a) => a.artistId == artistId || a.formattedArtist == artistId,
    );
    return [for (final a in matching) _albumToMediaItem(a)];
  }

  Future<List<Track>> _loadPlaylistTracks(String playlistId) async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final playlist = await client.getPlaylist(playlistId);
        if (playlist.entries.isNotEmpty) return playlist.entries;
      } catch (e) {
        logger?.warn(
          '[android-auto] getPlaylist($playlistId) failed, checking offline cache: $e',
        );
      }
    }
    return _offlinePlaylistTracks(playlistId);
  }

  Future<List<asvc.MediaItem>> _loadPlaylistTrackItems(
    String playlistId,
  ) async {
    final tracks = await _loadPlaylistTracks(playlistId);
    if (tracks.isEmpty) return const [];
    final l10n = _resolveL10n();
    return [
      asvc.MediaItem(
        id: AndroidAutoMediaIds.playlistShuffleId(playlistId),
        title: l10n.coreCAutoShufflePlaylist,
        displaySubtitle: l10n.trackCountLabel(tracks.length),
        playable: true,
      ),
      for (var i = 0; i < tracks.length; i++)
        _trackToMediaItem(
          tracks[i],
          id: AndroidAutoMediaIds.playlistTrackId(playlistId, i),
        ),
    ];
  }

  Future<Track?> _resolveTrack(String trackId) async {
    final offline = _downloadsState.tracks[trackId];
    if (offline != null) return offline.track;
    final client = getClient();
    if (_effectiveOffline || client == null) return null;
    final env = await client.call('getSong', params: {'id': trackId});
    final songObj = env['song'];
    if (songObj is Map<String, dynamic>) {
      return Track.fromJson(songObj);
    }
    return null;
  }

  Future<void> _playShuffleAll() async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      try {
        final randomSongs = await client.getRandomSongs(size: 50);
        if (randomSongs.isNotEmpty) {
          await playTracks(randomSongs, startIndex: 0, shuffle: true);
          return;
        }
      } catch (e) {
        logger?.warn('[android-auto] getRandomSongs failed: $e');
      }
    }
    await _playShuffleDownloads();
  }

  Future<void> _playShuffleDownloads() async {
    final tracks = [
      for (final e in _downloadsState.completedTracks) e.track,
    ];
    if (tracks.isNotEmpty) {
      await playTracks(tracks, startIndex: 0, shuffle: true);
    }
  }

  Future<void> _playDefaultQuickPick() async {
    final client = getClient();
    if (_effectiveOffline || client == null) {
      await _playShuffleDownloads();
      return;
    }
    final server = getServer();
    if (server != null && server.isOnzoku) {
      try {
        final picks = await client.getOnzokuQuickPicks();
        if (picks.isNotEmpty) {
          _cachedQuickPicks
            ..clear()
            ..addEntries(picks.map((p) => MapEntry(p.id, p)));
          await _playQuickPick(picks.first);
          return;
        }
      } catch (e) {
        logger?.warn('[android-auto] Default quick pick fetch failed: $e');
      }
    }
    try {
      final randomSongs = await client.getRandomSongs(size: 25);
      if (randomSongs.isNotEmpty) {
        await playTracks(randomSongs, startIndex: 0, shuffle: false);
        return;
      }
    } catch (e) {
      logger?.warn(
        '[android-auto] Default quick pick random fallback failed: $e',
      );
    }
    await _playShuffleDownloads();
  }

  Future<void> _playQuickPickById(String pickId) async {
    var pick = _cachedQuickPicks[pickId];
    if (pick == null) {
      final client = getClient();
      if (!_effectiveOffline && client != null && getServer()?.isOnzoku == true) {
        final picks = await client.getOnzokuQuickPicks();
        _cachedQuickPicks
          ..clear()
          ..addEntries(picks.map((p) => MapEntry(p.id, p)));
        pick = _cachedQuickPicks[pickId];
      }
    }
    if (pick != null) {
      await _playQuickPick(pick);
    }
  }

  Future<void> _playQuickPick(QuickPick pick) async {
    final tracks = <Track>[];
    final seen = <String>{};
    if (pick.seedTrack.id.isNotEmpty && seen.add(pick.seedTrack.id)) {
      tracks.add(pick.seedTrack);
    }
    for (final t in pick.heuristicPool) {
      if (t.id.isNotEmpty && seen.add(t.id)) {
        tracks.add(t);
      }
    }
    if (tracks.isNotEmpty) {
      await playTracks(tracks, startIndex: 0, shuffle: false);
    }
  }

  Future<void> _playArtist(String artistId, {String? artistName}) async {
    final client = getClient();
    if (!_effectiveOffline && client != null) {
      if (artistName != null && artistName.isNotEmpty) {
        try {
          final topSongs = await client.getTopSongs(artistName, count: 25);
          if (topSongs.isNotEmpty) {
            await playTracks(topSongs, startIndex: 0, shuffle: false);
            return;
          }
        } catch (_) {}
      }
      try {
        final artist = await client.getArtist(artistId);
        if (artist.albums.isNotEmpty) {
          final tracks = await _loadAlbumTracks(artist.albums.first.id);
          if (tracks.isNotEmpty) {
            await playTracks(tracks, startIndex: 0, shuffle: false);
            return;
          }
        }
      } catch (e) {
        logger?.warn(
          '[android-auto] _playArtist($artistId) online fetch failed, checking offline cache: $e',
        );
      }
    }
    final offlineTracks = [
      for (final e in _downloadsState.completedTracks)
        if (e.track.artistId == artistId ||
            e.track.formattedArtist == artistId ||
            (artistName != null &&
                e.track.formattedArtist.toLowerCase() ==
                    artistName.toLowerCase()))
          e.track,
    ];
    if (offlineTracks.isNotEmpty) {
      await playTracks(offlineTracks, startIndex: 0, shuffle: false);
    }
  }

  List<Album> _offlineAlbums() {
    final state = _downloadsState;
    final out = <Album>[];
    final seenIds = <String>{};

    for (final c in state.albums) {
      if (c.id.isEmpty || !seenIds.add(c.id)) continue;
      final tracks = _offlineAlbumTracks(c.id);
      if (tracks.isEmpty) continue;
      final first = tracks.first;
      out.add(
        Album(
          id: c.id,
          name: c.title.isNotEmpty ? c.title : first.album,
          artist: c.subtitle.isNotEmpty ? c.subtitle : first.formattedArtist,
          artistId: first.artistId,
          coverArt: c.coverId.isNotEmpty ? c.coverId : first.coverArt,
          songCount: tracks.length,
          songs: tracks,
        ),
      );
    }

    final grouped = <String, List<Track>>{};
    for (final entry in state.completedTracks) {
      final albumId = entry.track.albumId;
      if (albumId.isEmpty || seenIds.contains(albumId)) continue;
      grouped.putIfAbsent(albumId, () => []).add(entry.track);
    }
    final unknownAlbumTitle = _resolveL10n().coreCUnknownAlbum;
    for (final kv in grouped.entries) {
      final tracks = kv.value..sort(_compareAlbumTracks);
      final first = tracks.first;
      out.add(
        Album(
          id: kv.key,
          name: first.album.isNotEmpty ? first.album : unknownAlbumTitle,
          artist: first.formattedArtist,
          artistId: first.artistId,
          coverArt: first.coverArt,
          songCount: tracks.length,
          songs: tracks,
        ),
      );
    }
    return out;
  }

  List<Track> _offlineAlbumTracks(String albumId) {
    final state = _downloadsState;
    final container = state.albums.where((c) => c.id == albumId).firstOrNull;
    if (container != null && container.trackIds.isNotEmpty) {
      final tracks = <Track>[];
      for (final tid in container.trackIds) {
        final entry = state.tracks[tid];
        if (entry != null && entry.status == DownloadTaskStatus.completed) {
          tracks.add(entry.track);
        }
      }
      if (tracks.isNotEmpty) return tracks;
    }
    final tracks = [
      for (final e in state.completedTracks)
        if (e.track.albumId == albumId) e.track,
    ]..sort(_compareAlbumTracks);
    return tracks;
  }

  List<Track> _offlinePlaylistTracks(String playlistId) {
    final state = _downloadsState;
    final container = state.playlists
        .where((c) => c.id == playlistId)
        .firstOrNull;
    if (container == null) return const [];
    return [
      for (final tid in container.trackIds)
        if (state.tracks[tid]?.status == DownloadTaskStatus.completed)
          state.tracks[tid]!.track,
    ];
  }

  List<Artist> _offlineArtists() {
    final byKey = <String, Artist>{};
    for (final entry in _downloadsState.completedTracks) {
      final track = entry.track;
      final name = track.formattedArtist;
      if (name.isEmpty) continue;
      final id = track.artistId.isNotEmpty ? track.artistId : name;
      byKey.putIfAbsent(
        id,
        () => Artist(id: id, name: name, coverArt: track.coverArt),
      );
    }
    final list = byKey.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  List<Track> _searchOfflineTracks(String query) {
    final needle = query.toLowerCase();
    return [
      for (final e in _downloadsState.completedTracks)
        if (e.track.title.toLowerCase().contains(needle) ||
            e.track.formattedArtist.toLowerCase().contains(needle) ||
            e.track.album.toLowerCase().contains(needle))
          e.track,
    ];
  }

  asvc.MediaItem _quickPickToMediaItem(QuickPick pick) {
    final coverId = pick.collageCoverIds.isNotEmpty
        ? pick.collageCoverIds.first
        : pick.seedTrack.coverArt;
    return asvc.MediaItem(
      id: AndroidAutoMediaIds.quickPickId(pick.id),
      title: pick.title,
      displaySubtitle: pick.subtitle,
      artUri: _resolveCoverArtUri(coverId),
      playable: true,
    );
  }

  asvc.MediaItem _albumToMediaItem(Album album, {String? groupTitle}) {
    final coverId = album.coverArt.isNotEmpty
        ? album.coverArt
        : (album.id.isNotEmpty ? 'al-${album.id}' : '');
    return asvc.MediaItem(
      id: AndroidAutoMediaIds.albumId(album.id),
      title: album.name,
      artist: album.formattedArtist,
      album: album.name,
      artUri: _resolveCoverArtUri(coverId),
      playable: false,
      extras: groupTitle == null
          ? null
          : {AndroidAutoContentStyle.groupTitleHint: groupTitle},
    );
  }

  asvc.MediaItem _artistToMediaItem(Artist artist) {
    return asvc.MediaItem(
      id: AndroidAutoMediaIds.artistId(artist.id),
      title: artist.name,
      artUri: _resolveCoverArtUri(artist.preferredCoverId),
      playable: false,
    );
  }

  asvc.MediaItem _playlistToMediaItem(Playlist playlist) {
    return asvc.MediaItem(
      id: AndroidAutoMediaIds.playlistId(playlist.id),
      title: playlist.name,
      displaySubtitle: _resolveL10n().trackCountLabel(playlist.songCount),
      artUri: _resolveCoverArtUri(playlist.displayCoverArt),
      playable: false,
    );
  }

  asvc.MediaItem _trackToMediaItem(Track track, {required String id}) {
    final coverId = track.coverArt.isNotEmpty
        ? track.coverArt
        : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
    return asvc.MediaItem(
      id: id,
      title: track.title,
      artist: track.formattedArtist,
      album: track.album,
      duration: track.duration > 0 ? Duration(seconds: track.duration) : null,
      artUri: _resolveCoverArtUri(coverId, trackId: track.id),
      playable: true,
    );
  }

  Uri? _resolveCoverArtUri(String coverId, {String? trackId}) {
    final state = _downloadsState;
    if (trackId != null && trackId.isNotEmpty) {
      final local = state.localCoverPathFor(trackId);
      if (local != null && local.isNotEmpty) {
        return buildAndroidAutoArtUri(
          Uri.file(local),
          authority: contentProviderAuthority,
        );
      }
    }
    if (coverId.isNotEmpty) {
      final local = state.localCoverPathFor(coverId);
      if (local != null && local.isNotEmpty) {
        return buildAndroidAutoArtUri(
          Uri.file(local),
          authority: contentProviderAuthority,
        );
      }
      final remote = buildCoverArtUri(getServer(), coverId, size: 512);
      if (remote != null) {
        return buildAndroidAutoArtUri(
          remote,
          authority: contentProviderAuthority,
        );
      }
    }
    return null;
  }

  static (String, int)? _splitIdAndIndex(String tail) {
    final sep = tail.lastIndexOf(':');
    if (sep <= 0 || sep >= tail.length - 1) return null;
    final id = tail.substring(0, sep);
    final idx = int.tryParse(tail.substring(sep + 1));
    if (idx == null) return null;
    return (id, idx);
  }

  static int _compareAlbumTracks(Track a, Track b) {
    final discCmp = a.discNumber.compareTo(b.discNumber);
    if (discCmp != 0) return discCmp;
    final trackCmp = a.track.compareTo(b.track);
    if (trackCmp != 0) return trackCmp;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }
}
