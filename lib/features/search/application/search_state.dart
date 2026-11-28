import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/song.dart';

enum SearchScope { main, playlistAdd }

final class SearchResults extends Equatable {
  SearchResults({required List<Song> local, required List<Song> youtube})
    : local = List.unmodifiable(local),
      youtube = List.unmodifiable(youtube);

  final List<Song> local;
  final List<Song> youtube;

  @override
  List<Object?> get props => [local, youtube];

  List<Song> get combined => [...local, ...youtube];

  const SearchResults.empty() : local = const [], youtube = const [];
}

final class SearchState extends Equatable {
  const SearchState({
    this.main = const Loaded(SearchResults.empty()),
    this.playlistAdd = const Loaded(SearchResults.empty()),
  });

  final LoadState<SearchResults> main;
  final LoadState<SearchResults> playlistAdd;

  LoadState<SearchResults> forScope(SearchScope scope) =>
      scope == SearchScope.main ? main : playlistAdd;

  SearchState update(SearchScope scope, LoadState<SearchResults> results) =>
      scope == SearchScope.main
          ? SearchState(main: results, playlistAdd: playlistAdd)
          : SearchState(main: main, playlistAdd: results);

  @override
  List<Object?> get props => [main, playlistAdd];
}
