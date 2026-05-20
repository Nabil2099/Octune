import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/models/song.dart';
import '../../../../providers/tidal_shift_settings_provider.dart';
import '../../../../providers/youtube_provider.dart';
import '../../../../services/cache/youtube_cache_service.dart';
import '../infrastructure/just_audio_engine.dart';
import '../domain/entities/octune_queue_state.dart';
import '../domain/entities/octune_track.dart';
import '../domain/enums/repeat_mode.dart';
import 'octune_queue_ordering.dart';
import 'queue_merge_result.dart';

final mediaKitAudioEngineProvider = Provider<JustAudioEngine>((ref) {
  final engine = JustAudioEngine();
  ref.onDispose(() {
    unawaited(engine.dispose());
  });
  return engine;
});

final octuneQueueControllerProvider =
    NotifierProvider<OctuneQueueController, OctuneQueueState>(
      OctuneQueueController.new,
    );

class OctuneQueueController extends Notifier<OctuneQueueState> {
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void> _mutationTail = Future<void>.value();
  Future<void>? _sessionReady;
  int _generation = 0;

  @override
  OctuneQueueState build() {
    final engine = ref.watch(mediaKitAudioEngineProvider);
    _sessionReady ??= _configureAudioSession();
    unawaited(ref.read(tidalShiftSettingsProvider.future));

    _subscriptions.add(
      engine.positionStream.listen((position) {
        state = state.copyWith(position: position);
      }),
    );
    _subscriptions.add(
      engine.bufferedPositionStream.listen((position) {
        state = state.copyWith(bufferedPosition: position);
      }),
    );
    _subscriptions.add(
      engine.durationStream.listen((duration) {
        final trackDuration = state.currentTrack?.duration;
        state = state.copyWith(
          duration: duration > Duration.zero ? duration : trackDuration,
        );
      }),
    );
    _subscriptions.add(
      engine.playingStream.listen((playing) {
        state = state.copyWith(isPlaying: playing);
      }),
    );
    _subscriptions.add(
      engine.completedStream.listen((completed) {
        if (completed) unawaited(next(fromCompletion: true));
      }),
    );
    _subscriptions.add(
      engine.errorStream.listen((error) {
        if (error.isNotEmpty) {
          state = state.copyWith(error: error, isLoading: false);
        }
      }),
    );

    ref.onDispose(() async {
      for (final subscription in _subscriptions) {
        await subscription.cancel();
      }
      _subscriptions.clear();
    });

    return const OctuneQueueState();
  }

  int get currentIndex => state.currentIndex;

  Future<void> setQueue(
    List<OctuneTrack> tracks, {
    int startIndex = 0,
    Duration initialPosition = Duration.zero,
  }) {
    return _runMutation(() async {
      _generation++;
      final safeIndex =
          tracks.isEmpty ? -1 : startIndex.clamp(0, tracks.length - 1);
      state = OctuneQueueState(
        originalQueue: List.unmodifiable(tracks),
        playQueue: List.unmodifiable(tracks),
        currentIndex: safeIndex,
        position: initialPosition,
        duration: safeIndex == -1 ? null : tracks[safeIndex].duration,
        isLoading: safeIndex != -1,
      );
      if (safeIndex == -1) {
        await ref.read(mediaKitAudioEngineProvider).stop();
        return;
      }
      await _openCurrent(
        initialPosition: initialPosition,
        generation: _generation,
      );
    });
  }

  Future<void> setSongQueue(
    List<Song> songs, {
    int startIndex = 0,
    Duration initialPosition = Duration.zero,
  }) {
    return setQueue(
      songs.map(OctuneTrack.fromSong).toList(),
      startIndex: startIndex,
      initialPosition: initialPosition,
    );
  }

  Future<void> playTrack(OctuneTrack track) {
    final existing = state.playQueue.indexWhere((item) => item.id == track.id);
    if (existing == -1) return setQueue([track]);
    return playAt(existing);
  }

  Future<void> playAt(int index) {
    return _runMutation(() async {
      if (index < 0 || index >= state.playQueue.length) return;
      if (index == state.currentIndex &&
          state.currentTrack?.hasPlayableUrl == true) {
        await play();
        return;
      }
      _generation++;
      final track = state.playQueue[index];
      state = state.copyWith(
        currentIndex: index,
        position: Duration.zero,
        duration: track.duration,
        isLoading: true,
        error: null,
      );
      await _openCurrent(generation: _generation);
    });
  }

  Future<void> play() async {
    if (state.currentTrack == null) return;
    try {
      await ref.read(mediaKitAudioEngineProvider).play();
    } catch (error) {
      state = state.copyWith(error: '$error', isLoading: false);
    }
  }

