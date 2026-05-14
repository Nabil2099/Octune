import 'song.dart';

class DiscoveryPlaylistContext {
  const DiscoveryPlaylistContext({required this.name, required this.songs});

  final String name;
  final List<Song> songs;

  Map<String, Object?> toJson() {
    return {'name': name, 'songs': songs.map(_songToJson).toList()};
  }

  String get cacheKey {
    final songKey = songs.map((song) => song.youtubeId ?? song.id).join(',');
    return '$name:$songKey';
  }
}

class DiscoveryContext {
  const DiscoveryContext({
    this.favorites = const [],
    this.playlists = const [],
    this.currentQueue = const [],
    this.recentlyPlayed = const [],
  });

  final List<Song> favorites;
  final List<DiscoveryPlaylistContext> playlists;
  final List<Song> currentQueue;
  final List<Song> recentlyPlayed;

  bool get isEmpty =>
      favorites.isEmpty &&
      playlists.isEmpty &&
      currentQueue.isEmpty &&
      recentlyPlayed.isEmpty;

  Map<String, Object?> toJson() {
    return {
      'favorites': favorites.map(_songToJson).toList(),
      'playlists': playlists.map((playlist) => playlist.toJson()).toList(),
      'current_queue': currentQueue.map(_songToJson).toList(),
      'recently_played': recentlyPlayed.map(_songToJson).toList(),
    };
  }

  String get cacheKey {
    return [
      favorites.map((song) => song.youtubeId ?? song.id).join(','),
      playlists.map((playlist) => playlist.cacheKey).join('|'),
      currentQueue.map((song) => song.youtubeId ?? song.id).join(','),
      recentlyPlayed.map((song) => song.youtubeId ?? song.id).join(','),
    ].join('::');
  }
}

Map<String, Object?> _songToJson(Song song) {
  return {
    'id': song.id,
    'title': song.title,
    'artist': song.artist,
    'album': song.album,
    'duration_ms': song.duration.inMilliseconds,
    'source': song.source.name,
    'local_path': song.localPath,
    'youtube_id': song.youtubeId,
    'thumbnail_url': song.thumbnailUrl,
    'artwork_path': song.artworkPath,
    'is_favorite': song.isFavorite,
    'play_count': song.playCount,
  };
}
