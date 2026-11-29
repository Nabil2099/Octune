import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/local/database/song_entity.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/smart_playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';

final class PlaylistsState extends Equatable {
  const PlaylistsState({this.items = const Loading(), this.details = const {}});

  final LoadState<List<Playlist>> items;
  final Map<int, LoadState<PlaylistWithSongs?>> details;

  List<Playlist> get userPlaylists =>
      items.value?.where((playlist) => !playlist.isSystem).toList() ?? const [];

  bool containsSong(int playlistId, Song song) {
    final detailSongs = details[playlistId]?.value?.songs;
    if (detailSongs == null) return false;
    final targetKey = songIdentity(song);
    return detailSongs.any(
      (existing) => songIdentity(existing.toSong()) == targetKey,
    );
  }

  PlaylistsState copyWith({
    LoadState<List<Playlist>>? items,
    Map<int, LoadState<PlaylistWithSongs?>>? details,
  }) => PlaylistsState(
    items: items ?? this.items,
    details: details ?? this.details,
  );

  @override
  List<Object?> get props => [items, details];

  LoadState<PlaylistWithSongs?> detail(int id) =>
      details[id] ?? const Loading();
}