  Future<void> pause() async {
    await ref.read(mediaKitAudioEngineProvider).pause();
  }

  Future<void> stop() async {
    await ref.read(mediaKitAudioEngineProvider).stop();
    state = state.copyWith(isPlaying: false, isLoading: false);
  }

  Future<void> seek(Duration position) async {
    await ref.read(mediaKitAudioEngineProvider).seek(position);
    state = state.copyWith(position: position);
  }

  Future<void> seekAndPlay(Duration position) async {
    await seek(position);
    await play();
  }

  Future<void> replayCurrent() async {
    await seek(Duration.zero);
    await play();
  }

  Future<void> next({bool fromCompletion = false}) {
    return _runMutation(() async {
      if (state.playQueue.isEmpty || state.currentIndex == -1) return;
      if (state.repeatMode == OctuneRepeatMode.one && fromCompletion) {
        state = state.copyWith(position: Duration.zero, isLoading: true);
        await _openCurrent(generation: ++_generation);
        return;
      }

      final nextIndex = state.currentIndex + 1;
      if (nextIndex < state.playQueue.length) {
        await _playAtLocked(nextIndex);
        return;
      }

      if (state.repeatMode == OctuneRepeatMode.all) {
        await _playAtLocked(0);
        return;
      }

      await ref.read(mediaKitAudioEngineProvider).pause();
      state = state.copyWith(isPlaying: false, isLoading: false);
    });
  }

  Future<void> previous() {
    return _runMutation(() async {
      if (state.playQueue.isEmpty || state.currentIndex == -1) return;
      if (state.position > const Duration(seconds: 3)) {
        await seek(Duration.zero);
        return;
      }

      final previousIndex = state.currentIndex - 1;
      if (previousIndex >= 0) {
        await _playAtLocked(previousIndex);
        return;
      }

      if (state.repeatMode == OctuneRepeatMode.all) {
        await _playAtLocked(state.playQueue.length - 1);
        return;
      }

      await replayCurrent();
    });
  }

  Future<void> toggleShuffle() async {
    if (state.shuffleEnabled) {
      await disableShuffle();
    } else {
      await enableShuffle();
    }
  }

  Future<void> enableShuffle() {
    return _runMutation(() async {
      final currentTrack = state.currentTrack;
      if (currentTrack == null || state.shuffleEnabled) return;

      state = state.copyWith(
        playQueue: List.unmodifiable(
          shuffledWithCurrentFirst(state.playQueue, currentTrack),
        ),
        currentIndex: 0,
        shuffleEnabled: true,
      );
    });
  }

  Future<void> disableShuffle() {
    return _runMutation(() async {
      final currentTrack = state.currentTrack;
      if (currentTrack == null || !state.shuffleEnabled) return;

      final restored = List<OctuneTrack>.from(state.originalQueue);
      final restoredIndex = indexOfTrackIdentity(
        restored,
        currentTrack.queueIdentity,
      );
      state = state.copyWith(
        playQueue: List.unmodifiable(restored),
        currentIndex: restoredIndex < 0 ? 0 : restoredIndex,
        shuffleEnabled: false,
      );
    });
  }

  Future<void> reorder(int oldIndex, int newIndex) {
    return _runMutation(() async {
      final currentTrack = state.currentTrack;
      if (currentTrack == null) return;
      final result = reorderPreservingCurrent(
        queue: state.playQueue,
        oldIndex: oldIndex,
        newIndex: newIndex,
        currentIdentity: currentTrack.queueIdentity,
      );
      if (result.currentIndex == -1) return;
      state = state.copyWith(
        playQueue: List.unmodifiable(result.queue),
        originalQueue:
            state.shuffleEnabled
                ? state.originalQueue
                : List.unmodifiable(result.queue),
        currentIndex: result.currentIndex,
      );
    });
  }

  Future<void> setRepeatMode(OctuneRepeatMode mode) async {
    state = state.copyWith(repeatMode: mode);
  }

  Future<void> clearQueue() {
    return _runMutation(() async {
      _generation++;
      await ref.read(mediaKitAudioEngineProvider).stop();
      state = const OctuneQueueState();
    });
  }

  Future<QueueMergeResult> playNext(Song song) {
    return _insertSong(song, state.currentIndex + 1);
  }

  Future<QueueMergeResult> addToQueue(Song song) {
    return appendDedupedToQueue([song]);
  }

