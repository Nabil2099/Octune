import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/media_url_helper.dart';
import '../../data/models/song.dart';
import '../../data/youtube/api_exception.dart';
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

class QueueMergeResult {
  const QueueMergeResult({
    required this.added,
    required this.skippedDuplicates,
  });

  final int added;
  final int skippedDuplicates;
}

class _InitialPlaybackSource {
  const _InitialPlaybackSource({required this.index, this.streamUrl});

  final int index;
  final String? streamUrl;
}

String queueIdentityForSong(Song song) {
  if (song.isYoutube) return 'youtube:${song.youtubeId ?? song.id}';
  return 'local:${song.localPath ?? song.id}';
}

class AudioQueueManager {
  final AudioPlayer _player;
  final AudioHandler _audioHandler;
  final YtStreamRepo _ytStreamRepo;
  final ApiClient _apiClient;
  final YoutubeCacheService _cacheService;

  final List<AudioSource> _audioSources = [];

  /// Tracks which YouTube video IDs have already been resolved.
  final Set<String> _resolvedIds = {};

  /// Tracks queue items currently being resolved to prevent duplicate work.
  final Map<String, Future<bool>> _resolvingQueueKeyTasks = {};
  final Set<String> _prefetchingIds = {};
  final Set<String> _prefetchedIds = {};
  final Set<String> _failedResolveIds = {};
  Future<void> _mutationTail = Future<void>.value();
  var _queueGeneration = 0;
  var _isReplacingQueue = false;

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
      if (_isReplacingQueue || index == null || _audioSources.isEmpty) return;
      if (_player.currentIndex != index) return;
      unawaited(_resolveCurrentIfNeeded(index));
      if (_player.playing) _prefetchUpcoming(index);
    });

    _player.playingStream.listen((playing) {
      if (_isReplacingQueue) return;
      final index = _player.currentIndex;
      if (playing && index != null) _prefetchUpcoming(index);
    });
  }

  /// Resolves a dummy placeholder to a real stream URL in-place.
  Future<bool> resolveIndex(
    int index, {
    bool throwOnError = false,
    int? expectedGeneration,
  }) async {
    if (!_isCurrentGeneration(expectedGeneration)) return false;
    if (index < 0 || index >= _audioSources.length) return false;
    final queueKey = _queueKeyForSource(_audioSources[index]);
    if (queueKey == null) return false;

    final existingTask = _resolvingQueueKeyTasks[queueKey];
    if (existingTask != null) return existingTask;

    final task = _resolveQueueKey(
      queueKey,
      initialIndex: index,
      throwOnError: throwOnError,
      expectedGeneration: expectedGeneration,
    );
    _resolvingQueueKeyTasks[queueKey] = task;
    return task.whenComplete(() {
      if (identical(_resolvingQueueKeyTasks[queueKey], task)) {
        _resolvingQueueKeyTasks.remove(queueKey);
      }
    });
  }

  Future<bool> _resolveQueueKey(
    String queueKey, {
    required int initialIndex,
    required bool throwOnError,
    int? expectedGeneration,
  }) async {
    if (!_isCurrentGeneration(expectedGeneration)) return false;
    final watch = Stopwatch()..start();

    final index = _indexForQueueKey(queueKey);
    if (index == null) return false;
    final source = _audioSources[index] as UriAudioSource;
    final tag = source.tag as MediaItem;

    // Skip non-YouTube or already-resolved items
    if (tag.extras?['source'] != SongSource.youtube.name) return true;
    final videoId = tag.extras?['youtubeId'] as String?;
    if (videoId == null || source.uri != _dummyUri) return true;

    try {
      final cachedPath = await _cacheService.cachedPathForVideo(videoId);
      if (!_isCurrentGeneration(expectedGeneration)) return false;
      if (cachedPath != null) {
        final newSource = AudioSource.uri(Uri.file(cachedPath), tag: tag);
        final replaced = await _replaceSourceIfStillCurrent(
          queueKey,
          oldSource: source,
          newSource: newSource,
          expectedGeneration: expectedGeneration,
        );
        if (!replaced) return false;
        _resolvedIds.add(videoId);
        _debugLog(
          'resolveIndex index=$index id=$videoId cache_hit duration=${watch.elapsedMilliseconds}ms',
        );
        return true;
      }

      final url = await _ytStreamRepo.resolveStreamUrl(videoId);
      if (!_isCurrentGeneration(expectedGeneration)) return false;

      final newSource = AudioSource.uri(
        Uri.parse(url),
        tag: tag,
        headers: _ytHeaders,
      );

      // Swap out the dummy for the real stream
      final replaced = await _replaceSourceIfStillCurrent(
        queueKey,
        oldSource: source,
        newSource: newSource,
        expectedGeneration: expectedGeneration,
      );
      if (!replaced) return false;
      _resolvedIds.add(videoId);
      _debugLog(
        'resolveIndex index=$initialIndex currentIndex=${_indexForQueueKey(queueKey)} id=$videoId network duration=${watch.elapsedMilliseconds}ms',
      );
      return true;
    } catch (e) {
      if (_isUnavailableStreamError(e)) _failedResolveIds.add(videoId);
      _debugLog(
        'resolveIndex index=$initialIndex id=$videoId fail duration=${watch.elapsedMilliseconds}ms error=$e',
      );
      if (throwOnError) rethrow;
      return false;
    }
  }

  Future<int?> loadQueue(
    List<Song> songs, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
  }) {
    return _runQueueMutation(
      () => _loadQueueLocked(
        songs,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
      ),
    );
  }

  Future<int?> _loadQueueLocked(
    List<Song> songs, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
  }) async {
    await _disableBuiltInShuffleLocked();
    final handler = _audioHandler is AudioServiceHandler ? _audioHandler : null;
    handler?.beginQueueReplacement(const []);
    await _clearCurrentQueueLocked(handler);

    if (songs.isEmpty) {
      _isReplacingQueue = false;
      handler?.endQueueReplacement();
      return null;
    }

    final loadWatch = Stopwatch()..start();
    final safeInitialIndex = initialIndex.clamp(0, songs.length - 1);
    final queueSession = DateTime.now().microsecondsSinceEpoch;

    // Reset state
    _resolvedIds.clear();
    _resolvingQueueKeyTasks.clear();
    _prefetchingIds.clear();
    _prefetchedIds.clear();
    _failedResolveIds.clear();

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
    handler?.beginQueueReplacement(
      mediaItems,
      pendingItem: mediaItems[safeInitialIndex],
    );

    try {
      // ── Pre-resolve the initial track so playback starts instantly ──
      final initialPlayback = await _resolveInitialPlaybackSource(
        songs,
        preferredIndex: safeInitialIndex,
      );
      if (initialPlayback.index != safeInitialIndex) {
        handler?.beginQueueReplacement(
          mediaItems,
          pendingItem: mediaItems[initialPlayback.index],
        );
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

        if (i == initialPlayback.index && initialPlayback.streamUrl != null) {
          audioSources.add(
            _audioSourceForItem(item, streamUrl: initialPlayback.streamUrl),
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
        initialIndex: initialPlayback.index,
        initialPosition: initialPosition,
      );
      _debugLog(
        'loadQueue setAudioSources=${setSourcesWatch.elapsedMilliseconds}ms',
      );
      final handlerWatch = Stopwatch()..start();
      _isReplacingQueue = false;
      handler?.endQueueReplacement();
      if (handler == null) await _audioHandler.updateQueue(mediaItems);
      _debugLog('loadQueue updateQueue=${handlerWatch.elapsedMilliseconds}ms');
      _startPlayback();
      _prefetchUpcoming(initialPlayback.index);
      _debugLog('loadQueue total=${loadWatch.elapsedMilliseconds}ms');
      return initialPlayback.index;
    } catch (_) {
      _isReplacingQueue = false;
      handler?.endQueueReplacement();
      rethrow;
    }
  }

  Future<_InitialPlaybackSource> _resolveInitialPlaybackSource(
    List<Song> songs, {
    required int preferredIndex,
  }) async {
    final indices = <int>[
      preferredIndex,
      for (var index = preferredIndex + 1; index < songs.length; index++) index,
      for (var index = 0; index < preferredIndex; index++) index,
    ];

    Object? lastUnavailableError;
    for (final index in indices) {
      final song = songs[index];
      if (!song.isYoutube) return _InitialPlaybackSource(index: index);

      final youtubeId = song.youtubeId ?? song.id;
      final resolveWatch = Stopwatch()..start();
      try {
        final cachedPath = await _cacheService.cachedPathForVideo(youtubeId);
        if (cachedPath != null) {
          _resolvedIds.add(youtubeId);
          _debugLog(
            'loadQueue initialResolve id=$youtubeId cache_hit duration=${resolveWatch.elapsedMilliseconds}ms',
          );
          return _InitialPlaybackSource(index: index, streamUrl: cachedPath);
        }

        final streamUrl = await _ytStreamRepo.resolveStreamUrl(youtubeId);
        _resolvedIds.add(youtubeId);
        _debugLog(
          'loadQueue initialResolve id=$youtubeId network duration=${resolveWatch.elapsedMilliseconds}ms',
        );
        return _InitialPlaybackSource(index: index, streamUrl: streamUrl);
      } catch (e) {
        _debugLog(
          'loadQueue initialResolve id=$youtubeId fail duration=${resolveWatch.elapsedMilliseconds}ms error=$e',
        );
        if (!_isUnavailableStreamError(e)) rethrow;
        _failedResolveIds.add(youtubeId);
        lastUnavailableError = e;
      }
    }

    throw StateError(
      'No playable YouTube tracks were available. Last error: $lastUnavailableError',
    );
  }

  Future<void> skipToIndex(int index) async {
    final actualIndex = _actualIndexForDisplayedIndex(index);
    if (actualIndex == null) return;
    await _skipToActualIndex(actualIndex);
  }

  Future<void> _skipToActualIndex(int index) async {
    if (index < 0 || index >= _audioSources.length) return;
    final queueKey = _queueKeyForSource(_audioSources[index]);
    if (queueKey == null) return;
    final resolved = await resolveIndex(index, throwOnError: true);
    if (!resolved) {
      throw StateError('Could not resolve queue item at index $index.');
    }
    final currentIndex = _indexForQueueKey(queueKey);
    if (currentIndex == null) return;
    await _player.seek(Duration.zero, index: currentIndex);
    _startPlayback();
    _prefetchUpcoming(currentIndex);
  }

  Future<QueueMergeResult> playNext(Song song) {
    return _runQueueMutation(() async {
      if (_audioSources.isEmpty) {
        await _loadQueueLocked([song]);
        return const QueueMergeResult(added: 1, skippedDuplicates: 0);
      }

      final currentIndex = _player.currentIndex ?? -1;
      final insertIndex = (currentIndex + 1).clamp(0, _audioSources.length);
      return _insertSongLocked(song, insertIndex);
    });
  }

  Future<QueueMergeResult> addToQueue(Song song) {
    return _runQueueMutation(() async {
      if (_audioSources.isEmpty) {
        await _loadQueueLocked([song]);
        return const QueueMergeResult(added: 1, skippedDuplicates: 0);
      }

      return _insertSongLocked(song, _audioSources.length);
    });
  }

  Future<QueueMergeResult> appendDedupedToQueue(List<Song> songs) {
    return _runQueueMutation(() async {
      final existingIds = _currentQueueIdentities();
      final additions = <Song>[];
      var skipped = 0;
      final incomingIds = <String>{};

      for (final song in songs) {
        final identity = queueIdentityForSong(song);
        if (existingIds.contains(identity) || incomingIds.contains(identity)) {
          skipped += 1;
          continue;
        }
        incomingIds.add(identity);
        additions.add(song);
      }

      if (additions.isEmpty) {
        return QueueMergeResult(added: 0, skippedDuplicates: skipped);
      }

      if (_audioSources.isEmpty) {
        await _loadQueueLocked(additions);
      } else {
        final insertIndex = _audioSources.length;
        final timestamp = DateTime.now().microsecondsSinceEpoch;
        final items = <MediaItem>[];
        final sources = <AudioSource>[];
        for (var offset = 0; offset < additions.length; offset++) {
          final song = additions[offset];
          final item = _mediaItemForSong(
            song,
            queueKey: '$timestamp-${insertIndex + offset}-${song.id}',
          );
          items.add(item);
          sources.add(_audioSourceForItem(item));
        }

        await _player.insertAudioSources(insertIndex, sources);
        _audioSources.addAll(sources);
        final currentQueue = List<MediaItem>.from(_audioHandler.queue.value)
          ..addAll(items);
        await _audioHandler.updateQueue(currentQueue);
      }

      return QueueMergeResult(
        added: additions.length,
        skippedDuplicates: skipped,
      );
    });
  }

  Future<void> skipNext() async {
    final nextIndex = _player.nextIndex;
    if (nextIndex == null) return;
    await _skipToActualIndex(nextIndex);
  }

  Future<void> skipPrevious() async {
    final previousIndex = _player.previousIndex;
    if (previousIndex == null) return;
    await _skipToActualIndex(previousIndex);
  }

  Future<void> setShuffleEnabled(bool enabled) {
    return _runQueueMutation(() async {
      if (!enabled) {
        await _player.setShuffleModeEnabled(false);
        await _audioHandler.updateQueue(_displayedMediaItemsFromPlayer());
        return;
      }
      if (_audioSources.length <= 1) return;
      await _player.shuffle();
      await _player.setShuffleModeEnabled(true);
      await _audioHandler.updateQueue(_displayedMediaItemsFromPlayer());
      final currentIndex = _player.currentIndex;
      if (currentIndex != null) _prefetchUpcoming(currentIndex);
    });
  }

  Future<void> removeQueueItem(int index) {
    return _runQueueMutation(() async {
      final actualIndex = _actualIndexForDisplayedIndex(index);
      if (actualIndex == null || actualIndex >= _audioSources.length) return;
      await _player.removeAudioSourceAt(actualIndex);
      _audioSources.removeAt(actualIndex);
      await _audioHandler.updateQueue(_displayedMediaItemsFromPlayer());
    });
  }

  Future<void> moveQueueItem(int oldIndex, int newIndex) {
    return _runQueueMutation(() async {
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
    });
  }

  Future<QueueMergeResult> _insertSongLocked(Song song, int index) async {
    if (_currentQueueIdentities().contains(queueIdentityForSong(song))) {
      return const QueueMergeResult(added: 0, skippedDuplicates: 1);
    }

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
    return const QueueMergeResult(added: 1, skippedDuplicates: 0);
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

  Future<bool> _replaceSourceIfStillCurrent(
    String queueKey, {
    required UriAudioSource oldSource,
    required AudioSource newSource,
    int? expectedGeneration,
  }) {
    return _runQueueMutation(() async {
      if (!_isCurrentGeneration(expectedGeneration)) return false;
      final index = _indexForQueueKey(queueKey);
      if (index == null || !identical(_audioSources[index], oldSource)) {
        return false;
      }

      final isCurrent = _player.currentIndex == index;
      if (isCurrent) {
        final wasPlaying = _player.playing;
        final position = _player.position;
        final nextSources = [
          for (
            var sourceIndex = 0;
            sourceIndex < _audioSources.length;
            sourceIndex++
          )
            sourceIndex == index
                ? newSource
                : _cloneSource(_audioSources[sourceIndex]),
        ];
        _audioSources
          ..clear()
          ..addAll(nextSources);
        await _player.setAudioSources(
          nextSources,
          initialIndex: index,
          initialPosition: position,
        );
        await _audioHandler.updateQueue(_mediaItemsFromSources());
        if (wasPlaying) _startPlayback();
      } else {
        await _player.removeAudioSourceAt(index);
        _audioSources.removeAt(index);
        await _player.insertAudioSource(index, newSource);
        _audioSources.insert(index, newSource);
      }
      return true;
    });
  }

  Future<void> _resolveCurrentIfNeeded(int index) async {
    if (_isReplacingQueue) return;
    if (kIsWeb || index < 0 || index >= _audioSources.length) return;
    final source = _audioSources[index] as UriAudioSource;
    if (source.uri != _dummyUri) return;
    final queueKey = _queueKeyForSource(source);
    if (queueKey == null) return;

    final tag = source.tag as MediaItem;
    if (tag.extras?['source'] != SongSource.youtube.name) return;

    final shouldResume =
        _player.playing ||
        _player.processingState == ProcessingState.loading ||
        _player.processingState == ProcessingState.buffering;
    _debugLog('autoResolveCurrent index=$index');
    final resolved = await resolveIndex(index);
    final currentIndex = _indexForQueueKey(queueKey);
    if (!resolved ||
        currentIndex == null ||
        _player.currentIndex != currentIndex ||
        !shouldResume) {
      return;
    }

    await _player.seek(Duration.zero, index: currentIndex);
    _startPlayback();
    _prefetchUpcoming(currentIndex);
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
    if (_isReplacingQueue || kIsWeb || _audioSources.isEmpty) return;
    final generation = _queueGeneration;
    final candidates = <({int index, String queueKey, String videoId})>[];
    for (
      var index = currentIndex + 1;
      index < _audioSources.length && candidates.length < count;
      index++
    ) {
      final source = _audioSources[index] as UriAudioSource;
      if (source.uri != _dummyUri) continue;
      final tag = source.tag as MediaItem;
      if (tag.extras?['source'] != SongSource.youtube.name) continue;
      final videoId = tag.extras?['youtubeId'] as String?;
      if (videoId == null ||
          _resolvedIds.contains(videoId) ||
          _failedResolveIds.contains(videoId) ||
          _prefetchedIds.contains(videoId) ||
          _prefetchingIds.contains(videoId) ||
          _resolvingQueueKeyTasks.containsKey(
            _queueKeyForSource(source) ?? '',
          )) {
        continue;
      }
      final queueKey = _queueKeyForSource(source);
      if (queueKey == null) continue;
      candidates.add((index: index, queueKey: queueKey, videoId: videoId));
    }
    if (candidates.isEmpty) return;

    final ids = candidates.map((candidate) => candidate.videoId).toList();
    _prefetchingIds.addAll(ids);
    _debugLog('prefetchUpcoming current=$currentIndex ids=${ids.length}');
    unawaited(
      Future.wait(
            candidates.map((candidate) async {
              final resolved = await _resolveQueueKey(
                candidate.queueKey,
                initialIndex: candidate.index,
                throwOnError: false,
                expectedGeneration: generation,
              );
              return (videoId: candidate.videoId, resolved: resolved);
            }),
          )
          .then((results) {
            if (!_isCurrentGeneration(generation)) return;
            for (final result in results) {
              if (result.resolved) _prefetchedIds.add(result.videoId);
            }
          })
          .whenComplete(() {
            _prefetchingIds.removeAll(ids);
          }),
    );
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[AudioQueueManager] $message');
  }

  Future<T> _runQueueMutation<T>(Future<T> Function() mutation) {
    final completer = Completer<T>();
    final previous = _mutationTail;
    _mutationTail = previous.catchError((_) {}).then((_) async {
      try {
        completer.complete(await mutation());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<void> _disableBuiltInShuffleLocked() async {
    if (_player.shuffleModeEnabled) {
      await _player.setShuffleModeEnabled(false);
    }
  }

  Future<void> _clearCurrentQueueLocked(AudioServiceHandler? handler) async {
    _queueGeneration += 1;
    _isReplacingQueue = true;
    await _player.stop();
    await _player.clearAudioSources();
    _audioSources.clear();
    _resolvedIds.clear();
    _resolvingQueueKeyTasks.clear();
    _prefetchingIds.clear();
    _prefetchedIds.clear();
    _failedResolveIds.clear();
    if (handler == null) await _audioHandler.updateQueue(const []);
  }

  bool _isCurrentGeneration(int? generation) {
    return generation == null || generation == _queueGeneration;
  }

  bool _isUnavailableStreamError(Object error) {
    return error is ApiException && error.statusCode == 404;
  }

  String? _queueKeyForSource(AudioSource source) {
    if (source is! UriAudioSource) return null;
    final tag = source.tag;
    if (tag is! MediaItem) return null;
    return tag.extras?['queueKey'] as String?;
  }

  int? _indexForQueueKey(String queueKey) {
    for (var index = 0; index < _audioSources.length; index++) {
      if (_queueKeyForSource(_audioSources[index]) == queueKey) return index;
    }
    return null;
  }

  Set<String> _currentQueueIdentities() {
    return _audioHandler.queue.value.map(_queueIdentityForItem).toSet();
  }

  String _queueIdentityForItem(MediaItem item) {
    final source = item.extras?['source'];
    if (source == SongSource.youtube.name) {
      return 'youtube:${item.extras?['youtubeId'] as String? ?? item.id}';
    }
    return 'local:${item.extras?['localPath'] as String? ?? item.id}';
  }

  List<MediaItem> _mediaItemsFromSources() {
    return _audioSources
        .map((source) => (source as UriAudioSource).tag)
        .whereType<MediaItem>()
        .toList();
  }

  List<MediaItem> _displayedMediaItemsFromPlayer() {
    final sequence = _player.sequenceState.effectiveSequence;
    if (sequence.isEmpty) return _mediaItemsFromSources();
    return sequence.map((source) => source.tag).whereType<MediaItem>().toList();
  }

  int? _actualIndexForDisplayedIndex(int displayedIndex) {
    if (displayedIndex < 0 || displayedIndex >= _audioSources.length) {
      return null;
    }
    if (!_player.shuffleModeEnabled) return displayedIndex;
    final effectiveIndices = _player.effectiveIndices;
    if (displayedIndex >= effectiveIndices.length) return null;
    return effectiveIndices[displayedIndex];
  }

  AudioSource _cloneSource(AudioSource source) {
    if (source is UriAudioSource) {
      return AudioSource.uri(
        source.uri,
        headers: source.headers,
        tag: source.tag,
      );
    }
    return source;
  }
}
