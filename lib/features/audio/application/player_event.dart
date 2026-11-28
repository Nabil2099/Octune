import '../../../core/state/command_result.dart';
import '../../../data/models/song.dart';
import '../domain/entities/octune_queue_state.dart';
import 'player_state.dart';
import 'queue_merge_result.dart';

sealed class PlayerEvent {
  const PlayerEvent();
}

sealed class PlayerCommand extends CommandResult<void> implements PlayerEvent {}

final class PlaySongRequested extends PlayerCommand {
  PlaySongRequested(
    this.song,
    List<Song> queue, {
    this.origin = PlaybackOrigin.normal,
    this.initialPosition = Duration.zero,
    this.surfaceId,
  }) : queue = List.unmodifiable(queue);

  final Song song;
  final List<Song> queue;
  final PlaybackOrigin origin;
  final Duration initialPosition;
  final String? surfaceId;
}

final class PlayRequested extends PlayerCommand {}

final class PauseRequested extends PlayerCommand {}

final class TogglePlaybackRequested extends PlayerCommand {}

final class ReplayTrackRequested extends PlayerCommand {}

final class SkipNextRequested extends PlayerCommand {}

final class SkipPreviousRequested extends PlayerCommand {}

final class ToggleShuffleRequested extends PlayerCommand {}

final class CycleRepeatRequested extends PlayerCommand {}

final class SeekRequested extends PlayerCommand {
  SeekRequested(this.position, {this.play = false});
  final Duration position;
  final bool play;
}

final class SkipToTrackRequested extends PlayerCommand {
  SkipToTrackRequested(this.index);
  final int index;
}

sealed class QueueMergeCommand extends CommandResult<QueueMergeResult>
    implements PlayerEvent {}

final class QueuePlayNextRequested extends QueueMergeCommand {
  QueuePlayNextRequested(this.song);
  final Song song;
}

final class QueueAddRequested extends QueueMergeCommand {
  QueueAddRequested(this.song);
  final Song song;
}

final class QueueAppendRequested extends QueueMergeCommand {
  QueueAppendRequested(List<Song> songs) : songs = List.unmodifiable(songs);
  final List<Song> songs;
}

final class QueueRemoveRequested extends PlayerCommand {
  QueueRemoveRequested(this.index);
  final int index;
}

final class QueueMoveRequested extends PlayerCommand {
  QueueMoveRequested(this.oldIndex, this.newIndex);
  final int oldIndex;
  final int newIndex;
}

final class PlayerQueueChanged extends PlayerEvent {
  const PlayerQueueChanged(this.queue);
  final OctuneQueueState queue;
}

final class PlayerNoticeChanged extends PlayerEvent {
  const PlayerNoticeChanged(this.message);
  final String? message;
}

final class SetPlaybackSpeedRequested extends PlayerCommand {
  SetPlaybackSpeedRequested(this.speed);
  final double speed;
}

final class SetPlaybackPitchRequested extends PlayerCommand {
  SetPlaybackPitchRequested(this.pitch);
  final double pitch;
}

final class ResetAudioEffectsRequested extends PlayerCommand {}

final class SetEqualizerEnabledRequested extends PlayerCommand {
  SetEqualizerEnabledRequested(this.enabled);
  final bool enabled;
}

final class SetEqualizerBandRequested extends PlayerCommand {
  SetEqualizerBandRequested(this.index, this.gain);
  final int index;
  final double gain;
}

final class SetEqualizerBandsRequested extends PlayerCommand {
  SetEqualizerBandsRequested({
    required this.g60,
    required this.g230,
    required this.g910,
    required this.g4k,
    required this.g14k,
  });
  final double g60;
  final double g230;
  final double g910;
  final double g4k;
  final double g14k;
}
