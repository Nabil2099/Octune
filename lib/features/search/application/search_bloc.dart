import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../core/utils/youtube_link_parser.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/recent_search_repository.dart';
import '../../../data/repositories/song_repository.dart';
import '../../../data/youtube/yt_search_repo.dart';
import 'search_event.dart';
import 'search_state.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc(this._songs, this._youtube, this._recent)
    : super(const SearchState()) {
    on<SearchRequested>(_onSearch);
  }

  final SongRepository _songs;
  final YtSearchRepo _youtube;
  final RecentSearchRepository _recent;
  final _versions = <SearchScope, int>{};

  Future<void> _onSearch(
    SearchRequested event,
    Emitter<SearchState> emit,
  ) async {
    final scope = event.scope;
    final version = _versions.update(
      scope,
      (current) => current + 1,
      ifAbsent: () => 1,
    );
    final query = event.query.trim();
    if (query.isEmpty) {
      emit(state.update(scope, const Loaded(SearchResults.empty())));
      return;
    }

    emit(state.update(scope, const Loading()));
    final result = await LoadState.capture(() async {
      final link = parseYoutubeVideoLink(query);
      if (link.isYoutubeUrl) {
        final videoId = link.videoId;
        if (videoId == null) return const SearchResults.empty();
        return SearchResults(
          local: const [],
          youtube: [await _youtube.track(videoId)],
        );
      }
      final results = await Future.wait<List<Song>>([
        _songs.search(query),
        _youtube.search(query),
      ]);
      if (!emit.isDone &&
          _versions[scope] == version &&
          scope == SearchScope.main) {
        await _recent.add(query);
      }
      return SearchResults(local: results[0], youtube: results[1]);
    });
    if (!emit.isDone && _versions[scope] == version) {
      emit(state.update(scope, result));
    }
  }
}
