import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/song.dart';
import '../data/repositories/history_repository.dart'
    hide continueListeningProvider;

part 'history_provider.g.dart';

@riverpod
Stream<List<Song>> recentlyPlayedSongs(Ref ref) {
  final repo = ref.watch(historyRepositoryProvider);
  return repo.watchRecentlyPlayed(limit: 20);
}

@riverpod
Stream<List<ContinueListeningItem>> continueListeningSongs(Ref ref) {
  final repo = ref.watch(historyRepositoryProvider);
  return repo.watchContinueListening(limit: 10);
}
