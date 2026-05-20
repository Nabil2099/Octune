import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/song.dart';
import '../data/repositories/history_repository.dart';
import '../data/repositories/mixtape_feedback_repository.dart';
import '../features/audio/application/octune_queue_controller.dart';
import '../features/audio/domain/entities/octune_queue_state.dart';
import '../features/audio/domain/enums/repeat_mode.dart';
import '../features/audio/infrastructure/octune_audio_service_handler.dart';
import '../services/audio/audio_queue_manager.dart';
import 'audio_provider.dart';
import 'smart_downloads_provider.dart';

part 'now_playing_provider.g.dart';

class NowPlayingState {
  final Song? song;
  final Duration position;
  final Duration total;
  final bool isPlaying;
  final bool isShuffled;
  final PlayerRepeatMode repeat;
  final bool isLoadingStream;
  final String? playbackError;
  final PlaybackOrigin origin;
  final DateTime? songStartedAt;

  static const _unchanged = Object();

  NowPlayingState({
    this.song,
    this.position = Duration.zero,
    this.total = Duration.zero,
    this.isPlaying = false,
    this.isShuffled = false,
    this.repeat = PlayerRepeatMode.off,
    this.isLoadingStream = false,
    this.playbackError,
    this.origin = PlaybackOrigin.normal,
    this.songStartedAt,
  });

  NowPlayingState copyWith({
    Song? song,
    Duration? position,
    Duration? total,
    bool? isPlaying,
    bool? isShuffled,
    PlayerRepeatMode? repeat,
    bool? isLoadingStream,
    Object? playbackError = _unchanged,
    PlaybackOrigin? origin,
    Object? songStartedAt = _unchanged,
  }) {
    return NowPlayingState(
      song: song ?? this.song,
      position: position ?? this.position,
      total: total ?? this.total,
      isPlaying: isPlaying ?? this.isPlaying,
      isShuffled: isShuffled ?? this.isShuffled,
      repeat: repeat ?? this.repeat,
      isLoadingStream: isLoadingStream ?? this.isLoadingStream,
      origin: origin ?? this.origin,
      songStartedAt:
          identical(songStartedAt, _unchanged)
              ? this.songStartedAt
              : songStartedAt as DateTime?,
      playbackError:
          identical(playbackError, _unchanged)
              ? this.playbackError
              : playbackError as String?,
    );
  }
}

enum PlayerRepeatMode { off, one, all }

enum PlaybackOrigin { normal, mixtape }

@Riverpod(keepAlive: true)
class NowPlayingNotifier extends _$NowPlayingNotifier {
  PlaybackOrigin _origin = PlaybackOrigin.normal;
  DateTime? _songStartedAt;
  String? _lastRecordedEarlyExitToken;
  DateTime? _lastProgressSavedAt;

  Song? _currentSong;
  Duration _currentPosition = Duration.zero;
  Duration _currentTotal = Duration.zero;

  void _updateState(NowPlayingState newState) {
    state = newState;
    _currentSong = newState.song;
    _currentPosition = newState.position;
    _currentTotal = newState.total;
  }

  @override
  NowPlayingState build() {
    ref.listen(octuneQueueControllerProvider, _onQueueChanged);
    ref.onDispose(() {
      unawaited(_saveCurrentProgress());
    });
    final initialState = _fromQueueState(
      ref.read(octuneQueueControllerProvider),
    );
    _currentSong = initialState.song;
    _currentPosition = initialState.position;
    _currentTotal = initialState.total;
    return initialState;
  }

  Future<void> playSong(
    Song song,
    List<Song> queueSongs, {
    PlaybackOrigin origin = PlaybackOrigin.normal,
    Duration initialPosition = Duration.zero,
  }) async {
    final watch = Stopwatch()..start();
    _debugLog(
      'playSong start id=${song.id} title="${song.title}" queue=${queueSongs.length}',
    );
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded(
      nextSongIdentity: queueIdentityForSong(song),
    );
    _origin = origin;
    _songStartedAt = DateTime.now();
    try {
      final selectedIdentity = queueIdentityForSong(song);
      final index = queueSongs.indexWhere(
        (s) => queueIdentityForSong(s) == selectedIdentity,
      );
      await ref
          .read(octuneQueueControllerProvider.notifier)
          .setSongQueue(
            queueSongs,
            startIndex: index == -1 ? 0 : index,
            initialPosition: initialPosition,
          );
      final playedSong =
          ref.read(octuneQueueControllerProvider).currentTrack?.toSong() ??
          song;
      await ref.read(historyRepositoryProvider).recordPlay(playedSong);
      unawaited(
        ref
            .read(smartDownloadsProvider.notifier)
            .cacheRecentlyPlayedIfNeeded(playedSong),
      );
      _debugLog(
        'playSong done id=${playedSong.id} duration=${watch.elapsedMilliseconds}ms',
      );
    } catch (error) {
      _debugLog(
        'playSong fail id=${song.id} duration=${watch.elapsedMilliseconds}ms error=$error',
      );
      await ref.read(octuneQueueControllerProvider.notifier).stop();
    }
  }

  Future<void> togglePlayPause() async {
    final queue = ref.read(octuneQueueControllerProvider);
    if (queue.isLoading) return;
    try {
      if (queue.isPlaying) {
        await _saveCurrentProgress();
        await ref.read(octuneQueueControllerProvider.notifier).pause();
      } else {
        await ref.read(octuneQueueControllerProvider.notifier).play();
      }
    } catch (_) {
      _showPlaybackError('Could not update playback.');
    }
  }

  Future<void> seek(Duration position) {
    return ref.read(octuneQueueControllerProvider.notifier).seek(position);
  }

