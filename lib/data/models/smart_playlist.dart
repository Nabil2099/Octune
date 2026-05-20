import 'song.dart';

enum SmartPlaylistType {
  localSongs,
  favorites,
  recentlyPlayed,
  mostPlayed,
  downloaded,
  youtubeSongs,
  notRecentlyPlayed;

  String get id => name;

  String get title {
    return switch (this) {
      SmartPlaylistType.localSongs => 'Local Songs',
      SmartPlaylistType.favorites => 'Favorites',
      SmartPlaylistType.recentlyPlayed => 'Recently Played',
      SmartPlaylistType.mostPlayed => 'Most Played',
      SmartPlaylistType.downloaded => 'Downloaded',
      SmartPlaylistType.youtubeSongs => 'YouTube Songs',
      SmartPlaylistType.notRecentlyPlayed => 'Not Recently Played',
    };
  }

  String get description {
    return switch (this) {
      SmartPlaylistType.localSongs => 'Audio files synced from this device.',
      SmartPlaylistType.favorites => 'Songs you marked as favorites.',
      SmartPlaylistType.recentlyPlayed => 'Your latest listening trail.',
      SmartPlaylistType.mostPlayed => 'Tracks with the highest play counts.',
      SmartPlaylistType.downloaded => 'YouTube songs ready offline.',
      SmartPlaylistType.youtubeSongs => 'Online songs saved in Octune.',
      SmartPlaylistType.notRecentlyPlayed =>
        'Songs you have not visited lately.',
    };
  }

  static SmartPlaylistType fromId(String id) {
    return SmartPlaylistType.values.firstWhere(
      (type) => type.id == id,
      orElse: () => SmartPlaylistType.favorites,
    );
  }
}

class SmartPlaylist {
  const SmartPlaylist({required this.type, required this.songs});

  final SmartPlaylistType type;
  final List<Song> songs;

  String get id => type.id;
  String get title => type.title;
  String get description => type.description;
}

enum SongSortMode {
  title,
  artist,
  album,
  recentlyAdded,
  recentlyPlayed,
  mostPlayed,
  downloadStatus;

  String get label {
    return switch (this) {
      SongSortMode.title => 'Title',
      SongSortMode.artist => 'Artist',
      SongSortMode.album => 'Album',
      SongSortMode.recentlyAdded => 'Recently added',
      SongSortMode.recentlyPlayed => 'Recently played',
      SongSortMode.mostPlayed => 'Most played',
      SongSortMode.downloadStatus => 'Download status',
    };
  }
}

String songIdentity(Song song) {
  return song.youtubeId ?? song.localPath ?? song.id;
}

List<Song> sortSongs(List<Song> songs, SongSortMode mode) {
  final sorted = [...songs];
  int textCompare(String a, String b) =>
      a.toLowerCase().compareTo(b.toLowerCase());
  sorted.sort((a, b) {
    return switch (mode) {
      SongSortMode.title => textCompare(a.title, b.title),
      SongSortMode.artist => textCompare(a.artist, b.artist),
      SongSortMode.album => textCompare(a.album, b.album),
      SongSortMode.recentlyAdded => b.id.compareTo(a.id),
      SongSortMode.recentlyPlayed => 0,
      SongSortMode.mostPlayed => b.playCount.compareTo(a.playCount),
      SongSortMode.downloadStatus => b.cacheStatus.index.compareTo(
        a.cacheStatus.index,
      ),
    };
  });
  return sorted;
}
