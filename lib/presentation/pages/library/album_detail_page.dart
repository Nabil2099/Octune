import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/song.dart';
import '../../../providers/now_playing_provider.dart';
import '../../../providers/song_provider.dart';
import '../../widgets/song_tile.dart';

class AlbumDetailPage extends ConsumerWidget {
  const AlbumDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final album = Uri.decodeComponent(id);
    final songsAsync = ref.watch(songsByAlbumProvider(album));
    return _LibraryDetailScaffold(
      title: 'Album',
      name: album,
      icon: Icons.album_rounded,
      songsAsync: songsAsync,
    );
  }
}

class _LibraryDetailScaffold extends ConsumerWidget {
  const _LibraryDetailScaffold({
    required this.title,
    required this.name,
    required this.icon,
    required this.songsAsync,
  });

  final String title;
  final String name;
  final IconData icon;
  final AsyncValue<List<Song>> songsAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (error, _) => Center(child: Text('Failed to load $title: $error')),
        data: (songs) {
          if (songs.isEmpty) {
            return Center(child: Text('No tracks found for "$name".'));
          }
          final total = songs.fold<Duration>(
            Duration.zero,
            (sum, song) => sum + song.duration,
          );
          return ListView(
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Theme.of(context).colorScheme.primaryContainer,
                      ),
                      child: Icon(icon, size: 34),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${songs.length} tracks • ${_formatDuration(total)}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ...songs.map(
                (song) => SongTile(
                  song: song,
                  onTap: () {
                    ref.read(nowPlayingProvider.notifier).playSong(song, songs);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${duration.inMinutes}m';
  }
}
