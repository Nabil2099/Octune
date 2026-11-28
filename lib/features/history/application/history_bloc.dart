import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../data/repositories/recent_search_repository.dart';
import 'history_event.dart';
import 'history_state.dart';

class HistoryBloc extends Bloc<HistoryEvent, HistoryState> {
  HistoryBloc(this._history, this._searches) : super(const HistoryState()) {
    on<HistoryStarted>((event, emit) async {
      await Future.wait([
        emit.forEach(
          _history.watchRecentlyPlayed(limit: 20),
          onData:
              (items) =>
                  state.copyWith(recent: Loaded(List.unmodifiable(items))),
          onError:
              (error, stack) =>
                  state.copyWith(recent: LoadFailed(error, stack)),
        ),
        emit.forEach(
          _history.watchContinueListening(limit: 10),
          onData:
              (items) => state.copyWith(
                continueListening: Loaded(List.unmodifiable(items)),
              ),
          onError:
              (error, stack) =>
                  state.copyWith(continueListening: LoadFailed(error, stack)),
        ),
        emit.forEach(
          _searches.watchQueries(),
          onData:
              (items) => state.copyWith(
                recentSearches: Loaded(List.unmodifiable(items)),
              ),
          onError:
              (error, stack) =>
                  state.copyWith(recentSearches: LoadFailed(error, stack)),
        ),
      ]);
    });
    on<RecentSearchesCleared>(
      (event, emit) => event.completeWith(_searches.clear),
    );
    on<ListeningStatsRequested>((event, emit) async {
      emit(state.copyWith(stats: const Loading()));
      final result = await LoadState.capture(_history.allTimeStats);
      if (!emit.isDone) emit(state.copyWith(stats: result));
    });
  }

  final HistoryRepository _history;
  final RecentSearchRepository _searches;
}
