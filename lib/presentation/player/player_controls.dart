import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/duration_formatter.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_event.dart';
import '../../features/audio/application/player_state.dart';

class PlayerControls extends StatelessWidget {
  const PlayerControls({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [_PlayerProgress(), SizedBox(height: 4), _TransportControls()],
    );
  }
}

class _PlayerProgress extends StatelessWidget {
  const _PlayerProgress();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlayerBloc,
      PlayerState,
      ({Duration position, Duration total})
    >(
      selector: (state) => state.progress,
      builder: (context, nowPlaying) {
        final notifier = context.read<PlayerBloc>();
        final colorScheme = Theme.of(context).colorScheme;

        final totalMs = nowPlaying.total.inMilliseconds;
        final positionMs = nowPlaying.position.inMilliseconds.clamp(
          0,
          totalMs == 0 ? 1 : totalMs,
        );

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SliderTheme(
                data: Theme.of(context).sliderTheme.copyWith(
                  activeTrackColor: colorScheme.primary,
                  inactiveTrackColor: AppColors.brightLight.withValues(
                    alpha: 0.12,
                  ),
                  thumbColor: AppColors.brightLight,
                  trackHeight: 5,
                ),
                child: Slider(
                  value: positionMs.toDouble(),
                  max: (totalMs == 0 ? 1 : totalMs).toDouble(),
                  onChanged: (value) {
                    notifier.add(
                      SeekRequested(Duration(milliseconds: value.toInt())),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    formatDuration(nowPlaying.position),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.68),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatDuration(nowPlaying.total),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.68),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TransportControls extends StatelessWidget {
  const _TransportControls();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlayerBloc,
      PlayerState,
      ({
        bool isLoadingStream,
        bool isPlaying,
        bool isShuffled,
        PlayerRepeatMode repeat,
      })
    >(
      selector:
          (state) => (
            isLoadingStream: state.isLoadingStream,
            isPlaying: state.isPlaying,
            isShuffled: state.isShuffled,
            repeat: state.repeat,
          ),
      builder: (context, nowPlaying) {
        final notifier = context.read<PlayerBloc>();
        final controlsEnabled = !nowPlaying.isLoadingStream;
        final playPauseEnabled =
            !nowPlaying.isLoadingStream || nowPlaying.isPlaying;

        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed:
                      controlsEnabled
                          ? () => notifier.add(ToggleShuffleRequested())
                          : null,
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color:
                        nowPlaying.isShuffled
                            ? Theme.of(context).colorScheme.primary
                            : null,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed:
                      controlsEnabled
                          ? () => notifier.add(SkipPreviousRequested())
                          : null,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  onPressed:
                      playPauseEnabled
                          ? () => notifier.add(TogglePlaybackRequested())
                          : null,
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(62),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  ),
                  icon:
                      nowPlaying.isLoadingStream && !nowPlaying.isPlaying
                          ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Icon(
                            nowPlaying.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  onPressed:
                      controlsEnabled
                          ? () => notifier.add(SkipNextRequested())
                          : null,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed:
                      controlsEnabled
                          ? () => notifier.add(CycleRepeatRequested())
                          : null,
                  icon: Icon(
                    _repeatIcon(nowPlaying.repeat),
                    color:
                        nowPlaying.repeat == PlayerRepeatMode.off
                            ? null
                            : Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  IconData _repeatIcon(PlayerRepeatMode mode) {
    return switch (mode) {
      PlayerRepeatMode.off => Icons.repeat_rounded,
      PlayerRepeatMode.one => Icons.repeat_one_rounded,
      PlayerRepeatMode.all => Icons.repeat_on_rounded,
    };
  }
}
