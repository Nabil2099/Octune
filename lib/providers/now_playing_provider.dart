import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/repositories/mixtape_feedback_repository.dart';
import '../data/repositories/history_repository.dart';
import '../data/models/song.dart';
import 'audio_provider.dart';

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
  bool _bound = false;
  String? _lastRecordedEarlyExitToken;
  DateTime? _lastProgressSavedAt;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  @override
  NowPlayingState build() {
    if (!_bound) {
      _bindPlayerStreams();
      _bound = true;
    }

    ref.onDispose(() async {
      await _saveCurrentProgress();
      for (final s in _subscriptions) {
        await s.cancel();
      }
      _subscriptions.clear();
      _bound = false;
    });

    return NowPlayingState();
  }

  void _bindPlayerStreams() {
    final player = ref.read(audioPlayerProvider);

    _subscriptions.add(
      player.positionStream.listen((pos) {
        state = state.copyWith(position: pos);
        final now = DateTime.now();
        if (state.isPlaying &&
            (_lastProgressSavedAt == null ||
                now.difference(_lastProgressSavedAt!) >=
                    const Duration(seconds: 10))) {
          _lastProgressSavedAt = now;
          unawaited(_saveCurrentProgress());
        }
      }),
    );

    _subscriptions.add(
      player.playingStream.listen((playing) {
        state = state.copyWith(isPlaying: playing);
      }),
    );

    _subscriptions.add(
      player.shuffleModeEnabledStream.listen((shuffled) {
        state = state.copyWith(isShuffled: shuffled);
      }),
    );

    _subscriptions.add(
      player.loopModeStream.listen((mode) {
        final rm = switch (mode) {
          LoopMode.off => PlayerRepeatMode.off,
          LoopMode.one => PlayerRepeatMode.one,
          LoopMode.all => PlayerRepeatMode.all,
        };
        state = state.copyWith(repeat: rm);
      }),
    );

    _subscriptions.add(
      player.playbackEventStream.listen(
        (event) {},
        onError: (Object e, StackTrace stackTrace) {
          _showPlaybackError('Playback error: $e');
        },
      ),
    );

    ref.watch(audioHandlerProvider.future).then((handler) {
      _subscriptions.add(
        handler.mediaItem.listen((item) {
          if (item == null) return;
          final sourceStr = item.extras?['source'];
          final source =
              sourceStr == 'youtube' ? SongSource.youtube : SongSource.local;

          // Only use artUri as fallback if it's a network URL (not file://)
          final rawThumbnail = item.extras?['thumbnailUrl'] as String?;
          final artUriFallback = item.artUri;
          final thumbnailUrl =
              rawThumbnail ??
              (artUriFallback != null &&
                      artUriFallback.scheme.startsWith('http')
                  ? artUriFallback.toString()
                  : null);

          final song = Song(
            id: item.id,
            title: item.title,
            artist: item.artist ?? 'Unknown',
            album: item.album ?? 'Unknown',
            duration: item.duration ?? Duration.zero,
            source: source,
            localPath: item.extras?['localPath'],
            youtubeId: item.extras?['youtubeId'],
            thumbnailUrl: thumbnailUrl,
          );

          final isNewSong = state.song?.id != song.id;
          if (isNewSong) {
            unawaited(_recordMixtapeEarlyExitIfNeeded(nextSongId: song.id));
          }

          state = state.copyWith(
            song: song,
            total: item.duration ?? Duration.zero,
            songStartedAt: isNewSong ? DateTime.now() : state.songStartedAt,
          );
        }),
      );
    });
  }

  Future<void> playSong(
    Song song,
    List<Song> queueSongs, {
    PlaybackOrigin origin = PlaybackOrigin.normal,
    Duration initialPosition = Duration.zero,
  }) async {
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded(nextSongId: song.id);
    state = state.copyWith(
      isLoadingStream: song.isYoutube,
      origin: origin,
      songStartedAt: DateTime.now(),
    );
    try {
      final queueManager = await ref.read(audioQueueManagerProvider.future);
      final index = queueSongs.indexWhere((s) => s.id == song.id);

      await queueManager.loadQueue(
        queueSongs,
        initialIndex: index == -1 ? 0 : index,
        initialPosition: initialPosition,
      );
      final historyRepo = ref.read(historyRepositoryProvider);
      await historyRepo.recordPlay(song);
    } catch (e) {
      _showPlaybackError('Could not play "${song.title}".');
      final player = ref.read(audioPlayerProvider);
      await player.stop();
    } finally {
      state = state.copyWith(isLoadingStream: false);
    }
  }

  Future<void> togglePlayPause() async {
    if (state.isLoadingStream) return;
    final player = ref.read(audioPlayerProvider);
    try {
      if (player.playing) {
        await _saveCurrentProgress();
        await player.pause();
      } else {
        await player.play();
      }
    } catch (e) {
      _showPlaybackError('Could not update playback.');
    }
  }

  Future<void> seek(Duration position) async {
    final player = ref.read(audioPlayerProvider);
    await player.seek(position);
  }

  Future<void> replayCurrent() async {
    if (state.isLoadingStream) return;
    final player = ref.read(audioPlayerProvider);
    try {
      await player.seek(Duration.zero);
      await player.play();
    } catch (e) {
      _showPlaybackError('Could not replay this track.');
    }
  }

  Future<void> skipNext() async {
    if (state.isLoadingStream) return;
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded();
    state = state.copyWith(isLoadingStream: true);
    try {
      final queueManager = await ref.read(audioQueueManagerProvider.future);
      await queueManager.skipNext();
    } catch (e) {
      _showPlaybackError('Could not play the next track.');
    } finally {
      state = state.copyWith(isLoadingStream: false);
    }
  }

  Future<void> skipPrevious() async {
    if (state.isLoadingStream) return;
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded();
    state = state.copyWith(isLoadingStream: true);
    try {
      final queueManager = await ref.read(audioQueueManagerProvider.future);
      await queueManager.skipPrevious();
    } catch (e) {
      _showPlaybackError('Could not play the previous track.');
    } finally {
      state = state.copyWith(isLoadingStream: false);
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
    await _recordMixtapeEarlyExitIfNeeded(nextSongId: nextSongId);
    state = state.copyWith(isLoadingStream: isYoutube);
    try {
      final queueManager = await ref.read(audioQueueManagerProvider.future);
      await queueManager.skipToIndex(index);
    } catch (e) {
      _showPlaybackError('Could not play this queued track.');
    } finally {
      state = state.copyWith(isLoadingStream: false);
    }
  }

  Future<void> toggleShuffle() async {
    final player = ref.read(audioPlayerProvider);
    final next = !player.shuffleModeEnabled;
    if (next) {
      await player.shuffle();
    }
    await player.setShuffleModeEnabled(next);
    state = state.copyWith(isShuffled: next);
  }

  Future<void> cycleRepeat() async {
    final player = ref.read(audioPlayerProvider);
    final next = switch (player.loopMode) {
      LoopMode.off => LoopMode.one,
      LoopMode.one => LoopMode.all,
      LoopMode.all => LoopMode.off,
    };
    await player.setLoopMode(next);
  }

  void _showPlaybackError(String message) {
    state = state.copyWith(playbackError: message);
    Future.delayed(const Duration(seconds: 4), () {
      if (_bound) state = state.copyWith(playbackError: null);
    });
  }

  Future<void> _recordMixtapeEarlyExitIfNeeded({String? nextSongId}) async {
    final current = state.song;
    if (current == null || !current.isYoutube) return;
    if (state.origin != PlaybackOrigin.mixtape) return;
    if (nextSongId != null && nextSongId == current.id) return;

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
    final song = state.song;
    if (song == null || state.position <= Duration.zero) return;
    final total = state.total > Duration.zero ? state.total : song.duration;
    await ref
        .read(historyRepositoryProvider)
        .savePosition(song, state.position, total);
  }
}
