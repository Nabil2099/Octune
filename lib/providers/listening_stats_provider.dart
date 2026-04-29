import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/repositories/history_repository.dart';

part 'listening_stats_provider.g.dart';

@riverpod
Future<ListeningStats> listeningStats(Ref ref) {
  return ref.watch(historyRepositoryProvider).allTimeStats();
}
