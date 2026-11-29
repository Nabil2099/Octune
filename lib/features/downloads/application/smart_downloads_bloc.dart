import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sembast/sembast.dart';

import '../../../core/state/load_state.dart';
import '../../../data/local/database/app_database.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../data/repositories/song_repository.dart';
import '../../../services/cache/youtube_cache_service.dart';
import 'smart_downloads_event.dart';
import 'smart_downloads_state.dart';

class SmartDownloadsBloc
    extends Bloc<SmartDownloadsEvent, SmartDownloadsState> {
  SmartDownloadsBloc(this._database, this._songs, this._history, this._cache)
    : super(const SmartDownloadsState()) {
    on<SmartDownloadsStarted>(_onStart);
    on<CacheStatsRequested>((event, emit) async {
      final stats = await LoadState.capture(_cache.cacheStats);
      if (!emit.isDone) emit(state.copyWith(stats: stats));
    });
    on<SmartDownloadAction>(
      _onAction,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    on<CacheCommand>(
      (event, emit) => event.completeWith(() async {
        switch (event) {
          case DownloadSongsRequested(:final songs, :final sourceName):
            await _cache.queueDownloads(songs, sourceName: sourceName);
          case CachedSongRemovalRequested(:final song):
            await _cache.removeCachedSong(song);
          case CachedSongsRemovalRequested(:final songs):
            for (final song in songs) {
              await _cache.removeCachedSong(song);
            }
          case SongRedownloadRequested(:final song):
            await _cache.removeCachedSong(song);
            await _cache.queueDownload(song);
          case CacheLimitChanged(:final bytes):
            await _cache.setCacheLimitBytes(bytes);
          case CacheCleanupRequested():
            await _cache.cleanupLru();
          case CachePurgeRequested():
            await _cache.purgeAll();
        }
        if (!isClosed) add(const CacheStatsRequested());
      }),
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final Database _database;
  final SongRepository _songs;
  final HistoryRepository _history;
  final YoutubeCacheService _cache;
  static const _settingsKey = 'smart_downloads';
  late final _initialSettings = _loadPreferences();

  Future<SmartDownloadPreferences> _loadPreferences() async {
    final raw = await AppDatabase.settingsStore
        .record(_settingsKey)
        .get(_database);
    return SmartDownloadPreferences(
      cacheFavorites: raw?['cacheFavorites'] as bool? ?? false,
      cacheRecentlyPlayed: raw?['cacheRecentlyPlayed'] as bool? ?? false,
      recentLimit: raw?['recentLimit'] as int? ?? 20,
    );
  }

  Future<void> _onStart(
    SmartDownloadsStarted event,
    Emitter<SmartDownloadsState> emit,
  ) async {
    final preferences = await LoadState.capture(() => _initialSettings);
    if (emit.isDone) return;
    if (state.preferences.isLoading) {
      emit(state.copyWith(preferences: preferences));
    }
    await Future.wait([
      emit.forEach(
        _cache.watchCacheStats(),
        onData: (stats) => state.copyWith(stats: Loaded(stats)),
        onError:
            (error, stack) => state.copyWith(stats: LoadFailed(error, stack)),
      ),
      emit.forEach(
        _cache.watchDownloadState(),
        onData: (progress) => state.copyWith(progress: Loaded(progress)),
        onError:
            (error, stack) =>
                state.copyWith(progress: LoadFailed(error, stack)),
      ),
    ]);
  }

  Future<void> _onAction(
    SmartDownloadAction event,
    Emitter<SmartDownloadsState> emit,
  ) async {
    try {
      final preferences = state.preferences.value ?? await _initialSettings;
      switch (event) {
        case AutoCacheFavoritesChanged(:final value):
          await _save(preferences.copyWith(cacheFavorites: value), emit);
          if (value) {
            final songs = await _songs.getAllSongs();
            await _cache.queueDownloads(
              songs.where((song) => song.isYoutube && song.isFavorite).toList(),
            );
          }
        case AutoCacheRecentlyPlayedChanged(:final value):
          await _save(preferences.copyWith(cacheRecentlyPlayed: value), emit);
          if (value) {
            final songs = await _history.recentYoutubeSongs(
              limit: preferences.recentLimit,
            );
            await _cache.queueDownloads(songs);
          }
        case CacheFavorite(:final song, :final isFavorite):
          if (isFavorite && song.isYoutube && preferences.cacheFavorites) {
            await _cache.queueDownload(song);
          }
        case CacheRecentlyPlayed(:final song):
          if (song.isYoutube && preferences.cacheRecentlyPlayed) {
            await _cache.queueDownload(song);
          }
      }
    } catch (error, stackTrace) {
      if (state.preferences.isLoading) {
        if (!emit.isDone) {
          emit(state.copyWith(preferences: LoadFailed(error, stackTrace)));
        }
      } else {
        addError(error, stackTrace);
      }
    }
  }

  Future<void> _save(
    SmartDownloadPreferences settings,
    Emitter<SmartDownloadsState> emit,
  ) async {
    await AppDatabase.settingsStore.record(_settingsKey).put(_database, {
      'cacheFavorites': settings.cacheFavorites,
      'cacheRecentlyPlayed': settings.cacheRecentlyPlayed,
      'recentLimit': settings.recentLimit,
    });
    if (!emit.isDone) emit(state.copyWith(preferences: Loaded(settings)));
  }
}
