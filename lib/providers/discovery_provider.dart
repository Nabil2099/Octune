import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/local/database/mixtape_feedback_entity.dart';
import '../data/models/discovery.dart';
import '../data/models/song.dart';
import '../data/repositories/discovery_repository.dart';
import '../data/repositories/mixtape_feedback_repository.dart';
import 'history_provider.dart';

part 'discovery_provider.g.dart';

@Riverpod(keepAlive: true)
class DiscoveryModeSelection extends _$DiscoveryModeSelection {
  @override
  DiscoveryMode build() => DiscoveryMode.freshFinds;

  void setMode(DiscoveryMode mode) {
    state = mode;
  }
}

@Riverpod(keepAlive: true)
class DiscoveryDashboard extends _$DiscoveryDashboard {
  final _cache = <String, DiscoveryResponse>{};

  @override
  Future<DiscoveryResponse> build() async => const DiscoveryResponse.empty();

  Future<void> refresh({DiscoveryMode? mode}) async {
    try {
      final DiscoveryMode selectedMode =
          mode ?? ref.read(discoveryModeSelectionProvider);
      ref.read(discoveryModeSelectionProvider.notifier).setMode(selectedMode);

      final recentlyPlayed = await ref.read(recentlyPlayedSongsProvider.future);
      final seeds =
          recentlyPlayed.where((song) => song.isYoutube).take(5).toList();
      if (seeds.isEmpty) {
        state = const AsyncData(DiscoveryResponse.empty());
        return;
      }

      final feedback =
          await ref.read(mixtapeFeedbackRepositoryProvider).getAll();
      final excludeIds =
          recentlyPlayed
              .where((song) => song.isYoutube)
              .map((song) => song.youtubeId ?? song.id)
              .take(20)
              .toList();
      final cacheKey = _cacheKey(selectedMode, seeds, feedback, excludeIds);
      final cached = _cache[cacheKey];
      if (cached != null) {
        state = AsyncData(cached);
        return;
      }

      state = const AsyncLoading();
      final repository = ref.read(discoveryRepositoryProvider);
      final response = await repository.discover(
        mode: selectedMode,
        seeds: seeds,
        feedback: feedback,
        excludeIds: excludeIds,
        limit: 18,
      );
      _cache[cacheKey] = response;
      if (_cache.length > 12) {
        _cache.remove(_cache.keys.first);
      }
      state = AsyncData(response);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  String _cacheKey(
    DiscoveryMode mode,
    List<Song> seeds,
    List<MixtapeFeedbackEntity> feedback,
    List<String> excludeIds,
  ) {
    final seedKey = seeds.map((song) => song.youtubeId ?? song.id).join('|');
    final revision = feedback.fold<int>(
      0,
      (previous, item) => item.updatedAt > previous ? item.updatedAt : previous,
    );
    return '${mode.apiValue}::$seedKey::$revision::${excludeIds.join('|')}';
  }
}

@riverpod
Future<DiscoveryResponse> trackRadio(Ref ref, Song song) async {
  if (!song.isYoutube) return const DiscoveryResponse.empty();

  final feedback = await ref.read(mixtapeFeedbackRepositoryProvider).getAll();
  final repository = ref.read(discoveryRepositoryProvider);
  return repository.discover(
    mode: DiscoveryMode.trackRadio,
    seeds: [song],
    feedback: feedback,
    excludeIds: [song.youtubeId ?? song.id],
    limit: 12,
  );
}
