import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/song.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_state.dart';
import '../../widgets/song_tile.dart';

class ArtistDetailPage extends StatelessWidget {
  const ArtistDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final artist = Uri.decodeComponent(id);
    return BlocSelector<LibraryBloc, LibraryState, LoadState<List<Song>>>(
      selector: (state) => state.byArtist(artist),
      builder: (context, songsAsync) {
        return Scaffold(
          appBar: AppBar(title: const Text('Artist')),
          body: songsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error:
                (error, _) =>
                    Center(child: Text('Failed to load artist: $error')),
            data: (songs) {
              if (songs.isEmpty) {
                return Center(child: Text('No tracks found for "$artist".'));
              }
              final albums = songs.map((song) => song.album).toSet().length;
              return ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          child: Text(
                            artist.isEmpty ? '?' : artist.characters.first,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                artist,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text('${songs.length} tracks • $albums albums'),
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
      },
    );
  }
}
