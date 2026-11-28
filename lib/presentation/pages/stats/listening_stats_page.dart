import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/history_repository.dart';
import '../../../features/history/application/history_bloc.dart';
import '../../../features/history/application/history_event.dart';
import '../../../features/history/application/history_state.dart';
import '../../widgets/song_artwork.dart';

class ListeningStatsPage extends StatefulWidget {
  const ListeningStatsPage({super.key});

  @override
  State<ListeningStatsPage> createState() => _ListeningStatsPageState();
}

class _ListeningStatsPageState extends State<ListeningStatsPage> {
  @override
  void initState() {
    super.initState();
    context.read<HistoryBloc>().add(const ListeningStatsRequested());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HistoryBloc, HistoryState>(
      buildWhen: (previous, current) => previous.stats != current.stats,
      builder: (context, state) {
        final statsAsync = state.stats;
        return Scaffold(
          appBar: AppBar(title: const Text('Your Octune Recap')),
          body: statsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error:
                (error, _) =>
                    Center(child: Text('Could not load stats: $error')),
            data: (stats) {
              if (stats.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Start listening and your recap will appear here.',
                    ),
                  ),
                );
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 132),
                children: [
                  _SummaryGrid(stats: stats),
                  const SizedBox(height: 12),
                  _SourceSplitCard(split: stats.sourceSplit),
                  const SizedBox(height: 12),
                  _StatsSection(
                    title: 'Top Songs',
                    children:
                        stats.topSongs
                            .map((stat) => _SongStatTile(stat: stat))
                            .toList(),
                  ),
                  const SizedBox(height: 12),
                  _StatsSection(
                    title: 'Top Artists',
                    children:
                        stats.topArtists
                            .map((stat) => _ArtistStatTile(stat: stat))
                            .toList(),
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

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.maybeTextScalerOf(context)?.scale(1.0) ?? 1.0;
    final dynamicAspectRatio = (1.85 / textScale).clamp(1.15, 1.85);

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: dynamicAspectRatio,
      children: [
        _SummaryTile(
          icon: Icons.schedule_rounded,
          label: 'Minutes',
          value: _formatMinutes(stats.totalListened),
        ),
        _SummaryTile(
          icon: Icons.play_circle_rounded,
          label: 'Plays',
          value: '${stats.totalPlays}',
        ),
        _SummaryTile(
          icon: Icons.library_music_rounded,
          label: 'Local',
          value: '${stats.sourceSplit.localPlays}',
        ),
        _SummaryTile(
          icon: Icons.smart_display_rounded,
          label: 'YouTube',
          value: '${stats.sourceSplit.youtubePlays}',
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceSplitCard extends StatelessWidget {
  const _SourceSplitCard({required this.split});

  final SourceSplit split;

  @override
  Widget build(BuildContext context) {
    final total = split.totalPlays == 0 ? 1 : split.totalPlays;
    final localValue = split.localPlays / total;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Source Split',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: localValue,
                minHeight: 10,
                backgroundColor:
                    Theme.of(context).colorScheme.secondaryContainer,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Local: ${split.localPlays} plays - ${_formatMinutes(split.localListened)} min',
                ),
                const SizedBox(height: 4),
                Text(
                  'YouTube: ${split.youtubePlays} plays - ${_formatMinutes(split.youtubeListened)} min',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _SongStatTile extends StatelessWidget {
  const _SongStatTile({required this.stat});

  final SongStat stat;

  @override
  Widget build(BuildContext context) {
    final song = stat.song;
    return ListTile(
      leading: SongArtwork(
        imageUrl: song.thumbnailUrl,
        isYoutube: song.isYoutube,
      ),
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${song.artist} - ${stat.plays} plays - ${_formatMinutes(stat.listened)} min',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _ArtistStatTile extends StatelessWidget {
  const _ArtistStatTile({required this.stat});

  final ArtistStat stat;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.person_rounded),
      title: Text(stat.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${stat.plays} plays - ${_formatMinutes(stat.listened)} min',
      ),
    );
  }
}

String _formatMinutes(Duration duration) {
  return duration.inMinutes.toString();
}
