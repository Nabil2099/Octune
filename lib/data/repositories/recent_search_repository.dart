import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';

part 'recent_search_repository.g.dart';

class RecentSearchRepository {
  const RecentSearchRepository();

  Stream<List<String>> watchQueries({int limit = 15}) async* {
    final db = await AppDatabase.getInstance();
    yield* AppDatabase.recentSearchesStore
        .query(finder: Finder(sortOrders: [SortOrder('searchedAt', false)]))
        .onSnapshots(db)
        .map(
          (records) =>
              records
                  .take(limit)
                  .map((record) => record.value['query'] as String? ?? '')
                  .where((query) => query.isNotEmpty)
                  .toList(),
        );
  }

  Future<void> add(String query, {int limit = 15}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final normalized = trimmed.toLowerCase();
    final db = await AppDatabase.getInstance();
    await db.transaction((txn) async {
      await AppDatabase.recentSearchesStore.record(normalized).put(txn, {
        'query': trimmed,
        'searchedAt': DateTime.now().millisecondsSinceEpoch,
      });

      final records = await AppDatabase.recentSearchesStore.find(
        txn,
        finder: Finder(sortOrders: [SortOrder('searchedAt', false)]),
      );
      for (final stale in records.skip(limit)) {
        await AppDatabase.recentSearchesStore.record(stale.key).delete(txn);
      }
    });
  }

  Future<void> clear() async {
    final db = await AppDatabase.getInstance();
    await AppDatabase.recentSearchesStore.delete(db);
  }
}

@riverpod
RecentSearchRepository recentSearchRepository(Ref ref) {
  return const RecentSearchRepository();
}

@riverpod
Stream<List<String>> recentSearchQueries(Ref ref) {
  return ref.watch(recentSearchRepositoryProvider).watchQueries();
}
