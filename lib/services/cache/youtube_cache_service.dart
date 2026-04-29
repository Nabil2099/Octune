import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../../data/local/database/app_database.dart';
import '../../data/local/database/song_entity.dart';
import '../../data/models/song.dart';
import '../../data/repositories/song_repository.dart';
import '../../data/youtube/yt_stream_repo.dart';
import '../../providers/youtube_provider.dart';

part 'youtube_cache_service.g.dart';

const defaultYoutubeCacheLimitBytes = 1024 * 1024 * 1024;

class YoutubeCacheStats {
  const YoutubeCacheStats({
    required this.bytes,
    required this.count,
    required this.maxBytes,
  });

  final int bytes;
  final int count;
  final int maxBytes;
}

class YoutubeCacheService {
  YoutubeCacheService(this._songRepository, this._ytStreamRepo);

  final SongRepository _songRepository;
  final YtStreamRepo _ytStreamRepo;
  final Dio _dio = Dio();

  Future<void> queueDownload(Song song) async {
    if (kIsWeb || !song.isYoutube) return;
    final youtubeId = song.youtubeId ?? song.id;
    final existing = await _songRepository.findYoutubeById(youtubeId);
    if (existing != null) {
      if (existing.cacheStatus == SongCacheStatus.queued ||
          existing.cacheStatus == SongCacheStatus.downloading) {
        return;
      }
      final cachedPath = existing.cachedAudioPath;
      if (existing.cacheStatus == SongCacheStatus.cached &&
          cachedPath != null) {
        final file = File(cachedPath);
        if (await file.exists()) return;
      }
    }

    await _songRepository.updateCacheMetadata(
      song,
      cachedAudioPath: null,
      cacheStatus: SongCacheStatus.queued,
      lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
    );

    try {
      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: null,
        cacheStatus: SongCacheStatus.downloading,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
      final dir = await _cacheDir();
      final path = '${dir.path}/$youtubeId.m4a';
      final url = await _ytStreamRepo.resolveStreamUrl(youtubeId);
      await _dio.download(
        url,
        path,
        options: Options(
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          },
        ),
      );
      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: path,
        cacheStatus: SongCacheStatus.cached,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await cleanupLru();
    } catch (e) {
      debugPrint('YouTube cache download failed for ${song.title}: $e');
      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: null,
        cacheStatus: SongCacheStatus.failed,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  Future<String?> cachedPathForVideo(String youtubeId) async {
    if (kIsWeb) return null;
    final entity = await _songRepository.findYoutubeById(youtubeId);
    if (entity == null) return null;
    if (entity.cacheStatus != SongCacheStatus.cached ||
        entity.cachedAudioPath == null) {
      return null;
    }
    final file = File(entity.cachedAudioPath!);
    if (await file.exists()) {
      await _touch(entity);
      return entity.cachedAudioPath;
    }
    await _songRepository.updateCacheMetadata(
      entity.toSong(),
      cachedAudioPath: entity.cachedAudioPath,
      cacheStatus: SongCacheStatus.missing,
      lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
    );
    return null;
  }

  Future<void> verifyCachedSong(Song song) async {
    final path = song.cachedAudioPath;
    if (!song.isYoutube || path == null) return;
    final exists = await File(path).exists();
    await _songRepository.updateCacheMetadata(
      song,
      cachedAudioPath: path,
      cacheStatus: exists ? SongCacheStatus.cached : SongCacheStatus.missing,
      lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> removeCachedSong(Song song) async {
    final path = song.cachedAudioPath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    await _songRepository.updateCacheMetadata(
      song,
      cachedAudioPath: null,
      cacheStatus: SongCacheStatus.none,
      lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> purgeAll() async {
    if (kIsWeb) return;
    final dir = await _cacheDir();
    if (await dir.exists()) {
      for (final entry in dir.listSync()) {
        if (entry is File) await entry.delete();
      }
    }
    final songs = await _songRepository.getAllSongs();
    for (final song in songs.where((song) => song.isYoutube)) {
      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: null,
        cacheStatus: SongCacheStatus.none,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  Future<void> cleanupLru({int? maxBytes}) async {
    if (kIsWeb) return;
    final limit = maxBytes ?? await getCacheLimitBytes();
    final cached =
        (await _songRepository.getAllSongs())
            .where(
              (song) =>
                  song.isYoutube &&
                  song.cachedAudioPath != null &&
                  song.cacheStatus == SongCacheStatus.cached,
            )
            .toList();
    final entries = <({Song song, File file, int size})>[];
    for (final song in cached) {
      final file = File(song.cachedAudioPath!);
      if (!await file.exists()) continue;
      entries.add((song: song, file: file, size: await file.length()));
    }
    var total = entries.fold<int>(0, (sum, entry) => sum + entry.size);
    entries.sort(
      (a, b) =>
          (a.song.lastVerifiedAt ?? 0).compareTo(b.song.lastVerifiedAt ?? 0),
    );
    for (final entry in entries) {
      if (total <= limit) break;
      await entry.file.delete();
      total -= entry.size;
      await removeCachedSong(entry.song);
    }
  }

  Stream<YoutubeCacheStats> watchCacheStats() async* {
    final db = await AppDatabase.getInstance();
    yield* AppDatabase.songsStore
        .query()
        .onSnapshots(db)
        .asyncMap((_) => cacheStats());
  }

  Future<YoutubeCacheStats> cacheStats() async {
    final songs = await _songRepository.getAllSongs();
    var bytes = 0;
    var count = 0;
    for (final song in songs) {
      final path = song.cachedAudioPath;
      if (!song.isYoutube || path == null) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      bytes += await file.length();
      count += 1;
    }
    return YoutubeCacheStats(
      bytes: bytes,
      count: count,
      maxBytes: await getCacheLimitBytes(),
    );
  }

  Future<int> getCacheLimitBytes() async {
    final db = await AppDatabase.getInstance();
    final raw = await AppDatabase.settingsStore
        .record('youtube_cache_max_bytes')
        .get(db);
    return raw?['value'] as int? ?? defaultYoutubeCacheLimitBytes;
  }

  Future<void> setCacheLimitBytes(int bytes) async {
    final db = await AppDatabase.getInstance();
    await AppDatabase.settingsStore.record('youtube_cache_max_bytes').put(db, {
      'value': bytes,
    });
    await cleanupLru(maxBytes: bytes);
  }

  Future<Directory> _cacheDir() async {
    final root = await getApplicationSupportDirectory();
    final dir = Directory('${root.path}/youtube_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _touch(SongEntity entity) {
    return _songRepository.updateCacheMetadata(
      entity.toSong(),
      cachedAudioPath: entity.cachedAudioPath,
      cacheStatus: SongCacheStatus.cached,
      lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

@riverpod
Future<YoutubeCacheService> youtubeCacheService(Ref ref) async {
  final songRepository = await ref.watch(songRepositoryProvider.future);
  final streamRepo = ref.watch(ytStreamRepoProvider);
  return YoutubeCacheService(songRepository, streamRepo);
}

@riverpod
Stream<YoutubeCacheStats> youtubeCacheStats(Ref ref) async* {
  final service = await ref.watch(youtubeCacheServiceProvider.future);
  yield* service.watchCacheStats();
}
