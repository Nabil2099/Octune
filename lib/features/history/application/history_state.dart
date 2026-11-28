import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/history_repository.dart';

final class HistoryState extends Equatable {
  const HistoryState({
    this.recent = const Loading(),
    this.continueListening = const Loading(),
    this.stats = const Loading(),
    this.recentSearches = const Loading(),
  });

  final LoadState<List<Song>> recent;
  final LoadState<List<ContinueListeningItem>> continueListening;
  final LoadState<ListeningStats> stats;
  final LoadState<List<String>> recentSearches;

  HistoryState copyWith({
    LoadState<List<Song>>? recent,
    LoadState<List<ContinueListeningItem>>? continueListening,
    LoadState<ListeningStats>? stats,
    LoadState<List<String>>? recentSearches,
  }) => HistoryState(
    recent: recent ?? this.recent,
    continueListening: continueListening ?? this.continueListening,
    stats: stats ?? this.stats,
    recentSearches: recentSearches ?? this.recentSearches,
  );

  @override
  List<Object?> get props => [recent, continueListening, stats, recentSearches];
}
