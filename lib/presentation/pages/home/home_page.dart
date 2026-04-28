import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../data/models/song.dart';
import '../../../providers/history_provider.dart';
import '../../../providers/now_playing_provider.dart';
import '../../../providers/song_provider.dart';
import '../../widgets/song_tile.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songsAsync = ref.watch(localSongsProvider);
    final recentlyPlayedAsync = ref.watch(recentlyPlayedSongsProvider);
    final continueListeningAsync = ref.watch(continueListeningSongsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Octune')),
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Failed to load home: $error')),
        data: (songs) {
          final recentlyPlayed = recentlyPlayedAsync.value ?? const <Song>[];
          final visibleRecentlyPlayed = recentlyPlayed.take(8).toList();

          final quickPicks = songs.take(6).toList();
          final continueListening =
              continueListeningAsync.value ?? const <ContinueListeningItem>[];

          return ListView(
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              _SectionTitle(title: 'Recently Played'),
              if (visibleRecentlyPlayed.isEmpty)
                const _EmptySection(message: 'Start playing to build history.')
              else
                ...visibleRecentlyPlayed.map((song) {
                  return SongTile(
                    song: song,
                    onTap: () {
                      ref
                          .read(nowPlayingProvider.notifier)
                          .playSong(song, visibleRecentlyPlayed);
                    },
                  );
                }),
              _SectionTitle(title: 'Quick Picks'),
              if (quickPicks.isEmpty)
                const _EmptySection(
                  message: 'Sync your library to see quick picks.',
                )
              else
                SizedBox(
                  height: 172,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (context, index) {
                      final song = quickPicks[index];
                      return _QuickPickCard(
                        title: song.title,
                        subtitle: song.artist,
                        onTap: () {
                          ref
                              .read(nowPlayingProvider.notifier)
                              .playSong(song, songs);
                        },
                      );
                    },
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemCount: quickPicks.length,
                  ),
                ),
              _SectionTitle(title: 'Continue Listening'),
              if (continueListening.isEmpty)
                const _EmptySection(
                  message: 'Partially played tracks will appear here.',
                )
              else
                ...continueListening.map((item) {
                  final queue =
                      continueListening.map((entry) => entry.song).toList();
                  return _ContinueListeningTile(
                    item: item,
                    onTap: () {
                      ref
                          .read(nowPlayingProvider.notifier)
                          .playSong(
                            item.song,
                            queue,
                            initialPosition: item.position,
                          );
                    },
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

class _ContinueListeningTile extends StatelessWidget {
  const _ContinueListeningTile({required this.item, required this.onTap});

  final ContinueListeningItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = item.progress;
    return Column(
      children: [
        SongTile(song: item.song, onTap: onTap),
        Padding(
          padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
          child: Row(
            children: [
              Expanded(child: LinearProgressIndicator(value: progress)),
              const SizedBox(width: 10),
              Text(
                '${_format(item.position)} / ${_format(item.total)}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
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
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Card(
        child: Padding(padding: const EdgeInsets.all(14), child: Text(message)),
      ),
    );
  }
}

class _QuickPickCard extends StatelessWidget {
  const _QuickPickCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        width: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surfaceContainer, AppColors.deepWater],
          ),
          border: Border.all(
            color: AppColors.brightLight.withValues(alpha: 0.12),
          ),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.raspberry.withValues(alpha: 0.28),
              ),
              child: const Icon(Icons.music_note_rounded),
            ),
            const Spacer(),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.brightLight.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
