import 'dart:async';
import 'dart:collection';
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

class YoutubeDownloadState {
  const YoutubeDownloadState({
    this.total = 0,
    this.queued = 0,
    this.downloading = 0,
    this.completed = 0,
    this.failed = 0,
    this.skipped = 0,
    this.activeTitle,
    this.activeProgress = 0,
    this.sourceName,
  });

  final int total;
  final int queued;
  final int downloading;
  final int completed;
  final int failed;
  final int skipped;
  final String? activeTitle;
  final double activeProgress;
  final String? sourceName;

  bool get isActive => queued > 0 || downloading > 0;

  YoutubeDownloadState copyWith({
    int? total,
    int? queued,
    int? downloading,
    int? completed,
    int? failed,
    int? skipped,
    String? activeTitle,
    double? activeProgress,
    String? sourceName,
    bool clearActiveTitle = false,
  }) {
    return YoutubeDownloadState(
      total: total ?? this.total,
      queued: queued ?? this.queued,
      downloading: downloading ?? this.downloading,
      completed: completed ?? this.completed,
      failed: failed ?? this.failed,
      skipped: skipped ?? this.skipped,
      activeTitle: clearActiveTitle ? null : activeTitle ?? this.activeTitle,
      activeProgress: activeProgress ?? this.activeProgress,
      sourceName: sourceName ?? this.sourceName,
    );
  }
}

class _DownloadJob {
  const _DownloadJob({required this.song, required this.youtubeId});

  final Song song;
  final String youtubeId;
}

class YoutubeCacheService {
  YoutubeCacheService(this._songRepository, this._ytStreamRepo);

  final SongRepository _songRepository;
  final YtStreamRepo _ytStreamRepo;
  final Dio _dio = Dio();
  final Queue<_DownloadJob> _downloadQueue = Queue<_DownloadJob>();
  final Set<String> _queuedIds = {};
  final Set<String> _downloadingIds = {};
  final StreamController<YoutubeDownloadState> _downloadStateController =
      StreamController<YoutubeDownloadState>.broadcast();

  YoutubeDownloadState _downloadState = const YoutubeDownloadState();
  bool _isProcessingQueue = false;

  Future<void> queueDownload(Song song) async {
    await queueDownloads([song]);
  }

  Future<void> queueDownloads(List<Song> songs, {String? sourceName}) async {
    final youtubeSongs = songs.where((song) => song.isYoutube).toList();
    if (youtubeSongs.isEmpty) return;

    if (kIsWeb) {
      _setDownloadState(
        _downloadState.copyWith(
          total: youtubeSongs.length,
          queued: 0,
          downloading: 0,
          completed: 0,
          failed: 0,
          skipped: youtubeSongs.length,
          activeProgress: 0,
          sourceName: sourceName,
          clearActiveTitle: true,
        ),
      );
      return;
    }

    var skipped = 0;
    var accepted = 0;
    for (final song in youtubeSongs) {
      final youtubeId = song.youtubeId ?? song.id;
      if (_queuedIds.contains(youtubeId) ||
          _downloadingIds.contains(youtubeId)) {
        skipped += 1;
        continue;
      }

      final existing = await _songRepository.findYoutubeById(youtubeId);
      if (existing != null) {
        if (existing.cacheStatus == SongCacheStatus.queued ||
            existing.cacheStatus == SongCacheStatus.downloading) {
          skipped += 1;
          continue;
        }
        final cachedPath = existing.cachedAudioPath;
        if (existing.cacheStatus == SongCacheStatus.cached &&
            cachedPath != null) {
          final file = File(cachedPath);
          if (await file.exists()) {
            skipped += 1;
            continue;
          }
        }
      }

      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: null,
        cacheStatus: SongCacheStatus.queued,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
      _downloadQueue.add(_DownloadJob(song: song, youtubeId: youtubeId));
      _queuedIds.add(youtubeId);
      accepted += 1;
    }

    _setDownloadState(
      YoutubeDownloadState(
        total: accepted + skipped,
        queued: _downloadQueue.length,
        downloading: _downloadingIds.length,
        completed: 0,
        failed: 0,
        skipped: skipped,
        sourceName: sourceName,
      ),
    );

    unawaited(_processQueue());
  }

  Stream<YoutubeDownloadState> watchDownloadState() async* {
    yield _downloadState;
    yield* _downloadStateController.stream;
  }

  Future<void> _processQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;
    try {
      while (_downloadQueue.isNotEmpty) {
        final job = _downloadQueue.removeFirst();
        _queuedIds.remove(job.youtubeId);
        _downloadingIds.add(job.youtubeId);
        await _downloadSong(job);
        _downloadingIds.remove(job.youtubeId);
      }
    } finally {
      _isProcessingQueue = false;
      _setDownloadState(
        _downloadState.copyWith(
          queued: _downloadQueue.length,
          downloading: _downloadingIds.length,
          activeProgress: 0,
          clearActiveTitle: true,
        ),
      );
      if (_downloadQueue.isNotEmpty) unawaited(_processQueue());
    }
  }

  Future<void> _downloadSong(_DownloadJob job) async {
    final song = job.song;
    final youtubeId = job.youtubeId;

    _setDownloadState(
      _downloadState.copyWith(
        queued: _downloadQueue.length,
        downloading: _downloadingIds.length,
        activeTitle: song.title,
        activeProgress: 0,
      ),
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
        onReceiveProgress: (received, total) {
          if (total <= 0) return;
          _setDownloadState(
            _downloadState.copyWith(
              activeProgress: (received / total).clamp(0, 1),
            ),
          );
        },
      );
      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: path,
        cacheStatus: SongCacheStatus.cached,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await cleanupLru();
      _setDownloadState(
        _downloadState.copyWith(
          queued: _downloadQueue.length,
          completed: _downloadState.completed + 1,
          activeProgress: 1,
        ),
      );
    } catch (e) {
      debugPrint('YouTube cache download failed for ${song.title}: $e');
      await _songRepository.updateCacheMetadata(
        song,
        cachedAudioPath: null,
        cacheStatus: SongCacheStatus.failed,
        lastVerifiedAt: DateTime.now().millisecondsSinceEpoch,
      );
      _setDownloadState(
        _downloadState.copyWith(
          queued: _downloadQueue.length,
          failed: _downloadState.failed + 1,
          activeProgress: 0,
        ),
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

  void _setDownloadState(YoutubeDownloadState state) {
    _downloadState = state;
    if (!_downloadStateController.isClosed) {
      _downloadStateController.add(state);
    }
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

@riverpod
Stream<YoutubeDownloadState> youtubeDownloadState(Ref ref) async* {
  final service = await ref.watch(youtubeCacheServiceProvider.future);
  yield* service.watchDownloadState();
}
