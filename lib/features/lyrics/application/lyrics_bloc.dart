import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/lyrics.dart';
import '../../../data/repositories/lyrics_repository.dart';
import 'lyrics_event.dart';
import 'lyrics_state.dart';

class LyricsBloc extends Bloc<LyricsEvent, LyricsState> {
  LyricsBloc(this._repository) : super(const LyricsState()) {
    on<LyricsRequested>(_onRequest);
    on<LyricsCacheStatsRequested>((event, emit) => _loadStats(emit));
    on<LyricsCacheCleared>((event, emit) async {
      await _repository.clearCache();
      if (emit.isDone) return;
      await _loadStats(emit);
    });
  }

  final LyricsRepository _repository;
  final _versions = <String, int>{};

  Future<void> _onRequest(
    LyricsRequested event,
    Emitter<LyricsState> emit,
  ) async {
    final request = event.request;
    final key = request.cacheKey;
    final version = _versions.update(
      key,
      (value) => value + 1,
      ifAbsent: () => 1,
    );
    _setEntry(key, const Loading(), emit);
    final result = await LoadState.capture(
      () => _repository.getLyrics(request, forceRefresh: event.forceRefresh),
    );
    if (!emit.isDone && _versions[key] == version) {
      _setEntry(key, result, emit);
      if (!state.stats.isLoading) await _loadStats(emit);
    }
  }

  void _setEntry(
    String key,
    LoadState<LyricsEntry> entry,
    Emitter<LyricsState> emit,
  ) {
    final entries = {...state.entries};
    entries.remove(key);
    entries[key] = entry;
    if (entries.length > 12) {
      final oldest = entries.keys.first;
      entries.remove(oldest);
    }
    emit(state.copyWith(entries: Map.unmodifiable(entries)));
  }

  Future<void> _loadStats(Emitter<LyricsState> emit) async {
    final stats = await LoadState.capture(_repository.stats);
    if (!emit.isDone) emit(state.copyWith(stats: stats));
  }
}
