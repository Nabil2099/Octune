import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/lyrics.dart';
import '../../../data/repositories/lyrics_repository.dart';

final class LyricsState extends Equatable {
  const LyricsState({this.entries = const {}, this.stats = const Loading()});

  final Map<String, LoadState<LyricsEntry>> entries;
  final LoadState<LyricsCacheStats> stats;

  LoadState<LyricsEntry> entry(LyricsRequest request) =>
      entries[request.cacheKey] ?? const Loading();

  LyricsState copyWith({
    Map<String, LoadState<LyricsEntry>>? entries,
    LoadState<LyricsCacheStats>? stats,
  }) =>
      LyricsState(entries: entries ?? this.entries, stats: stats ?? this.stats);

  @override
  List<Object?> get props => [entries, stats];
}