  Future<QueueMergeResult> appendDedupedToQueue(List<Song> songs) {
    return _runMutation(() async {
      final existing =
          state.playQueue.map((track) => track.queueIdentity).toSet();
      final added = <OctuneTrack>[];
      var skipped = 0;
      for (final song in songs) {
        final track = OctuneTrack.fromSong(song);
        if (existing.contains(track.queueIdentity)) {
          skipped++;
          continue;
        }
        existing.add(track.queueIdentity);
        added.add(track);
      }
      if (added.isEmpty) {
        return QueueMergeResult(added: 0, skippedDuplicates: skipped);
      }
      final nextPlayQueue = List<OctuneTrack>.from(state.playQueue)
        ..addAll(added);
      final nextOriginal = List<OctuneTrack>.from(state.originalQueue)
        ..addAll(added);
      final currentIdentity = state.currentTrack?.queueIdentity;
      final currentIndex =
          currentIdentity == null
              ? -1
              : indexOfTrackIdentity(nextPlayQueue, currentIdentity);
      state = state.copyWith(
        playQueue: List.unmodifiable(nextPlayQueue),
        originalQueue: List.unmodifiable(nextOriginal),
        currentIndex: currentIndex,
      );
      return QueueMergeResult(added: added.length, skippedDuplicates: skipped);
    });
  }

  Future<void> removeQueueItem(int index) {
    return _runMutation(() async {
      if (index < 0 || index >= state.playQueue.length) return;
      final removingCurrent = index == state.currentIndex;
      final removed = state.playQueue[index];
      final updated = List<OctuneTrack>.from(state.playQueue)..removeAt(index);
      final updatedOriginal =
          state.originalQueue
              .where((track) => track.queueIdentity != removed.queueIdentity)
              .toList();

      if (updated.isEmpty) {
        _generation++;
        await ref.read(mediaKitAudioEngineProvider).stop();
        state = const OctuneQueueState();
        return;
      }

      if (!removingCurrent) {
        final currentIdentity = state.currentTrack?.queueIdentity;
        state = state.copyWith(
          playQueue: List.unmodifiable(updated),
          originalQueue: List.unmodifiable(updatedOriginal),
          currentIndex:
              currentIdentity == null
                  ? -1
                  : indexOfTrackIdentity(updated, currentIdentity),
        );
        return;
      }

      final nextIndex = index.clamp(0, updated.length - 1);
      state = state.copyWith(
        playQueue: List.unmodifiable(updated),
        originalQueue: List.unmodifiable(updatedOriginal),
        currentIndex: nextIndex,
        position: Duration.zero,
        duration: updated[nextIndex].duration,
        isLoading: true,
      );
      await _openCurrent(generation: ++_generation);
    });
  }

  Future<void> moveQueueItem(int oldIndex, int newIndex) =>
      reorder(oldIndex, newIndex);

  Future<void> skipToIndex(int index) => playAt(index);

  Future<void> setSpeed(double value) {
    return ref.read(mediaKitAudioEngineProvider).setRate(value);
  }

  Future<void> setPitch(double value) {
    return ref.read(mediaKitAudioEngineProvider).setPitch(value);
  }

  Future<void> setAudioFilter(String filter) {
    return ref.read(mediaKitAudioEngineProvider).setAudioFilter(filter);
  }

  Future<QueueMergeResult> _insertSong(Song song, int index) {
    return _runMutation(() async {
      final track = OctuneTrack.fromSong(song);
      if (state.playQueue.any(
        (item) => item.queueIdentity == track.queueIdentity,
      )) {
        return const QueueMergeResult(added: 0, skippedDuplicates: 1);
      }
      if (state.playQueue.isEmpty) {
        state = OctuneQueueState(
          originalQueue: [track],
          playQueue: [track],
          currentIndex: 0,
          isLoading: true,
        );
        await _openCurrent(generation: ++_generation);
        return const QueueMergeResult(added: 1, skippedDuplicates: 0);
      }

      final safeIndex = index.clamp(0, state.playQueue.length);
      final currentIdentity = state.currentTrack?.queueIdentity;
      final updated = List<OctuneTrack>.from(state.playQueue)
        ..insert(safeIndex, track);
      final updatedOriginal = List<OctuneTrack>.from(state.originalQueue)
        ..add(track);
      state = state.copyWith(
        playQueue: List.unmodifiable(updated),
        originalQueue: List.unmodifiable(updatedOriginal),
        currentIndex:
            currentIdentity == null
                ? state.currentIndex
                : indexOfTrackIdentity(updated, currentIdentity),
      );
      return const QueueMergeResult(added: 1, skippedDuplicates: 0);
    });
  }

  Future<void> _playAtLocked(int index) async {
    _generation++;
    final track = state.playQueue[index];
    state = state.copyWith(
      currentIndex: index,
      position: Duration.zero,
      duration: track.duration,
      isLoading: true,
      error: null,
    );
    await _openCurrent(generation: _generation);
  }

