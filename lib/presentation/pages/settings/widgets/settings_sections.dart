import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/state/command_result.dart';
import '../../../../core/state/load_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/byte_formatter.dart';
import '../../../../data/models/backend_health.dart';
import '../../../../data/models/library_permission.dart';
import '../../../../data/repositories/lyrics_repository.dart';
import '../../../../features/audio/application/player_bloc.dart';
import '../../../../features/audio/application/player_event.dart';
import '../../../../features/diagnostics/application/diagnostics_bloc.dart';
import '../../../../features/diagnostics/application/diagnostics_event.dart';
import '../../../../features/diagnostics/application/diagnostics_state.dart';
import '../../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../../features/downloads/application/smart_downloads_event.dart';
import '../../../../features/downloads/application/smart_downloads_state.dart';
import '../../../../features/history/application/history_bloc.dart';
import '../../../../features/history/application/history_event.dart';
import '../../../../features/history/application/history_state.dart';
import '../../../../features/lyrics/application/lyrics_bloc.dart';
import '../../../../features/lyrics/application/lyrics_event.dart';
import '../../../../features/lyrics/application/lyrics_state.dart';
import '../../../../features/settings/application/settings_bloc.dart';
import '../../../../features/settings/application/settings_event.dart';
import '../../../../features/settings/application/settings_state.dart';
import '../../../../services/cache/youtube_cache_service.dart';
import 'cache_storage_ring.dart';
import 'settings_common.dart';

const _crashDsn = String.fromEnvironment('OCTUNE_CRASH_DSN');

class ReleaseReadinessSection extends StatelessWidget {
  const ReleaseReadinessSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      title: 'Release Readiness',
      children: [
        const ListTile(
          leading: Icon(Icons.rocket_launch_rounded),
          title: Text('Octune v1.0.0+1'),
          subtitle: Text(
            'V2 polish is focused on reliability, playlists, and Discovery controls.',
          ),
        ),
        BlocSelector<
          DiagnosticsBloc,
          DiagnosticsState,
          LoadState<BackendHealth>
        >(
          selector: (state) => state.health,
          builder:
              (context, backendHealth) => backendHealth.when(
                loading:
                    () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Checking backend...'),
                    ),
                error:
                    (error, _) => ListTile(
                      leading: const Icon(Icons.cloud_off_rounded),
                      title: const Text('Backend unavailable'),
                      subtitle: Text('$error'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/backend-health'),
                    ),
                data:
                    (health) => ListTile(
                      leading: Icon(
                        health.status == 'ok'
                            ? Icons.verified_rounded
                            : Icons.warning_amber_rounded,
                      ),
                      title: Text('Backend ${health.status}'),
                      subtitle: Text(
                        'API ${health.upstream.status} • Stream ${health.streaming.status} • Discovery ${health.discovery.status}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/backend-health'),
                    ),
              ),
        ),
        ListTile(
          leading: const Icon(Icons.bug_report_rounded),
          title: const Text('Crash reporting'),
          subtitle: Text(
            _crashDsn.isEmpty
                ? 'Local debug logging only. Add OCTUNE_CRASH_DSN for release reporting.'
                : 'Remote crash reporting configured for release builds.',
          ),
        ),
        const ListTile(
          leading: Icon(Icons.new_releases_rounded),
          title: Text('Latest update notes'),
          subtitle: Text(
            'Playback identity, playlist undo/reorder, queue stability, and Discovery filters are in progress for V2.',
          ),
        ),
      ],
    );
  }
}

class NowPlayingSection extends StatelessWidget {
  const NowPlayingSection({super.key, required this.useDynamicColors});

  final bool useDynamicColors;

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      title: 'Now Playing',
      children: [
        SwitchListTile(
          value: useDynamicColors,
          onChanged:
              (value) =>
                  context.read<SettingsBloc>().add(DynamicColorsChanged(value)),
          title: const Text('Artwork Colors'),
          subtitle: const Text(
            'Tint only the Now Playing screen from the current track artwork.',
          ),
        ),
      ],
    );
  }
}

