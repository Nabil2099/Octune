import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../services/cache/youtube_cache_service.dart';

final class SmartDownloadPreferences extends Equatable {
  const SmartDownloadPreferences({
    this.cacheFavorites = false,
    this.cacheRecentlyPlayed = false,
    this.recentLimit = 20,
  });

  final bool cacheFavorites;
  final bool cacheRecentlyPlayed;
  final int recentLimit;

  @override
  List<Object?> get props => [cacheFavorites, cacheRecentlyPlayed, recentLimit];

  SmartDownloadPreferences copyWith({
    bool? cacheFavorites,
    bool? cacheRecentlyPlayed,
    int? recentLimit,
  }) {
    return SmartDownloadPreferences(
      cacheFavorites: cacheFavorites ?? this.cacheFavorites,
      cacheRecentlyPlayed: cacheRecentlyPlayed ?? this.cacheRecentlyPlayed,
      recentLimit: recentLimit ?? this.recentLimit,
    );
  }
}

final class SmartDownloadsState extends Equatable {
  const SmartDownloadsState({
    this.preferences = const Loading(),
    this.stats = const Loading(),
    this.progress = const Loading(),
  });

  final LoadState<SmartDownloadPreferences> preferences;
  final LoadState<YoutubeCacheStats> stats;
  final LoadState<YoutubeDownloadState> progress;

  SmartDownloadsState copyWith({
    LoadState<SmartDownloadPreferences>? preferences,
    LoadState<YoutubeCacheStats>? stats,
    LoadState<YoutubeDownloadState>? progress,
  }) => SmartDownloadsState(
    preferences: preferences ?? this.preferences,
    stats: stats ?? this.stats,
    progress: progress ?? this.progress,
  );

  @override
  List<Object?> get props => [preferences, stats, progress];
}
