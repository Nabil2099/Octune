import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/artwork_helper.dart';
import '../../data/youtube/api_client.dart';
import '../../providers/now_playing_provider.dart';
import '../../providers/settings_provider.dart';
import '../widgets/song_artwork.dart';
import 'full_player_sheet.dart';

class MiniPlayer extends ConsumerStatefulWidget {
  const MiniPlayer({super.key});

  @override
  ConsumerState<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends ConsumerState<MiniPlayer> {
  static const _swipeThreshold = 56.0;

  double _dragDx = 0;

  @override
  Widget build(BuildContext context) {
    final song = ref.watch(nowPlayingProvider.select((state) => state.song));
    final isLoading = ref.watch(
      nowPlayingProvider.select((state) => state.isLoadingStream),
    );
    final isPlaying = ref.watch(
      nowPlayingProvider.select((state) => state.isPlaying),
    );
    final settings = ref.watch(appSettingsProvider);
    final apiClient = ref.watch(apiClientProvider);
    final notifier = ref.read(nowPlayingProvider.notifier);

    if (song == null) {
      return const SizedBox.shrink();
    }

    final controlsBlocked = isLoading && !isPlaying;

    final content = Builder(
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) => _dragDx = 0,
          onHorizontalDragUpdate:
              (details) => _dragDx += details.primaryDelta ?? 0,
          onHorizontalDragEnd: (_) => _handleHorizontalSwipe(controlsBlocked),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(26),
              child: InkWell(
                borderRadius: BorderRadius.circular(26),
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    backgroundColor: colorScheme.surface,
                    builder: (_) => const FullPlayerSheet(),
                  );
                },
                child: Container(
                  height: 76,
                  clipBehavior: Clip.antiAlias,
                  padding: const EdgeInsets.fromLTRB(12, 8, 10, 0),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundElevated.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.black.withValues(alpha: 0.28),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.10),
                        blurRadius: 28,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            SongArtwork(
                              imageUrl: song.thumbnailUrl,
                              isYoutube: song.isYoutube,
                              size: 50,
                              borderRadius: 16,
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
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed:
                                  controlsBlocked
                                      ? null
                                      : notifier.replayCurrent,
                              icon: const Icon(Icons.replay_rounded),
                              style: IconButton.styleFrom(
                                foregroundColor: colorScheme.primary,
                                disabledForegroundColor: colorScheme.onSurface
                                    .withValues(alpha: 0.38),
                              ),
                              tooltip: 'Replay',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 40,
                                height: 40,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            const SizedBox(width: 4),
                            IconButton.filled(
                              onPressed:
                                  controlsBlocked
                                      ? null
                                      : notifier.togglePlayPause,
                              style: IconButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
                                disabledBackgroundColor: colorScheme.onSurface
                                    .withValues(alpha: 0.12),
                                disabledForegroundColor: colorScheme.onSurface
                                    .withValues(alpha: 0.38),
                              ),
                              icon:
                                  controlsBlocked
                                      ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                      : Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 40,
                                height: 40,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                      ),
                      const _MiniPlayerProgress(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!settings.useDynamicColors) return content;

    return FutureBuilder<Color>(
      future: extractDominantColor(song, client: apiClient),
      builder: (context, snapshot) {
        final color = snapshot.data;
        return Theme(
          data:
              color == null
                  ? buildAppTheme()
                  : buildDynamicThemeFromSeed(color),
          child: content,
        );
      },
    );
  }

  void _handleHorizontalSwipe(bool controlsBlocked) {
    final action = miniPlayerSwipeAction(
      delta: _dragDx,
      controlsBlocked: controlsBlocked,
    );
    _dragDx = 0;
    switch (action) {
      case MiniPlayerSwipeAction.next:
        ref.read(nowPlayingProvider.notifier).skipNext();
      case MiniPlayerSwipeAction.previous:
        ref.read(nowPlayingProvider.notifier).skipPrevious();
      case MiniPlayerSwipeAction.none:
        break;
    }
  }
}

@visibleForTesting
enum MiniPlayerSwipeAction { none, next, previous }

@visibleForTesting
MiniPlayerSwipeAction miniPlayerSwipeAction({
  required double delta,
  required bool controlsBlocked,
  double threshold = _MiniPlayerState._swipeThreshold,
}) {
  if (controlsBlocked || delta.abs() < threshold) {
    return MiniPlayerSwipeAction.none;
  }
  return delta < 0
      ? MiniPlayerSwipeAction.next
      : MiniPlayerSwipeAction.previous;
}

class _MiniPlayerProgress extends ConsumerWidget {
  const _MiniPlayerProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(
      nowPlayingProvider.select(
        (state) => (position: state.position, total: state.total),
      ),
    );
    if (progress.total.inMilliseconds <= 0) {
      return const SizedBox.shrink();
    }

    return LinearProgressIndicator(
      value: (progress.position.inMilliseconds / progress.total.inMilliseconds)
          .clamp(0.0, 1.0),
      minHeight: 2,
      backgroundColor: Colors.transparent,
      valueColor: AlwaysStoppedAnimation<Color>(
        Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
