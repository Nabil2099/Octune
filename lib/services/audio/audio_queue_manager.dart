import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/media_url_helper.dart';
import '../../data/models/song.dart';
import '../../data/youtube/api_client.dart';
import '../../data/youtube/yt_stream_repo.dart';
import '../cache/youtube_cache_service.dart';
import 'audio_service_handler.dart';

const _ytHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
};

/// A sentinel URI used for YouTube tracks that haven't been resolved yet.
/// Using HTTPS so it doesn't trigger cleartext errors even if accidentally loaded.
final _dummyUri = Uri.parse('https://localhost/unresolved');

class AudioQueueManager {
  final AudioPlayer _player;
  final AudioHandler _audioHandler;
  final YtStreamRepo _ytStreamRepo;
  final ApiClient _apiClient;
  final YoutubeCacheService _cacheService;

  final List<AudioSource> _audioSources = [];

  /// Tracks which YouTube video IDs have already been resolved.
  final Set<String> _resolvedIds = {};

  /// Tracks indices currently being resolved to prevent duplicate work.
  final Set<int> _resolvingIndices = {};
  final Set<String> _prefetchingIds = {};
  final Set<String> _prefetchedIds = {};

  AudioQueueManager(
    this._player,
    this._audioHandler,
    this._ytStreamRepo,
    this._apiClient,
    this._cacheService,
  ) {
    if (_audioHandler is AudioServiceHandler) {
      final handler = _audioHandler;
      handler.resolveAndSkipToQueueItem = skipToIndex;
      handler.resolveAndSkipToNext = skipNext;
      handler.resolveAndSkipToPrevious = skipPrevious;
    }
    _listenToAdvance();
  }

  void _listenToAdvance() {
    _player.currentIndexStream.listen((index) {
      if (index == null || _audioSources.isEmpty) return;
      if (_player.playing) _prefetchUpcoming(index);
    });

    _player.playingStream.listen((playing) {
      final index = _player.currentIndex;
      if (playing && index != null) _prefetchUpcoming(index);
    });
  }

  /// Resolves a dummy placeholder to a real stream URL in-place.
  Future<bool> resolveIndex(int index, {bool throwOnError = false}) async {
    if (index < 0 || index >= _audioSources.length) return false;
    if (_resolvingIndices.contains(index)) return true;
    final watch = Stopwatch()..start();

    final source = _audioSources[index] as UriAudioSource;
    final tag = source.tag as MediaItem;

    // Skip non-YouTube or already-resolved items
    if (tag.extras?['source'] != SongSource.youtube.name) return true;
    final videoId = tag.extras?['youtubeId'] as String?;
    if (videoId == null || source.uri != _dummyUri) return true;

    _resolvingIndices.add(index);
    try {
      final cachedPath = await _cacheService.cachedPathForVideo(videoId);
      if (cachedPath != null) {
        final newSource = AudioSource.uri(Uri.file(cachedPath), tag: tag);
        if (index < _audioSources.length) {
          await _player.removeAudioSourceAt(index);
          _audioSources.removeAt(index);
          await _player.insertAudioSource(index, newSource);
          _audioSources.insert(index, newSource);
        }
        _debugLog(
          'resolveIndex index=$index id=$videoId cache_hit duration=${watch.elapsedMilliseconds}ms',
        );
        return true;
      }

      final url = await _ytStreamRepo.resolveStreamUrl(videoId);

      final newSource = AudioSource.uri(
        Uri.parse(url),
        tag: tag,
        headers: _ytHeaders,
      );

      // Swap out the dummy for the real stream
      if (index < _audioSources.length) {
        await _player.removeAudioSourceAt(index);
        _audioSources.removeAt(index);
        await _player.insertAudioSource(index, newSource);
        _audioSources.insert(index, newSource);
        _resolvedIds.add(videoId);
      }
      _debugLog(
        'resolveIndex index=$index id=$videoId network duration=${watch.elapsedMilliseconds}ms',
      );
      return true;
    } catch (e) {
      _debugLog(
        'resolveIndex index=$index id=$videoId fail duration=${watch.elapsedMilliseconds}ms error=$e',
      );
      if (throwOnError) rethrow;
      return false;
    } finally {
      _resolvingIndices.remove(index);
    }
  }