class RecapSettingsSection extends StatelessWidget {
  const RecapSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      title: 'Recap',
      children: [
        ListTile(
          leading: const Icon(Icons.insights_rounded),
          title: const Text('Your Octune Recap'),
          subtitle: const Text(
            'See all-time minutes, top songs, artists, and source split.',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/stats'),
        ),
        BlocSelector<HistoryBloc, HistoryState, LoadState<List<String>>>(
          selector: (state) => state.recentSearches,
          builder:
              (context, recentSearches) => recentSearches.when(
                loading:
                    () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Loading search history...'),
                    ),
                error:
                    (error, _) => ListTile(
                      leading: const Icon(Icons.error_outline_rounded),
                      title: const Text('Search history unavailable'),
                      subtitle: Text('$error'),
                    ),
                data:
                    (queries) => SearchHistorySettings(
                      queries: queries,
                      onClear:
                          queries.isEmpty
                              ? null
                              : () {
                                context.read<HistoryBloc>().dispatch(
                                  RecentSearchesCleared(),
                                );
                              },
                      onQuery: (query) {
                        context.go(
                          Uri(
                            path: '/search',
                            queryParameters: {'q': query},
                          ).toString(),
                        );
                      },
                    ),
              ),
        ),
      ],
    );
  }
}

class SearchHistorySettings extends StatelessWidget {
  const SearchHistorySettings({
    super.key,
    required this.queries,
    required this.onQuery,
    this.onClear,
  });

