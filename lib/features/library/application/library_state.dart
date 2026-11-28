import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/smart_playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_playback_state_repository.dart';

enum LibrarySortOption { title, artist, duration, dateAdded }

final class LibraryState extends Equatable {
  const LibraryState({
    this.songs = const Loading(),
    this.favorites = const Loading(),
    this.smartPlaylists = const Loading(),
    this.favoritePlayback = const Loading(),
    this.sort = LibrarySortOption.dateAdded,
    this.sync = const Loaded(null),
  });

  final LoadState<List<Song>> songs;
  final LoadState<List<Song>> favorites;
  final LoadState<List<SmartPlaylist>> smartPlaylists;
  final LoadState<PlaylistPlaybackState?> favoritePlayback;
  final LibrarySortOption sort;
  final LoadState<void> sync;

  LibraryState copyWith({
    LoadState<List<Song>>? songs,
    LoadState<List<Song>>? favorites,
    LoadState<List<SmartPlaylist>>? smartPlaylists,
    LoadState<PlaylistPlaybackState?>? favoritePlayback,
    LibrarySortOption? sort,
    LoadState<void>? sync,
  }) => LibraryState(
    songs: songs ?? this.songs,
    favorites: favorites ?? this.favorites,
    smartPlaylists: smartPlaylists ?? this.smartPlaylists,
    favoritePlayback: favoritePlayback ?? this.favoritePlayback,
    sort: sort ?? this.sort,
    sync: sync ?? this.sync,
  );

  @override
  List<Object?> get props => [
    songs,
    favorites,
    smartPlaylists,
    favoritePlayback,
    sort,
    sync,
  ];

  LoadState<List<Song>> byAlbum(String album) =>
      _withField(album, (song) => song.album);
  LoadState<List<Song>> byArtist(String artist) =>
      _withField(artist, (song) => song.artist);

  LoadState<List<Song>> _withField(String key, String Function(Song) field) {
    final normalized = key.trim().toLowerCase();
    return songs.map(
      (items) => List.unmodifiable(
        items.where((song) => field(song).trim().toLowerCase() == normalized),
      ),
    );
  }

  LoadState<SmartPlaylist> smartPlaylist(SmartPlaylistType type) =>
      smartPlaylists.map(
        (items) => items.firstWhere(
          (item) => item.type == type,
          orElse: () => SmartPlaylist(type: type, songs: const []),
        ),
      );
}