  Future<void> loadQueue(
    List<Song> songs, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
  }) async {
    if (songs.isEmpty) {
      _audioSources.clear();
      _resolvedIds.clear();
      _resolvingIndices.clear();
      _prefetchingIds.clear();
      _prefetchedIds.clear();
      await _audioHandler.updateQueue(const []);
      await _player.stop();
      return;
    }

    final loadWatch = Stopwatch()..start();
    final safeInitialIndex = initialIndex.clamp(0, songs.length - 1);
    final queueSession = DateTime.now().microsecondsSinceEpoch;

    // Reset state
    _resolvedIds.clear();
    _resolvingIndices.clear();
    _prefetchingIds.clear();
    _prefetchedIds.clear();

    final mediaWatch = Stopwatch()..start();
    final mediaItems = <MediaItem>[];
    for (var index = 0; index < songs.length; index++) {
      mediaItems.add(
        _mediaItemForSong(
          songs[index],
          queueKey: '$queueSession-$index-${songs[index].id}',
        ),
      );
    }
    _debugLog(
      'loadQueue songs=${songs.length} initial=$safeInitialIndex mediaItems=${mediaWatch.elapsedMilliseconds}ms',
    );

    // ── Pre-resolve the initial track so playback starts instantly ──
    final initialSong = songs[safeInitialIndex];
    String? initialStreamUrl;
    final initialYoutubeId =
        initialSong.isYoutube ? initialSong.youtubeId ?? initialSong.id : null;
    if (initialYoutubeId != null) {
      final resolveWatch = Stopwatch()..start();
      try {
        final cachedPath = await _cacheService.cachedPathForVideo(
          initialYoutubeId,
        );
        if (cachedPath != null) {
          initialStreamUrl = cachedPath;
          _debugLog(
            'loadQueue initialResolve id=$initialYoutubeId cache_hit duration=${resolveWatch.elapsedMilliseconds}ms',
          );
        } else {
          initialStreamUrl = await _ytStreamRepo.resolveStreamUrl(
            initialYoutubeId,
          );
          _resolvedIds.add(initialYoutubeId);
          _debugLog(
            'loadQueue initialResolve id=$initialYoutubeId network duration=${resolveWatch.elapsedMilliseconds}ms',
          );
        }
      } catch (e) {
        _debugLog(
          'loadQueue initialResolve id=$initialYoutubeId fail duration=${resolveWatch.elapsedMilliseconds}ms error=$e',
        );
        rethrow; // Let caller handle – can't play without a URL
      }
    }

    // ── Build the audio source list ──
    final sourceWatch = Stopwatch()..start();
    final audioSources = <AudioSource>[];
    for (int i = 0; i < mediaItems.length; i++) {
      final item = mediaItems[i];
      final sourceStr = item.extras?['source'];

      if (kIsWeb && sourceStr == SongSource.youtube.name) {
        final videoId = item.extras?['youtubeId'] as String?;
        if (videoId != null) _resolvedIds.add(videoId);
      }

      if (i == safeInitialIndex && initialStreamUrl != null) {
        audioSources.add(
          _audioSourceForItem(item, streamUrl: initialStreamUrl),
        );
      } else {
        audioSources.add(_audioSourceForItem(item));
      }
    }
    _debugLog('loadQueue audioSources=${sourceWatch.elapsedMilliseconds}ms');

    _audioSources
      ..clear()
      ..addAll(audioSources);

    final setSourcesWatch = Stopwatch()..start();
    await _player.setAudioSources(
      audioSources,
      initialIndex: safeInitialIndex,
      initialPosition: initialPosition,
    );
    _debugLog(
      'loadQueue setAudioSources=${setSourcesWatch.elapsedMilliseconds}ms',
    );
    final handlerWatch = Stopwatch()..start();
    await _audioHandler.updateQueue(mediaItems);
    _debugLog('loadQueue updateQueue=${handlerWatch.elapsedMilliseconds}ms');
    _startPlayback();
    _prefetchUpcoming(safeInitialIndex);
    _debugLog('loadQueue total=${loadWatch.elapsedMilliseconds}ms');
  }

  Future<void> skipToIndex(int index) async {
    if (index < 0 || index >= _audioSources.length) return;
    await resolveIndex(index, throwOnError: true);
    await _player.seek(Duration.zero, index: index);
    _startPlayback();
    _prefetchUpcoming(index);
  }

  Future<void> playNext(Song song) async {
    if (_audioSources.isEmpty) {
      await loadQueue([song]);
      return;
    }

    final currentIndex = _player.currentIndex ?? -1;
    final insertIndex = (currentIndex + 1).clamp(0, _audioSources.length);
    await _insertSong(song, insertIndex);
  }

  Future<void> addToQueue(Song song) async {
    if (_audioSources.isEmpty) {
      await loadQueue([song]);
      return;
    }

    await _insertSong(song, _audioSources.length);
  }

  Future<void> skipNext() async {
    final nextIndex = _player.nextIndex;
    if (nextIndex == null) return;
    await skipToIndex(nextIndex);
  }

  Future<void> skipPrevious() async {
    final previousIndex = _player.previousIndex;
    if (previousIndex == null) return;
    await skipToIndex(previousIndex);
  }

  Future<void> removeQueueItem(int index) async {
    if (index < 0 || index >= _audioSources.length) return;
    await _player.removeAudioSourceAt(index);
    _audioSources.removeAt(index);
    final currentQueue = _audioHandler.queue.value;
    final newQueue = List<MediaItem>.from(currentQueue)..removeAt(index);
    await _audioHandler.updateQueue(newQueue);
  }

  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= _audioSources.length ||
        newIndex < 0 ||
        newIndex > _audioSources.length) {
      return;
    }

    final targetIndex =
        newIndex == _audioSources.length ? newIndex - 1 : newIndex;
    await _player.moveAudioSource(oldIndex, targetIndex);
    final source = _audioSources.removeAt(oldIndex);
    _audioSources.insert(targetIndex, source);

    final currentQueue = List<MediaItem>.from(_audioHandler.queue.value);
    final item = currentQueue.removeAt(oldIndex);
    currentQueue.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, item);
    await _audioHandler.updateQueue(currentQueue);
  }

  Future<void> _insertSong(Song song, int index) async {
    final safeIndex = index.clamp(0, _audioSources.length);
    final item = _mediaItemForSong(
      song,
      queueKey:
          '${DateTime.now().microsecondsSinceEpoch}-$safeIndex-${song.id}',
    );
    final source = _audioSourceForItem(item);

    await _player.insertAudioSource(safeIndex, source);
    _audioSources.insert(safeIndex, source);

    final currentQueue = List<MediaItem>.from(_audioHandler.queue.value);
    currentQueue.insert(safeIndex, item);
    await _audioHandler.updateQueue(currentQueue);
  }

  MediaItem _mediaItemForSong(Song song, {required String queueKey}) {
    return MediaItem(
      id: song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      duration: song.duration,
      artUri: safeArtUri(song, _apiClient),
      extras: {
        'source': song.source.name,
        'localPath': song.localPath,
        'youtubeId':
            song.isYoutube ? song.youtubeId ?? song.id : song.youtubeId,
        'thumbnailUrl': song.thumbnailUrl,
        'cachedAudioPath': song.cachedAudioPath,
        'cacheStatus': song.cacheStatus.name,
        'queueKey': queueKey,
      },
    );
  }

  AudioSource _audioSourceForItem(MediaItem item, {String? streamUrl}) {
    final sourceStr = item.extras?['source'];
    if (sourceStr == SongSource.local.name) {
      final path = item.extras!['localPath'] as String;
      return AudioSource.uri(Uri.file(path), tag: item);
    }

    if (kIsWeb) {
      final videoId = item.extras?['youtubeId'] as String?;
      return AudioSource.uri(
        videoId == null
            ? _dummyUri
            : Uri.parse(_ytStreamRepo.webProxyUrl(videoId)),
        tag: item,
      );
    }

    final uri =
        streamUrl == null
            ? _dummyUri
            : streamUrl.startsWith('http')
            ? Uri.parse(streamUrl)
            : Uri.file(streamUrl);
    return AudioSource.uri(
      uri,
      tag: item,
      headers:
          streamUrl != null && streamUrl.startsWith('http') ? _ytHeaders : null,
    );
  }

  void _startPlayback() {
    final watch = Stopwatch()..start();
    unawaited(
      _player
          .play()
          .then(
            (_) => _debugLog(
              'player.play completed duration=${watch.elapsedMilliseconds}ms',
            ),
          )
          .catchError((Object error, StackTrace stackTrace) {
            _debugLog(
              'player.play failed duration=${watch.elapsedMilliseconds}ms error=$error',
            );
          }),
    );
  }

  void _prefetchUpcoming(int currentIndex, {int count = 2}) {
    if (kIsWeb || _audioSources.isEmpty) return;
    final ids = <String>[];
    for (
      var index = currentIndex + 1;
      index < _audioSources.length && ids.length < count;
      index++
    ) {
      final source = _audioSources[index] as UriAudioSource;
      if (source.uri != _dummyUri) continue;
      final tag = source.tag as MediaItem;
      if (tag.extras?['source'] != SongSource.youtube.name) continue;
      final videoId = tag.extras?['youtubeId'] as String?;
      if (videoId == null ||
          _resolvedIds.contains(videoId) ||
          _prefetchedIds.contains(videoId) ||
          _prefetchingIds.contains(videoId)) {
        continue;
      }
      ids.add(videoId);
    }
    if (ids.isEmpty) return;

    _prefetchingIds.addAll(ids);
    _debugLog('prefetchUpcoming current=$currentIndex ids=${ids.length}');
    unawaited(
      _ytStreamRepo.prefetchStreamUrls(ids).whenComplete(() {
        _prefetchingIds.removeAll(ids);
        _prefetchedIds.addAll(ids);
      }),
    );
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[AudioQueueManager] $message');
  }
}
