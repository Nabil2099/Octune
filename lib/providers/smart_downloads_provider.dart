import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../data/local/database/app_database.dart';
import '../data/models/song.dart';
import '../data/repositories/history_repository.dart';
import '../data/repositories/song_repository.dart';
import '../services/cache/youtube_cache_service.dart';

part 'smart_downloads_provider.g.dart';

class SmartDownloadsState {
  const SmartDownloadsState({
    this.cacheFavorites = false,
    this.cacheRecentlyPlayed = false,
    this.recentLimit = 20,
  });

  final bool cacheFavorites;
  final bool cacheRecentlyPlayed;
  final int recentLimit;

  SmartDownloadsState copyWith({
    bool? cacheFavorites,
    bool? cacheRecentlyPlayed,
    int? recentLimit,
  }) {
    return SmartDownloadsState(
      cacheFavorites: cacheFavorites ?? this.cacheFavorites,
      cacheRecentlyPlayed: cacheRecentlyPlayed ?? this.cacheRecentlyPlayed,
      recentLimit: recentLimit ?? this.recentLimit,
    );
  }
}

@Riverpod(keepAlive: true)
class SmartDownloads extends _$SmartDownloads {
  static const _settingsKey = 'smart_downloads';

  @override
  Future<SmartDownloadsState> build() async {
    final db = await AppDatabase.getInstance();
    final raw = await AppDatabase.settingsStore.record(_settingsKey).get(db);
    return SmartDownloadsState(
      cacheFavorites: raw?['cacheFavorites'] as bool? ?? false,
      cacheRecentlyPlayed: raw?['cacheRecentlyPlayed'] as bool? ?? false,
      recentLimit: raw?['recentLimit'] as int? ?? 20,
    );
  }

  Future<void> setCacheFavorites(bool value) async {
    final current = await future;
    final next = current.copyWith(cacheFavorites: value);
    state = AsyncData(next);
    await _save(next);
    if (value) unawaited(backfillFavorites());
  }

  Future<void> setCacheRecentlyPlayed(bool value) async {
    final current = await future;
    final next = current.copyWith(cacheRecentlyPlayed: value);
    state = AsyncData(next);
    await _save(next);
    if (value) unawaited(backfillRecentlyPlayed());
  }

  Future<void> cacheFavoriteIfNeeded(Song song, bool isFavorite) async {
    if (!isFavorite || !song.isYoutube) return;
    final settings = await future;
    if (!settings.cacheFavorites) return;
    unawaited(_queueDownload(song));
  }

  Future<void> cacheRecentlyPlayedIfNeeded(Song song) async {
    if (!song.isYoutube) return;
    final settings = await future;
    if (!settings.cacheRecentlyPlayed) return;
    unawaited(_queueDownload(song));
  }

  Future<void> backfillFavorites() async {
    final repository = await ref.read(songRepositoryProvider.future);
    final songs = await repository.getAllSongs();
    for (final song in songs.where(
      (song) => song.isYoutube && song.isFavorite,
    )) {
      unawaited(_queueDownload(song));
    }
  }

  Future<void> backfillRecentlyPlayed() async {
    final settings = await future;
    final songs = await ref
        .read(historyRepositoryProvider)
        .recentYoutubeSongs(limit: settings.recentLimit);
    for (final song in songs) {
      unawaited(_queueDownload(song));
    }
  }

  Future<void> _queueDownload(Song song) async {
    final service = await ref.read(youtubeCacheServiceProvider.future);
    await service.queueDownload(song);
  }

  Future<void> _save(SmartDownloadsState settings) async {
    final db = await AppDatabase.getInstance();
    await AppDatabase.settingsStore.record(_settingsKey).put(db, {
      'cacheFavorites': settings.cacheFavorites,
      'cacheRecentlyPlayed': settings.cacheRecentlyPlayed,
      'recentLimit': settings.recentLimit,
    });
  }
}
