import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/playlist.dart';
import '../../../data/repositories/playlist_repository.dart';

final class PlaylistsState extends Equatable {
  const PlaylistsState({this.items = const Loading(), this.details = const {}});

  final LoadState<List<Playlist>> items;
  final Map<int, LoadState<PlaylistWithSongs?>> details;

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
