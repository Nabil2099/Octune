import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/artwork_helper.dart';
import '../../data/repositories/mixtape_feedback_repository.dart';
import '../../data/youtube/api_client.dart';
import '../../providers/now_playing_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/song_provider.dart';
import 'album_art_widget.dart';
import 'lyrics_view.dart';
import 'player_controls.dart';
import 'queue_panel.dart';
import 'track_radio_sheet.dart';

import '../../providers/sleep_timer_provider.dart';

class FullPlayerSheet extends ConsumerWidget {
  const FullPlayerSheet({super.key});

  void _showSleepTimerDialog(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Sleep Timer',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                title: const Text('15 Minutes'),
                onTap: () {
                  ref
                      .read(sleepTimerProvider.notifier)
                      .startTimer(const Duration(minutes: 15));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('30 Minutes'),
                onTap: () {
                  ref
                      .read(sleepTimerProvider.notifier)
                      .startTimer(const Duration(minutes: 30));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('45 Minutes'),
                onTap: () {
                  ref
                      .read(sleepTimerProvider.notifier)
                      .startTimer(const Duration(minutes: 45));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('1 Hour'),
                onTap: () {
                  ref
                      .read(sleepTimerProvider.notifier)
                      .startTimer(const Duration(hours: 1));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text(
                  'Cancel Timer',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  ref.read(sleepTimerProvider.notifier).cancelTimer();
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowPlaying = ref.watch(
      nowPlayingProvider.select(
        (state) => (song: state.song, origin: state.origin),
      ),
    );
    final song = nowPlaying.song;
    final settings = ref.watch(appSettingsProvider);
    final apiClient = ref.watch(apiClientProvider);

    if (song == null) {
      return const SizedBox(
        height: 320,
        child: Center(child: Text('No song selected')),
      );
    }

    final playerTab = SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            children: [
              const SizedBox(height: 10),
              AlbumArtWidget(
                title: song.title,
                imageUrl: song.thumbnailUrl,
                isYoutube: song.isYoutube,
              ),
              const SizedBox(height: 24),
              Text(
                song.title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                song.artist,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.72),
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    icon: const Icon(Icons.auto_awesome_rounded),
                    tooltip: 'More like this',
                    onPressed:
                        song.isYoutube
                            ? () {
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                backgroundColor:
                                    Theme.of(context).colorScheme.surface,
                                builder: (_) => TrackRadioSheet(song: song),
                              );
                            }
                            : null,
                  ),
                  const SizedBox(width: 12),
                  Consumer(
                    builder: (context, ref, _) {
                      final sleepTimer = ref.watch(sleepTimerProvider);
                      return IconButton.filledTonal(
                        icon: Icon(
                          sleepTimer.isActive
                              ? Icons.timer
                              : Icons.timer_outlined,
                        ),
                        color:
                            sleepTimer.isActive
                                ? Theme.of(context).colorScheme.primary
                                : null,
                        tooltip: 'Sleep timer',
                        onPressed: () => _showSleepTimerDialog(context, ref),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Consumer(
                    builder: (context, ref, _) {
                      final isFavorite = ref
                          .watch(favoriteSongsProvider)
                          .maybeWhen(
                            data: (favs) => favs.any((s) => s.id == song.id),
                            orElse: () => false,
                          );
                      return IconButton.filledTonal(
                        icon: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                        ),
                        color:
                            isFavorite
                                ? Theme.of(context).colorScheme.primary
                                : null,
                        tooltip: isFavorite ? 'Remove favorite' : 'Favorite',
                        onPressed: () async {
                          if (!isFavorite &&
                              nowPlaying.origin == PlaybackOrigin.mixtape &&
                              song.isYoutube) {
                            await ref
                                .read(mixtapeFeedbackRepositoryProvider)
                                .markLiked(song);
                          }
                          ref
                              .read(songSyncProvider.notifier)
                              .toggleFavorite(song);
                        },
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const PlayerControls(),
            ],
          ),
        ),
      ),
    );

    final content = SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.9,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            children: [
              Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.3),
                ),
              ),
              TabBar(
                tabs: const [
                  Tab(text: 'Player'),
                  Tab(text: 'Lyrics'),
                  Tab(text: 'Queue'),
                ],
                dividerColor: Colors.transparent,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  children: [
                    playerTab,
                    LyricsView(song: song),
                    const QueuePanel(expanded: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final tabbedContent = DefaultTabController(length: 3, child: content);

    if (!settings.useDynamicColors) return tabbedContent;

    return FutureBuilder<Color>(
      future: extractDominantColor(song, client: apiClient),
      builder: (context, snapshot) {
        final color = snapshot.data;
        return Theme(
          data:
              color == null
                  ? buildAppTheme()
                  : buildDynamicThemeFromSeed(color),
          child: tabbedContent,
        );
      },
    );
  }
}
