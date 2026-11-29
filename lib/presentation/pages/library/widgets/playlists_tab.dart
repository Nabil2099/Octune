import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/state/load_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/playlist.dart';
import '../../../../data/models/smart_playlist.dart';
import '../../../../features/library/application/library_bloc.dart';
import '../../../../features/library/application/library_state.dart';
import '../../../../features/playlists/application/playlists_bloc.dart';
import '../../../../features/playlists/application/playlists_state.dart';
import '../../../widgets/playlist_card.dart';

const _miniPlayerBottomClearance = 120.0;

class PlaylistsTab extends StatelessWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlaylistsBloc,
      PlaylistsState,
      LoadState<List<Playlist>>
    >(
      selector: (state) => state.items,
      builder: (context, playlistsAsync) {
        return BlocSelector<
          LibraryBloc,
          LibraryState,
          LoadState<List<SmartPlaylist>>
        >(
          selector: (state) => state.smartPlaylists,
          builder: (context, smartPlaylistsAsync) {
            if (playlistsAsync.isLoading || smartPlaylistsAsync.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            final playlistError = playlistsAsync.error;
            if (playlistError != null) {
              return Center(
                child: Text('Failed to load playlists: $playlistError'),
              );
            }
            final smartError = smartPlaylistsAsync.error;
            if (smartError != null) {
              return Center(
                child: Text('Failed to load smart playlists: $smartError'),
              );
            }
            final playlists = playlistsAsync.value ?? const <Playlist>[];
            final smartPlaylists =
                smartPlaylistsAsync.value ?? const <SmartPlaylist>[];
            if (playlists.isEmpty && smartPlaylists.isEmpty) {
              return const LibraryEmptyMessage(
                message: 'Create your first playlist.',
              );
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: _miniPlayerBottomClearance),
              children: [
                if (smartPlaylists.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Text(
                      'Smart Playlists',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ...smartPlaylists.map((playlist) {
                  return PlaylistCard(
                    title: playlist.title,
                    count: playlist.songs.length,
                    onTap: () => context.push('/smart-playlist/${playlist.id}'),
                  );
                }),
                if (playlists.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                    child: Text(
                      'Your Playlists',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ...playlists.map((playlist) {
                  return PlaylistCard(
                    title: playlist.name,
                    count: playlist.songIds.length,
                    onTap: () => context.push('/playlist/${playlist.id}'),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }
}

class LibraryEmptyMessage extends StatelessWidget {
  const LibraryEmptyMessage({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.library_music_rounded,
                color: theme.colorScheme.primary,
                size: 38,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
