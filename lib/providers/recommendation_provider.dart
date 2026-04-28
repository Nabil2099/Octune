import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/local/database/mixtape_feedback_entity.dart';
import '../data/models/song.dart';
import '../data/repositories/mixtape_feedback_repository.dart';
import '../data/repositories/recommendation_repository.dart';
import '../services/ml/recommendation_engine.dart';
import 'history_provider.dart';

part 'recommendation_provider.g.dart';

@Riverpod(keepAlive: true)
class MusicRecommendations extends _$MusicRecommendations {
  final _cache = <String, List<Recommendation>>{};

  @override
  Future<List<Recommendation>> build() async => const [];

  Future<void> refresh() async {
    try {
      final recentlyPlayed = await ref.read(recentlyPlayedSongsProvider.future);
      final seeds =
          recentlyPlayed.where((song) => song.isYoutube).take(5).toList();
      if (seeds.isEmpty) {
        state = const AsyncData([]);
        return;
      }

      final feedback =
          await ref.read(mixtapeFeedbackRepositoryProvider).getAll();
      final cacheKey = _cacheKey(seeds, feedback);
      final cached = _cache[cacheKey];
      if (cached != null) {
        state = AsyncData(cached);
        return;
      }

      state = const AsyncLoading();
      final repository = ref.read(recommendationRepositoryProvider);
      final recommendations = await repository.mixtape(
        seeds: seeds,
        feedback: feedback,
        limit: 18,
      );
      _cache[cacheKey] = recommendations;
      if (_cache.length > 8) {
        _cache.remove(_cache.keys.first);
      }
      state = AsyncData(recommendations);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  String _cacheKey(List<Song> seeds, List<MixtapeFeedbackEntity> feedback) {
    final seedKey = seeds.map((song) => song.youtubeId ?? song.id).join('|');
    final revision = feedback.fold<int>(
      0,
      (previous, item) => item.updatedAt > previous ? item.updatedAt : previous,
    );
    return '$seedKey::$revision';
  }
}
