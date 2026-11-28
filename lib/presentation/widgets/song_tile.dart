import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/song.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_state.dart';
import 'song_artwork.dart';
import 'wave_indicator.dart';
import 'yt_badge.dart';

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    this.onTap,
    this.onLongPress,
    this.trailing,
  });

  final Song song;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlayerBloc,
      PlayerState,
      ({String? songId, bool isPlaying})
    >(
      selector: (state) => (songId: state.song?.id, isPlaying: state.isPlaying),
      builder: (context, playback) {
        final isActive = playback.songId == song.id && playback.isPlaying;
        final colorScheme = Theme.of(context).colorScheme;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color:
                isActive
                    ? colorScheme.primary.withValues(alpha: 0.12)
                    : AppColors.surfaceGlass.withValues(alpha: 0.46),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color:
                  isActive
                      ? colorScheme.primary.withValues(alpha: 0.34)
                      : AppColors.borderSubtle,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  SongArtwork(
                    imageUrl: song.thumbnailUrl,
                    isYoutube: song.isYoutube,
                    size: 52,
                    borderRadius: 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(
                                  context,
                                ).textTheme.titleSmall?.copyWith(
                                  color:
                                      isActive
                                          ? AppColors.brightLight
                                          : colorScheme.onSurface,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (song.isYoutube) const YtBadge(),
                            if (song.isYoutube &&
                                song.cacheStatus != SongCacheStatus.none)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  _cacheIcon(song.cacheStatus),
                                  size: 16,
                                  color: _cacheColor(context, song.cacheStatus),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${song.artist} • ${song.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing == null
                      ? WaveIndicator(active: isActive)
                      : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          WaveIndicator(active: isActive),
                          const SizedBox(width: 4),
                          trailing!,
                        ],
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _cacheIcon(SongCacheStatus status) {
    return switch (status) {
      SongCacheStatus.cached => Icons.offline_pin_rounded,
      SongCacheStatus.downloading => Icons.downloading_rounded,
      SongCacheStatus.queued => Icons.schedule_rounded,
      SongCacheStatus.failed => Icons.error_outline_rounded,
      SongCacheStatus.missing => Icons.cloud_off_rounded,
      SongCacheStatus.none => Icons.cloud_queue_rounded,
    };
  }

  Color _cacheColor(BuildContext context, SongCacheStatus status) {
    return switch (status) {
      SongCacheStatus.cached => AppColors.success,
      SongCacheStatus.failed || SongCacheStatus.missing => AppColors.danger,
      _ => Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
    };
  }
}
