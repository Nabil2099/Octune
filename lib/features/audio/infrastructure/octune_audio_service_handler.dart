import 'package:audio_service/audio_service.dart';

import '../domain/entities/octune_queue_state.dart';
import '../domain/entities/octune_track.dart';

class OctuneAudioServiceHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  Future<void> Function()? onPlayCommand;
  Future<void> Function()? onPauseCommand;
  Future<void> Function()? onNextCommand;
  Future<void> Function()? onPreviousCommand;
  Future<void> Function(Duration position)? onSeekCommand;
  Future<void> Function(int index)? onSkipToQueueItemCommand;

  void sync(OctuneQueueState state) {
    final items = state.playQueue.map(_mediaItemFromTrack).toList();
    queue.add(items);
    mediaItem.add(
      state.currentTrack == null
          ? null
          : _mediaItemFromTrack(state.currentTrack!),
    );
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          state.isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        playing: state.isPlaying,
        updatePosition: state.position,
        bufferedPosition: state.bufferedPosition,
        processingState:
            state.isLoading
                ? AudioProcessingState.loading
                : state.currentTrack == null
                ? AudioProcessingState.idle
                : AudioProcessingState.ready,
      ),
    );
  }

  @override
  Future<void> play() => onPlayCommand?.call() ?? Future.value();

  @override
  Future<void> pause() => onPauseCommand?.call() ?? Future.value();

  @override
  Future<void> seek(Duration position) =>
      onSeekCommand?.call(position) ?? Future.value();

  @override
  Future<void> skipToNext() => onNextCommand?.call() ?? Future.value();

  @override
  Future<void> skipToPrevious() => onPreviousCommand?.call() ?? Future.value();

  @override
  Future<void> skipToQueueItem(int index) =>
      onSkipToQueueItemCommand?.call(index) ?? Future.value();

  @override
  Future<void> stop() async {
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
      ),
    );
  }
}

MediaItem _mediaItemFromTrack(OctuneTrack track) {
  return MediaItem(
    id: track.id,
    title: track.title,
    artist: track.artist,
    album: track.album,
    duration: track.duration > Duration.zero ? track.duration : null,
    artUri: track.artworkUrl == null ? null : Uri.tryParse(track.artworkUrl!),
    extras: {
      'source': track.source.name,
      'localPath': track.localPath,
      'youtubeId': track.youtubeId,
      'thumbnailUrl': track.artworkUrl,
      'cacheStatus': track.cacheStatus.name,
      'queueKey': track.queueIdentity,
    },
  );
}
