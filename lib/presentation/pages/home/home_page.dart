import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/history/application/history_bloc.dart';
import '../../../features/history/application/history_state.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_state.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_tile.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<LibraryBloc, LibraryState, LoadState<List<Song>>>(
      selector: (state) => state.songs,
      builder: (context, songsAsync) {
        return BlocBuilder<HistoryBloc, HistoryState>(
          buildWhen:
              (previous, current) =>
                  previous.recent != current.recent ||
                  previous.continueListening != current.continueListening,
          builder: (context, history) {
            final recentlyPlayedAsync = history.recent;
            final continueListeningAsync = history.continueListening;

            return Scaffold(
              body: SafeArea(
                child: songsAsync.when(
                  loading: () => const _HomeLoading(),
                  error:
                      (error, _) => _HomeStateCard(
                        icon: Icons.cloud_off_rounded,
                        title: 'Home is out of tune',
                        message: 'Failed to load your library: $error',
                      ),
                  data: (songs) {
                    final recentlyPlayed =
                        recentlyPlayedAsync.value ?? const <Song>[];
                    final visibleRecentlyPlayed =
                        recentlyPlayed.take(8).toList();
                    final quickPicks = songs.take(8).toList();
                    final continueListening =
                        continueListeningAsync.value ??
                        const <ContinueListeningItem>[];
                    final heroSong =
                        continueListening.isNotEmpty
                            ? continueListening.first.song
                            : visibleRecentlyPlayed.isNotEmpty
                            ? visibleRecentlyPlayed.first
                            : quickPicks.isNotEmpty
                            ? quickPicks.first
                            : null;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(0, 14, 0, 132),
                      children: [
                        const _HomeHeader(),
                        const SizedBox(height: 16),
                        _HeroCard(
                          song: heroSong,
                          onPlay:
                              heroSong == null
                                  ? null
                                  : () {
                                    context.read<PlayerBloc>().add(
                                      PlaySongRequested(heroSong, songs),
                                    );
                                  },
                        ),
                        const SizedBox(height: 22),
                        _SectionTitle(title: 'Recently Played'),
                        if (visibleRecentlyPlayed.isEmpty)
                          const _EmptySection(
                            icon: Icons.history_rounded,
                            title: 'No plays yet',
                            message:
                                'Start listening and your recent tracks surface here.',
                          )
                        else
                          ...visibleRecentlyPlayed.map((song) {
                            return SongTile(
                              song: song,
                              onTap: () {
                                context.read<PlayerBloc>().add(
                                  PlaySongRequested(
                                    song,
                                    visibleRecentlyPlayed,
                                  ),
                                );
                              },
                            );
                          }),
                        _SectionTitle(title: 'Quick Picks'),
                        if (quickPicks.isEmpty)
                          const _EmptySection(
                            icon: Icons.library_music_rounded,
                            title: 'Your library is quiet',
                            message: 'Sync local songs to unlock quick picks.',
                          )
                        else
                          Builder(
                            builder: (context) {
                              final textScale =
                                  MediaQuery.maybeTextScalerOf(
                                    context,
                                  )?.scale(1.0) ??
                                  1.0;
                              final quickPicksHeight = (190.0 * textScale)
                                  .clamp(190.0, 240.0);
                              return SizedBox(
                                height: quickPicksHeight,
                                child: ListView.separated(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  scrollDirection: Axis.horizontal,
                                  itemBuilder: (context, index) {
                                    final song = quickPicks[index];
                                    return _QuickPickCard(
                                      song: song,
                                      onTap: () {
                                        context.read<PlayerBloc>().add(
                                          PlaySongRequested(song, songs),
                                        );
                                      },
                                    );
                                  },
                                  separatorBuilder:
                                      (_, _) => const SizedBox(width: 12),
                                  itemCount: quickPicks.length,
                                ),
                              );
                            },
                          ),
                        _SectionTitle(title: 'Continue Listening'),
                        if (continueListening.isEmpty)
                          const _EmptySection(
                            icon: Icons.timelapse_rounded,
                            title: 'Nothing paused mid-current',
                            message:
                                'Partially played tracks will appear here.',
                          )
                        else
                          ...continueListening.map((item) {
                            final queue =
                                continueListening
                                    .map((entry) => entry.song)
                                    .toList();
                            return _ContinueListeningCard(
                              item: item,
                              onTap: () {
                                context.read<PlayerBloc>().add(
                                  PlaySongRequested(
                                    item.song,
                                    queue,
                                    initialPosition: item.position,
                                  ),
                                );
                              },
                            );
                          }),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting =
        hour < 12
            ? 'Good morning'
            : hour < 18
            ? 'Good afternoon'
            : 'Good evening';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(greeting, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 2),
          Text(
            'Octune',
            style: Theme.of(
              context,
            ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.song, required this.onPlay});

  final Song? song;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.surfaceContainer, AppColors.backgroundElevated],
        ),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.glowRaspberry.withValues(alpha: 0.18),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Row(
        children: [
          SongArtwork(
            imageUrl: song?.thumbnailUrl,
            isYoutube: song?.isYoutube ?? false,
            size: 78,
            borderRadius: 22,
            fallbackColor: AppColors.deepWater,
            iconSize: 34,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song == null
                      ? 'Your sound, resurfaced.'
                      : 'Continue your vibe',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: 6),
                Text(
                  song?.title ??
                      'Play something you love and Octune will shape this space around it.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (song != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    song!.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            tooltip: 'Play',
            onPressed: onPlay,
            icon: const Icon(Icons.play_arrow_rounded),
          ),
        ],
      ),
    );
  }
}

class _ContinueListeningCard extends StatelessWidget {
  const _ContinueListeningCard({required this.item, required this.onTap});

  final ContinueListeningItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = item.progress;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceGlass.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          SongArtwork(
            imageUrl: item.song.thumbnailUrl,
            isYoutube: item.song.isYoutube,
            size: 56,
            borderRadius: 16,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(value: progress, minHeight: 4),
                const SizedBox(height: 5),
                Text(
                  '${_format(item.position)} / ${_format(item.total)}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Resume',
            onPressed: onTap,
            icon: const Icon(Icons.play_circle_fill_rounded),
          ),
        ],
      ),
    );
  }

  String _format(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return _HomeStateCard(icon: icon, title: title, message: message);
  }
}

class _HomeStateCard extends StatelessWidget {
  const _HomeStateCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceGlass.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(message, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickPickCard extends StatelessWidget {
  const _QuickPickCard({required this.song, required this.onTap});

  final Song song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Ink(
        width: 164,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: AppColors.surfaceGlass.withValues(alpha: 0.52),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SongArtwork(
              imageUrl: song.thumbnailUrl,
              isYoutube: song.isYoutube,
              size: 96,
              borderRadius: 18,
            ),
            const SizedBox(height: 8),
            Text(
              song.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 2),
            Text(
              song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeLoading extends StatelessWidget {
  const _HomeLoading();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 132),
      children: const [
        SkeletonBox(width: 150, height: 16),
        SizedBox(height: 10),
        SkeletonBox(width: 230, height: 36),
        SizedBox(height: 20),
        SkeletonBox(width: double.infinity, height: 112, borderRadius: 28),
        SizedBox(height: 20),
        SongTileSkeleton(),
        SongTileSkeleton(),
        SongTileSkeleton(),
      ],
    );
  }
}
