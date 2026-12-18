import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';

/// Fetches server-wide genres with album and track counts (`getGenres`).
final libraryGenresProvider = FutureProvider<List<SubsonicGenre>>((ref) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  final genres = await client.getGenres();
  final sorted = List<SubsonicGenre>.of(genres)
    ..sort((a, b) {
      final bySongs = b.songCount.compareTo(a.songCount);
      if (bySongs != 0) return bySongs;
      return a.value.toLowerCase().compareTo(b.value.toLowerCase());
    });
  return sorted;
});

/// Fetches configured music library folders (`getMusicFolders`).
final libraryMusicFoldersProvider = FutureProvider<List<MusicFolder>>((
  ref,
) async {
  final srv = ref.watch(activeServerProvider);
  final client = ref.watch(subsonicClientProvider);
  if (srv == null || client == null) return const [];
  return client.getMusicFolders();
});

/// Fetches the root index folders/tracks for a specific music folder ID (`getIndexes`).
final libraryFolderIndexesProvider =
    FutureProvider.family<MusicDirectory, String>((ref, musicFolderId) async {
      final client = ref.watch(subsonicClientProvider);
      if (client == null) return const MusicDirectory(id: '');
      return client.getIndexes(
        musicFolderId: musicFolderId.isEmpty ? null : musicFolderId,
      );
    });

/// Fetches the contents of a specific directory ID (`getMusicDirectory`).
final libraryDirectoryProvider =
    FutureProvider.family<MusicDirectory, String>((ref, directoryId) async {
      final client = ref.watch(subsonicClientProvider);
      if (client == null) return const MusicDirectory(id: '');
      return client.getMusicDirectory(directoryId);
    });
