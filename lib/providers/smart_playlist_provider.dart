import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/smart_playlist.dart';
import '../data/models/song.dart';
import '../data/repositories/history_repository.dart';
import '../data/repositories/song_repository.dart';
import 'history_provider.dart';

final smartPlaylistsProvider = FutureProvider<List<SmartPlaylist>>((ref) async {
  final songRepository = await ref.watch(songRepositoryProvider.future);
  final allSongs = await songRepository.getAllSongs();
  final recentSongs = await ref.watch(recentlyPlayedSongsProvider.future);
  final stats = await ref
      .watch(historyRepositoryProvider)
      .allTimeStats(topSongLimit: 100);
  final recentKeys = recentSongs.map(songIdentity).toSet();

  final mostPlayed =
      stats.topSongs
          .map((stat) => stat.song)
          .where(_dedupeByIdentity())
          .toList();

  return [
    SmartPlaylist(
      type: SmartPlaylistType.localSongs,
      songs: allSongs.where((song) => song.isLocal).toList(),
    ),
    SmartPlaylist(
      type: SmartPlaylistType.favorites,
      songs: allSongs.where((song) => song.isFavorite).toList(),
    ),
    SmartPlaylist(type: SmartPlaylistType.recentlyPlayed, songs: recentSongs),
    SmartPlaylist(type: SmartPlaylistType.mostPlayed, songs: mostPlayed),
    SmartPlaylist(
      type: SmartPlaylistType.downloaded,
      songs:
          allSongs
              .where((song) => song.cacheStatus == SongCacheStatus.cached)
              .toList(),
    ),
    SmartPlaylist(
      type: SmartPlaylistType.youtubeSongs,
      songs: allSongs.where((song) => song.isYoutube).toList(),
    ),
    SmartPlaylist(
      type: SmartPlaylistType.notRecentlyPlayed,
      songs:
          allSongs
              .where((song) => !recentKeys.contains(songIdentity(song)))
              .toList(),
    ),
  ];
});

final smartPlaylistProvider =
    FutureProvider.family<SmartPlaylist, SmartPlaylistType>((ref, type) async {
      final playlists = await ref.watch(smartPlaylistsProvider.future);
      return playlists.firstWhere(
        (playlist) => playlist.type == type,
        orElse: () => SmartPlaylist(type: type, songs: const []),
      );
    });

bool Function(Song) _dedupeByIdentity() {
  final seen = <String>{};
  return (song) => seen.add(songIdentity(song));
}
