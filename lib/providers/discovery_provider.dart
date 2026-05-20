import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/local/database/mixtape_feedback_entity.dart';
import '../data/local/database/song_entity.dart';
import '../data/models/discovery.dart';
import '../data/models/discovery_context.dart';
import '../data/models/song.dart';
import '../data/repositories/discovery_repository.dart';
import '../data/repositories/mixtape_feedback_repository.dart';
import '../data/repositories/playlist_repository.dart';
import '../data/repositories/song_repository.dart';
import '../features/audio/application/octune_queue_controller.dart';
import 'discovery_controls_provider.dart';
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
      if (!ref.mounted) return;
      final seeds =
          recentlyPlayed.where((song) => song.isYoutube).take(5).toList();
      if (seeds.isEmpty) {
        state = const AsyncData(DiscoveryResponse.empty());
        return;
      }

      final feedback =
          await ref.read(mixtapeFeedbackRepositoryProvider).getAll();
      if (!ref.mounted) return;
      final excludeIds =
          recentlyPlayed
              .where((song) => song.isYoutube)
              .map((song) => song.youtubeId ?? song.id)
              .take(20)
              .toList();
      final context = await _buildDiscoveryContext(
        ref,
        recentlyPlayed: recentlyPlayed,
      );
      if (!ref.mounted) return;
      final controls = await ref.read(discoveryControlsProvider.future);
      if (!ref.mounted) return;
      final filters = _filtersForMode(selectedMode, controls);
      final cacheKey = _cacheKey(
        selectedMode,
        seeds,
        feedback,
        excludeIds,
        context,
        filters,
      );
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
        context: context,
        excludeIds: excludeIds,
        filters: filters,
        limit: 18,
      );
      if (!ref.mounted) return;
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
    DiscoveryContext context,
    Map<String, Object?> filters,
  ) {
    final seedKey = seeds.map((song) => song.youtubeId ?? song.id).join('|');
    final revision = feedback.fold<int>(
      0,
      (previous, item) => item.updatedAt > previous ? item.updatedAt : previous,
    );
    final filterKey = filters.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('|');
    return '${mode.apiValue}::$seedKey::$revision::${excludeIds.join('|')}::$filterKey::${context.cacheKey}';
  }
}

@riverpod
Future<DiscoveryResponse> trackRadio(Ref ref, Song song) async {
  if (!song.isYoutube) return const DiscoveryResponse.empty();

  final repository = ref.read(discoveryRepositoryProvider);
  final feedbackRepository = ref.read(mixtapeFeedbackRepositoryProvider);
  final feedback = await feedbackRepository.getAll();
  if (!ref.mounted) return const DiscoveryResponse.empty();
  final context = await _buildDiscoveryContext(ref);
  if (!ref.mounted) return const DiscoveryResponse.empty();
  return repository.discover(
    mode: DiscoveryMode.trackRadio,
    seeds: [song],
    feedback: feedback,
    context: context,
    excludeIds: [song.youtubeId ?? song.id],
    filters: _filtersForMode(
      DiscoveryMode.trackRadio,
      ref.read(discoveryControlsProvider).value ??
          const DiscoveryControlsState(),
    ),
    limit: 12,
  );
}

Map<String, Object?> _filtersForMode(
  DiscoveryMode mode,
  DiscoveryControlsState controls,
) {
  final modeDefaults = switch (mode) {
    DiscoveryMode.freshFinds => (novelty: 0.8, artistRepeats: 1),
    DiscoveryMode.deepCuts => (novelty: 0.9, artistRepeats: 1),
    DiscoveryMode.sameVibe => (novelty: 0.25, artistRepeats: 2),
    DiscoveryMode.trackRadio => (novelty: 0.45, artistRepeats: 2),
    DiscoveryMode.mixtape => (novelty: 0.55, artistRepeats: 2),
  };
  final novelty = ((modeDefaults.novelty + controls.novelty) / 2).clamp(
    0.0,
    1.0,
  );
  final energy =
      controls.energy > 0.62
          ? 'high'
          : controls.energy < 0.38
          ? 'low'
          : null;
  return {
    'novelty': novelty,
    'max_artist_repeats': modeDefaults.artistRepeats,
    if (energy != null) 'energy': energy,
    if (controls.vocalBias != 0) 'vocal_bias': controls.vocalBias,
    if (controls.avoidArtists.isNotEmpty)
      'avoid_artists': controls.avoidArtists,
  };
}

Future<DiscoveryContext> _buildDiscoveryContext(
  Ref ref, {
  List<Song>? recentlyPlayed,
}) async {
  final songRepository = await ref.read(songRepositoryProvider.future);
  if (!ref.mounted) return const DiscoveryContext();
  final favorites = (await songRepository.getAllSongs()).where(
    (song) => song.isFavorite,
  );
  if (!ref.mounted) return const DiscoveryContext();

  final playlistRepository = ref.read(playlistRepositoryProvider);
  final playlists = await playlistRepository.getAll();
  if (!ref.mounted) return const DiscoveryContext();

  final playlistContexts = <DiscoveryPlaylistContext>[];
  for (final playlist in playlists
      .where((playlist) => !playlist.isSystem)
      .take(6)) {
    final detail = await playlistRepository.getById(playlist.id);
    if (!ref.mounted) return const DiscoveryContext();
    final songs =
        detail?.songs
            .map((entity) => entity.toSong())
            .where((song) => song.isYoutube)
            .take(12)
            .toList() ??
        const <Song>[];
    if (songs.isEmpty) continue;
    playlistContexts.add(
      DiscoveryPlaylistContext(name: playlist.name, songs: songs),
    );
  }

  final currentQueue = ref.read(octuneQueueControllerProvider).playQueue;

  return DiscoveryContext(
    favorites: favorites.where((song) => song.isYoutube).take(24).toList(),
    playlists: playlistContexts,
    currentQueue:
        currentQueue
            .map((track) => track.toSong())
            .where((song) => song.isYoutube)
            .take(24)
            .toList(),
    recentlyPlayed:
        (recentlyPlayed ?? const <Song>[])
            .where((song) => song.isYoutube)
            .take(20)
            .toList(),
  );
}
