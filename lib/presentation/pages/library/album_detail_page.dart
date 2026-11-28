import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/song.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_state.dart';
import '../../widgets/song_tile.dart';

class AlbumDetailPage extends StatelessWidget {
  const AlbumDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final album = Uri.decodeComponent(id);
    return BlocSelector<LibraryBloc, LibraryState, LoadState<List<Song>>>(
      selector: (state) => state.byAlbum(album),
      builder: (context, songsAsync) {
        return _LibraryDetailScaffold(
          title: 'Album',
          name: album,
          icon: Icons.album_rounded,
          songsAsync: songsAsync,
        );
      },
    );
  }
}

class _LibraryDetailScaffold extends StatelessWidget {
  const _LibraryDetailScaffold({
    required this.title,
    required this.name,
    required this.icon,
    required this.songsAsync,
  });

  final String title;
  final String name;
  final IconData icon;
  final LoadState<List<Song>> songsAsync;

  @override
  Widget build(BuildContext context) {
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
                    context.read<PlayerBloc>().add(
                      PlaySongRequested(song, songs),
                    );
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
