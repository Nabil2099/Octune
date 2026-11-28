import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/state/command_result.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/artwork_helper.dart';
import '../../data/models/song.dart';
import '../../data/youtube/api_client.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_state.dart';
import '../../features/discovery/application/discovery_bloc.dart';
import '../../features/discovery/application/discovery_event.dart';
import '../../features/library/application/library_bloc.dart';
import '../../features/library/application/library_event.dart';
import '../../features/library/application/library_state.dart';
import '../../features/settings/application/settings_bloc.dart';
import '../../features/settings/application/settings_state.dart';
import 'album_art_widget.dart';
import 'lyrics_view.dart';
import 'player_controls.dart';
import 'player_tools_sheet.dart';
import 'queue_panel.dart';
import 'track_radio_sheet.dart';

class FullPlayerSheet extends StatelessWidget {
  const FullPlayerSheet({super.key});

  static const _sheetRadius = BorderRadius.vertical(top: Radius.circular(30));

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlayerBloc,
      PlayerState,
      ({Song? song, PlaybackOrigin origin})
    >(
      selector: (state) => (song: state.song, origin: state.origin),
      builder: (context, nowPlaying) {
        final song = nowPlaying.song;
        final apiClient = context.read<ApiClient>();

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
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  AlbumArtWidget(
                    title: song.title,
                    imageUrl: song.thumbnailUrl,
                    isYoutube: song.isYoutube,
                  ),
                  const SizedBox(height: 26),
                  Text(
                    song.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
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
                  const SizedBox(height: 16),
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
                      IconButton.filledTonal(
                        icon: const Icon(Icons.tune_rounded),
                        tooltip: 'Player tools',
                        onPressed: () {
                          showModalBottomSheet<void>(
                            context: context,
                            showDragHandle: false,
                            backgroundColor:
                                Theme.of(context).colorScheme.surface,
                            builder: (_) => const PlayerToolsSheet(),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      BlocSelector<LibraryBloc, LibraryState, bool>(
                        selector:
                            (state) =>
                                state.favorites.value?.any(
                                  (favorite) => favorite.id == song.id,
                                ) ??
                                false,
                        builder: (context, isFavorite) {
                          return IconButton.filledTonal(
                            icon: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                            ),
                            color:
                                isFavorite
                                    ? Theme.of(context).colorScheme.primary
                                    : null,
                            tooltip:
                                isFavorite ? 'Remove favorite' : 'Favorite',
                            onPressed: () async {
                              if (!isFavorite &&
                                  nowPlaying.origin == PlaybackOrigin.mixtape &&
                                  song.isYoutube) {
                                await context.read<DiscoveryBloc>().dispatch(
                                  DiscoveryFeedbackRequested(
                                    song,
                                    DiscoveryFeedbackAction.like,
                                  ),
                                );
                              }
                              if (!context.mounted) return;
                              context.read<LibraryBloc>().add(
                                FavoriteToggled(song),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const PlayerControls(),
                ],
              ),
            ),
          ),
        );

        final content = SafeArea(
          top: false,
          child: Builder(
            builder: (context) {
              final colorScheme = Theme.of(context).colorScheme;
              return SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.92,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: colorScheme.onSurface.withValues(alpha: 0.28),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Now Playing',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(color: AppColors.textMuted),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close player',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceGlass.withValues(alpha: 0.54),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: const TabBar(
                          tabs: [
                            Tab(text: 'Player'),
                            Tab(text: 'Lyrics'),
                            Tab(text: 'Queue'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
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
              );
            },
          ),
        );

        Widget withBackdrop(Widget child, {Color? seed}) {
          final accent = seed ?? AppColors.midWater;
          return ClipRRect(
            borderRadius: _sheetRadius,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: _sheetRadius,
                border: Border.all(color: AppColors.borderSubtle),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.26),
                    AppColors.backgroundBase,
                    AppColors.backgroundBase,
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -120,
                    left: -80,
                    right: -80,
                    height: 300,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            accent.withValues(alpha: 0.22),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  child,
                ],
              ),
            ),
          );
        }

        final tabbedContent = DefaultTabController(length: 3, child: content);

        return BlocSelector<SettingsBloc, AppSettingsState, bool>(
          selector: (state) => state.useDynamicColors,
          builder: (context, useDynamicColors) {
            if (!useDynamicColors) return withBackdrop(tabbedContent);

            return FutureBuilder<Color>(
              future: extractDominantColor(song, client: apiClient),
              builder: (context, snapshot) {
                final color = snapshot.data;
                return Theme(
                  data:
                      color == null
                          ? buildAppTheme()
                          : buildDynamicThemeFromSeed(color),
                  child: withBackdrop(tabbedContent, seed: color),
                );
              },
            );
          },
        );
      },
    );
  }
}