  Future<void> _openCurrent({
    Duration initialPosition = Duration.zero,
    required int generation,
  }) async {
    await _sessionReady;
    final current = state.currentTrack;
    if (current == null) return;

    try {
      final fadeSeconds = ref
          .read(tidalShiftSettingsProvider)
          .maybeWhen(
            data: (seconds) => seconds,
            orElse: () => defaultTidalShiftSeconds,
          );
      final fadeDuration = Duration(milliseconds: (fadeSeconds * 1000) ~/ 2);

      if (fadeDuration > Duration.zero) {
        await _runTidalShiftFade(1.0, 0.0, fadeDuration);
      }

      final resolved = await _resolvePlayable(current);
      if (generation != _generation) return;
      _replaceCurrentTrack(resolved);
      await ref
          .read(mediaKitAudioEngineProvider)
          .openTrack(resolved, initialPosition: initialPosition);
      if (generation != _generation) return;
      state = state.copyWith(
        isLoading: false,
        isPlaying: true,
        duration:
            resolved.duration > Duration.zero
                ? resolved.duration
                : state.duration,
        error: null,
      );

      if (fadeDuration > Duration.zero) {
        await _runTidalShiftFade(0.0, 1.0, fadeDuration);
      } else {
        await ref.read(mediaKitAudioEngineProvider).setVolume(1.0);
      }

      _prefetchUpcoming();
    } catch (error) {
      if (generation != _generation) return;
      _debugLog('openCurrent fail id=${current.id} error=$error');
      state = state.copyWith(
        error: '$error',
        isLoading: false,
        isPlaying: false,
      );
      await ref.read(mediaKitAudioEngineProvider).setVolume(1.0);
      rethrow;
    }
  }

  Future<void> _runTidalShiftFade(
    double start,
    double end,
    Duration duration,
  ) async {
    final engine = ref.read(mediaKitAudioEngineProvider);
    final steps = 15;
    final stepDuration = duration ~/ steps;
    for (int i = 0; i <= steps; i++) {
      final vol = start + (end - start) * (i / steps);
      await engine.setVolume(vol);
      await Future<void>.delayed(stepDuration);
    }
  }

  Future<OctuneTrack> _resolvePlayable(OctuneTrack track) async {
    if (track.isLocal) {
      final path = track.localPath;
      if (track.hasPlayableUrl) return track;
      if (path == null || path.isEmpty) {
        throw StateError('Local track "${track.title}" has no file path.');
      }
      return track.copyWith(audioUrl: Uri.file(path).toString());
    }

    final videoId = track.youtubeId ?? track.id;
    if (track.cachedAudioPath != null && track.cachedAudioPath!.isNotEmpty) {
      return track.copyWith(
        audioUrl: Uri.file(track.cachedAudioPath!).toString(),
        httpHeaders: const {},
      );
    }

    final cache = await ref.read(youtubeCacheServiceProvider.future);
    final cachedPath = await cache.cachedPathForVideo(videoId);
    if (cachedPath != null) {
      return track.copyWith(
        audioUrl: Uri.file(cachedPath).toString(),
        cachedAudioPath: cachedPath,
        cacheStatus: SongCacheStatus.cached,
        httpHeaders: const {},
      );
    }

    final url = await ref.read(ytStreamRepoProvider).resolveStreamUrl(videoId);
    return track.copyWith(audioUrl: url);
  }

  void _replaceCurrentTrack(OctuneTrack resolved) {
    final index = state.currentIndex;
    if (index < 0 || index >= state.playQueue.length) return;
    final playQueue = List<OctuneTrack>.from(state.playQueue);
    playQueue[index] = resolved;
    final originalQueue = List<OctuneTrack>.from(state.originalQueue);
    final originalIndex = indexOfTrackIdentity(
      originalQueue,
      resolved.queueIdentity,
    );
    if (originalIndex != -1) originalQueue[originalIndex] = resolved;
    state = state.copyWith(
      playQueue: List.unmodifiable(playQueue),
      originalQueue: List.unmodifiable(originalQueue),
    );
  }

  void _prefetchUpcoming() {
    final start = state.currentIndex + 1;
    if (start <= 0 || start >= state.playQueue.length) return;
    final ids =
        state.playQueue
            .skip(start)
            .where((track) => track.isYoutube)
            .map((track) => track.youtubeId ?? track.id)
            .take(2)
            .toList();
    if (ids.isNotEmpty) {
      unawaited(ref.read(ytStreamRepoProvider).prefetchStreamUrls(ids));
    }
  }

  Future<void> _configureAudioSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  Future<T> _runMutation<T>(Future<T> Function() mutation) {
    final completer = Completer<T>();
    _mutationTail = _mutationTail
        .catchError((_) {})
        .then((_) => mutation())
        .then(completer.complete)
        .catchError(completer.completeError);
    return completer.future;
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[OctuneQueue] $message');
  }
}
