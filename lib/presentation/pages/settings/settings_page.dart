import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/lyrics_repository.dart';
import '../../../data/repositories/recent_search_repository.dart';
import '../../../data/local/media_store/media_store_repo.dart';
import '../../../data/models/library_permission.dart';
import '../../../data/repositories/backend_health_repository.dart';
import '../../../providers/effects_provider.dart';
import '../../../providers/library_permission_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/smart_downloads_provider.dart';
import '../../../providers/tidal_shift_settings_provider.dart';
import '../../../services/cache/youtube_cache_service.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);
    final effects = ref.watch(audioEffectsProvider);
    final cacheStats = ref.watch(youtubeCacheStatsProvider);
    final lyricsCacheStats = ref.watch(lyricsCacheStatsProvider);
    final smartDownloads = ref.watch(smartDownloadsProvider);
    final recentSearches = ref.watch(recentSearchQueriesProvider);
    final backendHealth = ref.watch(backendHealthProvider);
    final libraryPermission = ref.watch(libraryPermissionProvider);
    final tidalShiftSeconds = ref
        .watch(tidalShiftSettingsProvider)
        .maybeWhen(
          data: (seconds) => seconds,
          orElse: () => defaultTidalShiftSeconds,
        );
    final tidalShiftNotifier = ref.read(tidalShiftSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
        children: [
          _SettingsSection(
            title: 'Release Readiness',
            children: [
              const ListTile(
                leading: Icon(Icons.rocket_launch_rounded),
                title: Text('Octune v1.0.0+1'),
                subtitle: Text(
                  'V2 polish is focused on reliability, playlists, and Discovery controls.',
                ),
              ),
              backendHealth.when(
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
              ListTile(
                leading: const Icon(Icons.bug_report_rounded),
                title: const Text('Crash reporting'),
                subtitle: Text(
                  const String.fromEnvironment('OCTUNE_CRASH_DSN').isEmpty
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
          ),
          const SizedBox(height: 10),
          _SettingsSection(
            title: 'Now Playing',
            children: [
              SwitchListTile(
                value: settings.useDynamicColors,
                onChanged: settingsNotifier.toggleDynamicColors,
                title: const Text('Artwork Colors'),
                subtitle: const Text(
                  'Tint only the Now Playing screen from the current track artwork.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsSection(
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
              recentSearches.when(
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
                    (queries) => _SearchHistorySettings(
                      queries: queries,
                      onClear:
                          queries.isEmpty
                              ? null
                              : () async {
                                await ref
                                    .read(recentSearchRepositoryProvider)
                                    .clear();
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
            ],
          ),
          const SizedBox(height: 10),
          _SettingsSection(
            title: 'Playback',
            trailing: TextButton(
              onPressed: () async {
                settingsNotifier.resetPlaybackEffects();
                await effects.setSpeed(1.0);
                await effects.setPitch(1.0);
              },
              child: const Text('Reset'),
            ),
            children: [
              _SliderTile(
                title: 'Speed',
                value: settings.playbackSpeed,
                min: 0.5,
                max: 2.0,
                onChanged: (v) async {
                  settingsNotifier.setPlaybackSpeed(v);
                  await effects.setSpeed(v);
                },
              ),
              _SliderTile(
                title: 'Pitch',
                value: settings.playbackPitch,
                min: 0.5,
                max: 2.0,
                onChanged: (v) async {
                  settingsNotifier.setPlaybackPitch(v);
                  await effects.setPitch(v);
                },
              ),
              const Divider(color: AppColors.borderSubtle, height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tidal Shift transition mixer',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Crossfade and blend transitions when switching songs.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        _TransitionMixerButton(
                          label: 'Gapless (0s)',
                          seconds: 0,
                          isSelected: tidalShiftSeconds == 0,
                          onTap: () => tidalShiftNotifier.setSeconds(0),
                        ),
                        _TransitionMixerButton(
                          label: 'Liquid Blend (2s)',
                          seconds: 2,
                          isSelected: tidalShiftSeconds == 2,
                          onTap: () => tidalShiftNotifier.setSeconds(2),
                        ),
                        _TransitionMixerButton(
                          label: 'Deep Sonar (5s)',
                          seconds: 5,
                          isSelected: tidalShiftSeconds == 5,
                          onTap: () => tidalShiftNotifier.setSeconds(5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsSection(
            title: 'Lyrics',
            children: [
              SwitchListTile(
                value: settings.lyricsEnabled,
                onChanged: settingsNotifier.toggleLyrics,
                title: const Text('Enable Lyrics Layer'),
                subtitle: const Text(
                  'Show synced or plain lyrics in the full player.',
                ),
              ),
              SwitchListTile(
                value: settings.lyricsAutoScroll,
                onChanged:
                    settings.lyricsEnabled
                        ? settingsNotifier.toggleLyricsAutoScroll
                        : null,
                title: const Text('Auto-scroll synced lyrics'),
                subtitle: const Text(
                  'Follow the current line while music is playing.',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.cloud_sync_rounded),
                title: const Text('Provider'),
                subtitle: Text(settings.lyricsProviderPreference.toUpperCase()),
              ),
              lyricsCacheStats.when(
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
                      subtitle: Text(
                        '${_formatBytes(stats.bytes)} stored locally',
                      ),
                    ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_rounded),
                title: const Text('Clear lyrics cache'),
                subtitle: const Text(
                  'Remove cached lyrics and fetch fresh results next time.',
                ),
                onTap: () async {
                  final repository = await ref.read(
                    lyricsRepositoryProvider.future,
                  );
                  await repository.clearCache();
                  ref.invalidate(lyricsCacheStatsProvider);
                },
              ),
            ],
          ),
          _SettingsSection(
            title: 'Offline YouTube Cache',
            children: [
              cacheStats.when(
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
                        _CacheStorageRing(
                          bytes: stats.bytes,
                          maxBytes: stats.maxBytes,
                        ),
                        ListTile(
                          leading: const Icon(Icons.offline_pin_rounded),
                          title: Text(
                            '${_formatBytes(stats.bytes)} cached • ${stats.count} tracks',
                          ),
                          subtitle: Text(
                            'Limit: ${_formatBytes(stats.maxBytes)}. Cached tracks play without contacting the backend.',
                          ),
                        ),
                      ],
                    ),
              ),
              ListTile(
                leading: const Icon(Icons.storage_rounded),
                title: const Text('Cache limit'),
                subtitle: const Text('Choose how much storage Octune may use.'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _CacheLimitButton(
                      label: '250 MB',
                      bytes: 250 * 1024 * 1024,
                    ),
                    _CacheLimitButton(
                      label: '1 GB',
                      bytes: defaultYoutubeCacheLimitBytes,
                    ),
                    _CacheLimitButton(
                      label: '2 GB',
                      bytes: 2 * 1024 * 1024 * 1024,
                    ),
                    _CacheLimitButton(
                      label: '5 GB',
                      bytes: 5 * 1024 * 1024 * 1024,
                    ),
                  ],
                ),
              ),
              smartDownloads.when(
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
                              ref
                                  .read(smartDownloadsProvider.notifier)
                                  .setCacheFavorites,
                          title: const Text('Auto-cache favorites'),
                          subtitle: const Text(
                            'Download YouTube songs when you like them.',
                          ),
                        ),
                        SwitchListTile(
                          value: settings.cacheRecentlyPlayed,
                          onChanged:
                              ref
                                  .read(smartDownloadsProvider.notifier)
                                  .setCacheRecentlyPlayed,
                          title: const Text('Auto-cache recently played'),
                          subtitle: Text(
                            'Keep the latest ${settings.recentLimit} YouTube plays ready offline.',
                          ),
                        ),
                      ],
                    ),
              ),
              ListTile(
                leading: const Icon(Icons.cleaning_services_rounded),
                title: const Text('Clean up cache'),
                subtitle: const Text(
                  'Remove oldest cached tracks over the limit.',
                ),
                onTap: () async {
                  final service = await ref.read(
                    youtubeCacheServiceProvider.future,
                  );
                  await service.cleanupLru();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever_rounded),
                title: const Text('Purge all cached YouTube tracks'),
                onTap: () async {
                  final service = await ref.read(
                    youtubeCacheServiceProvider.future,
                  );
                  await service.purgeAll();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsSection(
            title: 'Library',
            children: [
              libraryPermission.when(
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
                                onPressed: () async {
                                  final repo = ref.read(mediaStoreRepoProvider);
                                  final granted =
                                      await repo.requestPermission();
                                  if (!granted) {
                                    await repo.openSystemSettings();
                                  }
                                  ref.invalidate(libraryPermissionProvider);
                                },
                                child: const Text('Allow'),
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
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'App icon and splash are configured via project tooling and asset pipeline during release builds.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
}

class _SearchHistorySettings extends StatelessWidget {
  const _SearchHistorySettings({
    required this.queries,
    required this.onQuery,
    this.onClear,
  });

  final List<String> queries;
  final ValueChanged<String> onQuery;
  final Future<void> Function()? onClear;

  @override
  Widget build(BuildContext context) {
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
                child: Text(
                  'Search history',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              TextButton(
                onPressed: onClear == null ? null : () async => onClear!(),
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (queries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 38, bottom: 6),
              child: Text(
                'Your recent searches will appear here.',
                style: Theme.of(context).textTheme.bodyMedium,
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

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceGlass.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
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

class _CacheLimitButton extends ConsumerWidget {
  const _CacheLimitButton({required this.label, required this.bytes});

  final String label;
  final int bytes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(youtubeCacheStatsProvider);
    final isSelected = statsAsync.value?.maxBytes == bytes;

    if (isSelected) {
      return FilledButton(
        onPressed: () async {
          final service = await ref.read(youtubeCacheServiceProvider.future);
          await service.setCacheLimitBytes(bytes);
          ref.invalidate(youtubeCacheStatsProvider);
        },
        child: Text(label),
      );
    }

    return FilledButton.tonal(
      onPressed: () async {
        final service = await ref.read(youtubeCacheServiceProvider.future);
        await service.setCacheLimitBytes(bytes);
        ref.invalidate(youtubeCacheStatsProvider);
      },
      child: Text(label),
    );
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$title: ${value.toStringAsFixed(2)}'),
          Slider(value: value, min: min, max: max, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _CacheStorageRing extends StatelessWidget {
  const _CacheStorageRing({required this.bytes, required this.maxBytes});

  final int bytes;
  final int maxBytes;

  @override
  Widget build(BuildContext context) {
    final double percent =
        maxBytes > 0 ? (bytes / maxBytes).clamp(0.0, 1.0) : 0.0;
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StorageRingPainter(
                      percent: percent,
                      activeColor: colorScheme.primary,
                      trackColor: colorScheme.onSurface.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${(percent * 100).toStringAsFixed(1)}%',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Limit Used',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _StorageRingPainter extends CustomPainter {
  _StorageRingPainter({
    required this.percent,
    required this.activeColor,
    required this.trackColor,
  });

  final double percent;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = trackColor;

    canvas.drawCircle(center, radius, trackPaint);

    final activePaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            colors: [activeColor.withValues(alpha: 0.72), activeColor],
            stops: const [0.0, 1.0],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * percent,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _StorageRingPainter oldDelegate) {
    return oldDelegate.percent != percent ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}

class _TransitionMixerButton extends StatelessWidget {
  const _TransitionMixerButton({
    required this.label,
    required this.seconds,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final int seconds;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (isSelected) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF00FFCC),
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        ),
      );
    }

    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white70,
        side: const BorderSide(color: AppColors.borderSubtle),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
