import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/song.dart';
import '../../providers/now_playing_provider.dart';
import 'song_artwork.dart';
import 'wave_indicator.dart';
import 'yt_badge.dart';

class SongTile extends ConsumerWidget {
  const SongTile({super.key, required this.song, this.onTap, this.trailing});

  final Song song;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowPlaying = ref.watch(nowPlayingProvider);
    final isPlaying = nowPlaying.song?.id == song.id;

    return ListTile(
      onTap: onTap,
      minVerticalPadding: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: SongArtwork(
        imageUrl: song.thumbnailUrl,
        isYoutube: song.isYoutube,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (song.isYoutube) const YtBadge(),
        ],
      ),
      subtitle: Text(
        '${song.artist} • ${song.album}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing:
          trailing == null
              ? WaveIndicator(active: isPlaying && nowPlaying.isPlaying)
              : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WaveIndicator(active: isPlaying && nowPlaying.isPlaying),
                  trailing!,
                ],
              ),
    );
  }
}
