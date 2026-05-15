import 'package:audio_service/audio_service.dart';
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
import 'audio_provider.dart';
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
      final cacheKey = _cacheKey(
        selectedMode,
        seeds,
        feedback,
        excludeIds,
        context,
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
  ) {
    final seedKey = seeds.map((song) => song.youtubeId ?? song.id).join('|');
    final revision = feedback.fold<int>(
      0,
      (previous, item) => item.updatedAt > previous ? item.updatedAt : previous,
    );
    return '${mode.apiValue}::$seedKey::$revision::${excludeIds.join('|')}::${context.cacheKey}';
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
    limit: 12,
  );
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

  final handler = await ref.read(audioHandlerProvider.future);
  if (!ref.mounted) return const DiscoveryContext();

  return DiscoveryContext(
    favorites: favorites.where((song) => song.isYoutube).take(24).toList(),
    playlists: playlistContexts,
    currentQueue:
        handler.queue.value
            .map(_songFromMediaItem)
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

Song _songFromMediaItem(MediaItem item) {
  final extras = item.extras ?? const <String, Object?>{};
  final sourceName = extras['source'] as String?;
  final source =
      sourceName == SongSource.youtube.name
          ? SongSource.youtube
          : SongSource.local;
  return Song(
    id: item.id,
    title: item.title,
    artist: item.artist ?? 'Unknown artist',
    album: item.album ?? 'Unknown album',
    duration: item.duration ?? Duration.zero,
    source: source,
    localPath: extras['localPath'] as String?,
    youtubeId: extras['youtubeId'] as String?,
    thumbnailUrl: extras['thumbnailUrl'] as String?,
    artworkPath: item.artUri?.toString(),
  );
}
