import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/now_playing_provider.dart';
import '../widgets/song_artwork.dart';
import 'full_player_sheet.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowPlaying = ref.watch(nowPlayingProvider);
    final notifier = ref.read(nowPlayingProvider.notifier);
    final song = nowPlaying.song;

    if (song == null) {
      return const SizedBox.shrink();
    }

    return InkWell(
      onTap: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Theme.of(context).colorScheme.surface,
          builder: (_) => const FullPlayerSheet(),
        );
      },
      child: Container(
        height: 78,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceHigh,
          border: Border(
            top: BorderSide(
              color: AppColors.brightLight.withValues(alpha: 0.12),
            ),
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    SongArtwork(
                      imageUrl: song.thumbnailUrl,
                      isYoutube: song.isYoutube,
                      size: 44,
                      fallbackColor: AppColors.deepWater,
                      iconSize: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(
                              color: AppColors.brightLight.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed:
                          nowPlaying.isLoadingStream
                              ? null
                              : notifier.replayCurrent,
                      icon: const Icon(Icons.replay_rounded),
                      tooltip: 'Replay',
                    ),
                    IconButton.filled(
                      onPressed:
                          nowPlaying.isLoadingStream
                              ? null
                              : notifier.togglePlayPause,
                      icon:
                          nowPlaying.isLoadingStream
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : Icon(
                                nowPlaying.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                    ),
                  ],
                ),
              ),
            ),
            if (nowPlaying.total.inMilliseconds > 0)
              LinearProgressIndicator(
                value: (nowPlaying.position.inMilliseconds /
                        nowPlaying.total.inMilliseconds)
                    .clamp(0.0, 1.0),
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.raspberry),
              ),
          ],
        ),
      ),
    );
  }
}
