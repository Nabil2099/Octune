import 'package:equatable/equatable.dart';

import '../../../data/models/song.dart';
import '../domain/entities/octune_queue_state.dart';

final class PlayerState extends Equatable {
  final OctuneQueueState queue;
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

  ({Duration position, Duration total}) get progress => (
    position: position,
    total: total,
  );

  static const _unchanged = Object();

  const PlayerState({
    this.queue = const OctuneQueueState(),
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

  @override
  List<Object?> get props => [
    queue,
    song,
    position,
    total,
    isPlaying,
    isShuffled,
    repeat,
    isLoadingStream,
    playbackError,
    origin,
    songStartedAt,
  ];

  PlayerState copyWith({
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
    return PlayerState(
      queue: queue,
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