  final List<String> queries;
  final ValueChanged<String> onQuery;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_rounded, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Text('Search history', style: textTheme.titleSmall),
              ),
              TextButton(onPressed: onClear, child: const Text('Clear')),
            ],
          ),
          const SizedBox(height: 6),
          if (queries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 38, bottom: 6),
              child: Text(
                'Your recent searches will appear here.',
                style: textTheme.bodyMedium,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 38),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    queries
                        .map(
                          (query) => ActionChip(
                            avatar: const Icon(Icons.search_rounded, size: 18),
                            label: Text(query),
                            onPressed: () => onQuery(query),
                          ),
                        )
                        .toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class PlaybackSettingsSection extends StatelessWidget {
  const PlaybackSettingsSection({super.key, required this.settings});

  final AppSettingsState settings;

  static const _tidalShiftPresets = <({String label, int seconds})>[
    (label: 'Gapless (0s)', seconds: 0),
    (label: 'Liquid Blend (2s)', seconds: 2),
    (label: 'Deep Sonar (5s)', seconds: 5),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsBloc = context.read<SettingsBloc>();
    final playerBloc = context.read<PlayerBloc>();

    return SettingsSection(
      title: 'Playback',
      trailing: TextButton(
        onPressed: () {
          settingsBloc.add(PlaybackEffectsReset());
          playerBloc.add(ResetAudioEffectsRequested());
        },
        child: const Text('Reset'),
      ),
      children: [
        SliderTile(
          title: 'Speed',
          value: settings.playbackSpeed,
          min: 0.5,
          max: 2.0,
          onChanged: (value) {
            settingsBloc.add(PlaybackSpeedChanged(value));
            playerBloc.add(SetPlaybackSpeedRequested(value));
          },
        ),
        SliderTile(
          title: 'Pitch',
          value: settings.playbackPitch,
          min: 0.5,
          max: 2.0,
          onChanged: (value) {
            settingsBloc.add(PlaybackPitchChanged(value));
            playerBloc.add(SetPlaybackPitchRequested(value));
          },
        ),
        const Divider(color: AppColors.borderSubtle, height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tidal Shift transition mixer',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Crossfade and blend transitions when switching songs.',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children:
                    _tidalShiftPresets.map((preset) {
                      return TransitionMixerButton(
                        label: preset.label,
                        isSelected:
                            settings.tidalShiftSeconds == preset.seconds,
                        onTap:
                            () => settingsBloc.add(
                              TidalShiftChanged(preset.seconds),
                            ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ],
    );
  }
}

class LyricsSettingsSection extends StatelessWidget {
  const LyricsSettingsSection({super.key, required this.settings});

  final AppSettingsState settings;

  @override
  Widget build(BuildContext context) {
    final settingsBloc = context.read<SettingsBloc>();
    return SettingsSection(
      title: 'Lyrics',
      children: [
        SwitchListTile(
          value: settings.lyricsEnabled,
          onChanged: (value) => settingsBloc.add(LyricsEnabledChanged(value)),
          title: const Text('Enable Lyrics Layer'),
          subtitle: const Text(
            'Show synced or plain lyrics in the full player.',
          ),
        ),
        SwitchListTile(
          value: settings.lyricsAutoScroll,
          onChanged:
              settings.lyricsEnabled
                  ? (value) => settingsBloc.add(LyricsAutoScrollChanged(value))
                  : null,
          title: const Text('Auto-scroll synced lyrics'),
          subtitle: const Text('Follow the current line while music is playing.'),
        ),
        ListTile(
          leading: const Icon(Icons.cloud_sync_rounded),
          title: const Text('Provider'),
          subtitle: Text(settings.lyricsProviderPreference.toUpperCase()),
        ),
        BlocSelector<LyricsBloc, LyricsState, LoadState<LyricsCacheStats>>(
          selector: (state) => state.stats,
          builder:
              (context, lyricsCacheStats) => lyricsCacheStats.when(
                loading:
                    () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Checking lyrics cache...'),
                    ),
                error:
                    (error, _) => ListTile(
                      leading: const Icon(Icons.error_outline_rounded),
                      title: const Text('Lyrics cache unavailable'),
                      subtitle: Text('$error'),
                    ),
                data:
                    (stats) => ListTile(
                      leading: const Icon(Icons.lyrics_rounded),
                      title: Text('${stats.count} cached lyrics entries'),
                      subtitle: Text('${formatBytes(stats.bytes)} stored locally'),
                    ),
              ),
        ),
        ListTile(
          leading: const Icon(Icons.delete_sweep_rounded),
          title: const Text('Clear lyrics cache'),
          subtitle: const Text(
            'Remove cached lyrics and fetch fresh results next time.',
          ),
          onTap:
              () => context.read<LyricsBloc>().add(const LyricsCacheCleared()),
        ),
      ],
    );
  }
}

class OfflineCacheSettingsSection extends StatelessWidget {
  const OfflineCacheSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      title: 'Offline YouTube Cache',
      children: [
        BlocSelector<
          SmartDownloadsBloc,
          SmartDownloadsState,
          LoadState<YoutubeCacheStats>
        >(
          selector: (state) => state.stats,
          builder:
              (context, cacheStats) => cacheStats.when(
                loading:
                    () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Checking cache...'),
                    ),
                error:
                    (error, _) => ListTile(
                      leading: const Icon(Icons.error_outline_rounded),
                      title: const Text('Cache unavailable'),
                      subtitle: Text('$error'),
                    ),
                data:
                    (stats) => Column(
                      children: [
                        const SizedBox(height: 12),
                        CacheStorageRing(
                          bytes: stats.bytes,
                          maxBytes: stats.maxBytes,
                        ),
                        ListTile(
                          leading: const Icon(Icons.offline_pin_rounded),
                          title: Text(
                            '${formatBytes(stats.bytes)} cached • ${stats.count} tracks',
                          ),
                          subtitle: Text(
                            'Limit: ${formatBytes(stats.maxBytes)}. Cached tracks play without contacting the backend.',
                          ),
                        ),
                      ],
                    ),
              ),
        ),
        const ListTile(
          leading: Icon(Icons.storage_rounded),
          title: Text('Cache limit'),
          subtitle: Text('Choose how much storage Octune may use.'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                youtubeCacheLimitPresets
                    .map(
                      (preset) => CacheLimitButton(
                        label: preset.label,
                        bytes: preset.bytes,
                      ),
                    )
                    .toList(),
          ),
        ),
        BlocSelector<
          SmartDownloadsBloc,
          SmartDownloadsState,
          LoadState<SmartDownloadPreferences>
        >(
          selector: (state) => state.preferences,
          builder:
              (context, smartDownloads) => smartDownloads.when(
                loading:
                    () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Loading smart download settings...'),
                    ),
                error:
                    (error, _) => ListTile(
                      leading: const Icon(Icons.error_outline_rounded),
                      title: const Text('Smart Downloads unavailable'),
                      subtitle: Text('$error'),
                    ),
                data:
                    (settings) => Column(
                      children: [
                        SwitchListTile(
                          value: settings.cacheFavorites,
                          onChanged:
                              (value) => context.read<SmartDownloadsBloc>().add(
                                AutoCacheFavoritesChanged(value),
                              ),
                          title: const Text('Auto-cache favorites'),
                          subtitle: const Text(
                            'Download YouTube songs when you like them.',
                          ),
                        ),
                        SwitchListTile(
                          value: settings.cacheRecentlyPlayed,
                          onChanged:
                              (value) => context.read<SmartDownloadsBloc>().add(
                                AutoCacheRecentlyPlayedChanged(value),
                              ),
                          title: const Text('Auto-cache recently played'),
                          subtitle: Text(
                            'Keep the latest ${settings.recentLimit} YouTube plays ready offline.',
                          ),
                        ),
                      ],
                    ),
              ),
        ),
        ListTile(
          leading: const Icon(Icons.cleaning_services_rounded),
          title: const Text('Clean up cache'),
          subtitle: const Text('Remove oldest cached tracks over the limit.'),
          onTap:
              () => context.read<SmartDownloadsBloc>().add(
                CacheCleanupRequested(),
              ),
        ),
        ListTile(
          leading: const Icon(Icons.delete_forever_rounded),
          title: const Text('Purge all cached YouTube tracks'),
          onTap:
              () =>
                  context.read<SmartDownloadsBloc>().add(CachePurgeRequested()),
        ),
      ],
    );
  }
}