  Future<void> seekAndPlay(Duration position) {
    return ref
        .read(octuneQueueControllerProvider.notifier)
        .seekAndPlay(position);
  }

  Future<void> replayCurrent() {
    return ref.read(octuneQueueControllerProvider.notifier).replayCurrent();
  }

  Future<void> skipNext() async {
    if (state.isLoadingStream) return;
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded();
    try {
      await ref.read(octuneQueueControllerProvider.notifier).next();
    } catch (_) {
      _showPlaybackError('Could not play the next track.');
    }
  }

  Future<void> skipPrevious() async {
    if (state.isLoadingStream) return;
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded();
    try {
      await ref.read(octuneQueueControllerProvider.notifier).previous();
    } catch (_) {
      _showPlaybackError('Could not play the previous track.');
    }
  }

  Future<void> skipToQueueIndex(
    int index, {
    required String nextSongId,
    required bool isYoutube,
  }) async {
    if (state.isLoadingStream) return;
    if (state.song?.id == nextSongId) return;
    await _saveCurrentProgress();
    final nextSongIdentity =
        isYoutube ? 'youtube:$nextSongId' : 'local:$nextSongId';
    await _recordMixtapeEarlyExitIfNeeded(nextSongIdentity: nextSongIdentity);
    try {
      await ref.read(octuneQueueControllerProvider.notifier).skipToIndex(index);
    } catch (_) {
      _showPlaybackError('Could not play this queued track.');
    }
  }

  Future<void> toggleShuffle() {
    return ref.read(octuneQueueControllerProvider.notifier).toggleShuffle();
  }

  Future<void> cycleRepeat() async {
    final current = ref.read(octuneQueueControllerProvider).repeatMode;
    final next = switch (current) {
      OctuneRepeatMode.off => OctuneRepeatMode.one,
      OctuneRepeatMode.one => OctuneRepeatMode.all,
      OctuneRepeatMode.all => OctuneRepeatMode.off,
    };
    await ref.read(octuneQueueControllerProvider.notifier).setRepeatMode(next);
  }

  void _onQueueChanged(OctuneQueueState? previous, OctuneQueueState next) {
    _updateState(_fromQueueState(next));
    unawaited(_syncAudioService(next));
    final previousId = previous?.currentTrack?.id;
    final nextTrack = next.currentTrack;
    if (nextTrack == null || nextTrack.id == previousId) return;

    _songStartedAt = DateTime.now();
    final song = nextTrack.toSong();
    unawaited(
      ref
          .read(smartDownloadsProvider.notifier)
          .cacheRecentlyPlayedIfNeeded(song),
    );
  }

  Future<void> _syncAudioService(OctuneQueueState queueState) async {
    final handler = await ref.read(audioHandlerProvider.future);
    if (handler is OctuneAudioServiceHandler) {
      handler.sync(queueState);
    }
  }

  NowPlayingState _fromQueueState(OctuneQueueState queue) {
    return NowPlayingState(
      song: queue.currentTrack?.toSong(),
      position: queue.position,
      total:
          queue.duration ??
          queue.currentTrack?.duration ??
          queue.currentTrack?.toSong().duration ??
          Duration.zero,
      isPlaying: queue.isPlaying,
      isShuffled: queue.shuffleEnabled,
      repeat: _repeatModeFromQueue(queue.repeatMode),
      isLoadingStream: queue.isLoading,
      playbackError: queue.error == null ? null : 'Could not play this track.',
      origin: _origin,
      songStartedAt: _songStartedAt,
    );
  }

  PlayerRepeatMode _repeatModeFromQueue(OctuneRepeatMode mode) {
    return switch (mode) {
      OctuneRepeatMode.off => PlayerRepeatMode.off,
      OctuneRepeatMode.one => PlayerRepeatMode.one,
      OctuneRepeatMode.all => PlayerRepeatMode.all,
    };
  }

  void _showPlaybackError(String message) {
    _updateState(
      state.copyWith(playbackError: message, isLoadingStream: false),
    );
    Future.delayed(const Duration(seconds: 4), () {
      _updateState(state.copyWith(playbackError: null));
    });
  }

  Future<void> _recordMixtapeEarlyExitIfNeeded({
    String? nextSongIdentity,
  }) async {
    final current = state.song;
    if (current == null || !current.isYoutube) return;
    if (state.origin != PlaybackOrigin.mixtape) return;
    if (nextSongIdentity != null &&
        nextSongIdentity == queueIdentityForSong(current)) {
      return;
    }

    final startedAt = state.songStartedAt;
    final token = '${current.id}:${startedAt?.millisecondsSinceEpoch ?? 0}';
    if (_lastRecordedEarlyExitToken == token) return;

    final total = state.total > Duration.zero ? state.total : current.duration;
    final percentThreshold =
        total > Duration.zero
            ? Duration(milliseconds: (total.inMilliseconds * 0.35).round())
            : const Duration(seconds: 30);
    final threshold =
        percentThreshold < const Duration(seconds: 30)
            ? percentThreshold
            : const Duration(seconds: 30);

    if (state.position <= Duration.zero || state.position >= threshold) return;

    _lastRecordedEarlyExitToken = token;
    await ref.read(mixtapeFeedbackRepositoryProvider).recordSkip(current);
  }

  Future<void> _saveCurrentProgress() async {
    final song = _currentSong;
    if (song == null || _currentPosition <= Duration.zero) return;
    final now = DateTime.now();
    if (_lastProgressSavedAt != null &&
        now.difference(_lastProgressSavedAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastProgressSavedAt = now;
    final total = _currentTotal > Duration.zero ? _currentTotal : song.duration;
    await ref
        .read(historyRepositoryProvider)
        .savePosition(song, _currentPosition, total);
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[NowPlaying] $message');
  }
}
