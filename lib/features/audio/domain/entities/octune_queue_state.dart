import 'package:equatable/equatable.dart';

import '../enums/repeat_mode.dart';
import 'octune_track.dart';

final class OctuneQueueState extends Equatable {
  const OctuneQueueState({
    this.originalQueue = const [],
    this.playQueue = const [],
    this.currentIndex = -1,
    this.shuffleEnabled = false,
    this.repeatMode = OctuneRepeatMode.off,
    this.isPlaying = false,
    this.isLoading = false,
    this.position = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.duration,
    this.error,
  });

  final List<OctuneTrack> originalQueue;
  final List<OctuneTrack> playQueue;
  final int currentIndex;
  final bool shuffleEnabled;
  final OctuneRepeatMode repeatMode;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration bufferedPosition;
  final Duration? duration;
  final String? error;

  OctuneTrack? get currentTrack {
    if (playQueue.isEmpty) return null;
    if (currentIndex < 0 || currentIndex >= playQueue.length) return null;
    return playQueue[currentIndex];
  }

  @override
  List<Object?> get props => [
    originalQueue,
    playQueue,
    currentIndex,
    shuffleEnabled,
    repeatMode,
    isPlaying,
    isLoading,
    position,
    bufferedPosition,
    duration,
    error,
  ];

  OctuneQueueState copyWith({
    List<OctuneTrack>? originalQueue,
    List<OctuneTrack>? playQueue,
    int? currentIndex,
    bool? shuffleEnabled,
    OctuneRepeatMode? repeatMode,
    bool? isPlaying,
    bool? isLoading,
    Duration? position,
    Duration? bufferedPosition,
    Object? duration = _unchanged,
    Object? error = _unchanged,
  }) {
    return OctuneQueueState(
      originalQueue: originalQueue ?? this.originalQueue,
      playQueue: playQueue ?? this.playQueue,
      currentIndex: currentIndex ?? this.currentIndex,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      position: position ?? this.position,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      duration:
          identical(duration, _unchanged)
              ? this.duration
              : duration as Duration?,
      error: identical(error, _unchanged) ? this.error : error as String?,
    );
  }
}

const _unchanged = Object();