class LibrarySettingsSection extends StatelessWidget {
  const LibrarySettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      title: 'Library',
      children: [
        BlocSelector<
          DiagnosticsBloc,
          DiagnosticsState,
          LoadState<LibraryPermissionState>
        >(
          selector: (state) => state.permission,
          builder:
              (context, libraryPermission) => libraryPermission.when(
                loading:
                    () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Checking library permission...'),
                    ),
                error:
                    (error, _) => ListTile(
                      leading: const Icon(Icons.error_outline_rounded),
                      title: const Text('Library permission unavailable'),
                      subtitle: Text('$error'),
                    ),
                data:
                    (permission) => ListTile(
                      leading: Icon(
                        permission.status == LibraryPermissionStatus.granted
                            ? Icons.folder_open_rounded
                            : Icons.folder_off_rounded,
                      ),
                      title: const Text('Audio files permission'),
                      subtitle: Text(
                        permission.status == LibraryPermissionStatus.granted
                            ? 'Octune can scan local songs on this device.'
                            : 'Allow audio access to sync local songs.',
                      ),
                      trailing:
                          permission.status == LibraryPermissionStatus.granted
                              ? null
                              : TextButton(
                                onPressed:
                                    () => context.read<DiagnosticsBloc>().add(
                                      const LibraryPermissionRequested(),
                                    ),
                                child: const Text('Allow'),
                              ),
                    ),
              ),
        ),
        const ListTile(
          leading: Icon(Icons.auto_awesome_rounded),
          title: Text('Mixtape'),
          subtitle: Text(
            'Mixtape stays cached while you listen and updates only when you press refresh in Library.',
          ),
        ),
      ],
    );
  }
}
