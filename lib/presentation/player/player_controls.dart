import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/duration_formatter.dart';
import '../../providers/now_playing_provider.dart';

class PlayerControls extends ConsumerWidget {
  const PlayerControls({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      children: [_PlayerProgress(), SizedBox(height: 4), _TransportControls()],
    );
  }
}

class _PlayerProgress extends ConsumerWidget {
  const _PlayerProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowPlaying = ref.watch(
      nowPlayingProvider.select(
        (state) => (position: state.position, total: state.total),
      ),
    );
    final notifier = ref.read(nowPlayingProvider.notifier);

    final totalMs = nowPlaying.total.inMilliseconds;
    final positionMs = nowPlaying.position.inMilliseconds.clamp(
      0,
      totalMs == 0 ? 1 : totalMs,
    );

    return Column(
      children: [
        Slider(
          value: positionMs.toDouble(),
          max: (totalMs == 0 ? 1 : totalMs).toDouble(),
          onChanged: (value) {
            notifier.seek(Duration(milliseconds: value.toInt()));
          },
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
  }
}

class _TransportControls extends ConsumerWidget {
  const _TransportControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowPlaying = ref.watch(
      nowPlayingProvider.select(
        (state) => (
          isLoadingStream: state.isLoadingStream,
          isPlaying: state.isPlaying,
          isShuffled: state.isShuffled,
          repeat: state.repeat,
        ),
      ),
    );
    final notifier = ref.read(nowPlayingProvider.notifier);
    final controlsEnabled = !nowPlaying.isLoadingStream;
    final playPauseEnabled =
        !nowPlaying.isLoadingStream || nowPlaying.isPlaying;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: controlsEnabled ? notifier.toggleShuffle : null,
              icon: Icon(
                Icons.shuffle_rounded,
                color:
                    nowPlaying.isShuffled
                        ? Theme.of(context).colorScheme.primary
                        : null,
              ),
            ),
            IconButton.filled(
              onPressed: controlsEnabled ? notifier.skipPrevious : null,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            IconButton.filled(
              onPressed: playPauseEnabled ? notifier.togglePlayPause : null,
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
            IconButton.filled(
              onPressed: controlsEnabled ? notifier.skipNext : null,
              icon: const Icon(Icons.skip_next_rounded),
            ),
            IconButton(
              onPressed: controlsEnabled ? notifier.cycleRepeat : null,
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
  }

  IconData _repeatIcon(PlayerRepeatMode mode) {
    return switch (mode) {
      PlayerRepeatMode.off => Icons.repeat_rounded,
      PlayerRepeatMode.one => Icons.repeat_one_rounded,
      PlayerRepeatMode.all => Icons.repeat_on_rounded,
    };
  }
}
