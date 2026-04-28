import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/lyrics_repository.dart';
import '../../../providers/effects_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/cache/youtube_cache_service.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = ref.read(appSettingsProvider);
      final effects = ref.read(audioEffectsProvider);
      effects.setEqualizerEnabled(settings.equalizerEnabled);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);
    final effects = ref.watch(audioEffectsProvider);
    final cacheStats = ref.watch(youtubeCacheStatsProvider);
    final lyricsCacheStats = ref.watch(lyricsCacheStatsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
        children: [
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
          const SizedBox(height: 10),
          if (effects.isEqualizerSupported)
            FutureBuilder(
              future: effects.equalizer.parameters,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done ||
                    snapshot.hasError ||
                    !snapshot.hasData) {
                  return const SizedBox.shrink();
                }

                final params = snapshot.data!;
                return _SettingsSection(
                  title: 'Equalizer',
                  trailing: Switch(
                    value: settings.equalizerEnabled,
                    onChanged: (enabled) async {
                      settingsNotifier.toggleEqualizer(enabled);
                      await effects.setEqualizerEnabled(enabled);
                    },
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                      child: Text(
                        'Android system equalizer bands for the current audio session.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            params.bands.map((band) {
                              return _EqualizerBandSlider(
                                band: band,
                                minDecibels: params.minDecibels,
                                maxDecibels: params.maxDecibels,
                                enabled: settings.equalizerEnabled,
                              );
                            }).toList(),
                      ),
                    ),
                  ],
                );
              },
            )
          else
            const _SettingsSection(
              title: 'Equalizer',
              children: [
                ListTile(
                  leading: Icon(Icons.tune_rounded),
                  title: Text('Unavailable on this device'),
                  subtitle: Text(
                    'Equalizer controls require Android system audio effects support.',
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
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
                    (stats) => ListTile(
                      leading: const Icon(Icons.offline_pin_rounded),
                      title: Text(
                        '${_formatBytes(stats.bytes)} cached • ${stats.count} tracks',
                      ),
                      subtitle: Text(
                        'Limit: ${_formatBytes(stats.maxBytes)}. Cached tracks play without contacting the backend.',
                      ),
                    ),
              ),
              ListTile(
                leading: const Icon(Icons.storage_rounded),
                title: const Text('Cache limit'),
                subtitle: const Text('Use the default 1 GB offline cache cap.'),
                trailing: FilledButton.tonal(
                  onPressed: () async {
                    final service = await ref.read(
                      youtubeCacheServiceProvider.future,
                    );
                    await service.setCacheLimitBytes(
                      defaultYoutubeCacheLimitBytes,
                    );
                  },
                  child: const Text('1 GB'),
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
          const _SettingsSection(
            title: 'Library',
            children: [
              ListTile(
                leading: Icon(Icons.folder_open_rounded),
                title: Text('File Permission'),
                subtitle: Text(
                  'Octune asks for audio files permission on startup and syncs local songs when access is granted.',
                ),
              ),
              ListTile(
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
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

class _EqualizerBandSlider extends StatefulWidget {
  const _EqualizerBandSlider({
    required this.band,
    required this.minDecibels,
    required this.maxDecibels,
    required this.enabled,
  });

  final dynamic band; // just_audio AndroidEqualizerBand
  final double minDecibels;
  final double maxDecibels;
  final bool enabled;

  @override
  State<_EqualizerBandSlider> createState() => _EqualizerBandSliderState();
}

class _EqualizerBandSliderState extends State<_EqualizerBandSlider> {
  late double _currentGain;

  @override
  void initState() {
    super.initState();
    _currentGain = widget.band.gain;
  }

  @override
  Widget build(BuildContext context) {
    final freq = widget.band.centerFrequency;
    final String freqStr =
        freq >= 1000
            ? '${(freq / 1000).toStringAsFixed(1)}k'
            : '${freq.round()}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Text(freqStr, style: const TextStyle(fontSize: 12)),
          SizedBox(
            height: 120,
            child: RotatedBox(
              quarterTurns: 3,
              child: Slider(
                value: _currentGain,
                min: widget.minDecibels,
                max: widget.maxDecibels,
                onChanged:
                    widget.enabled
                        ? (val) {
                          setState(() {
                            _currentGain = val;
                          });
                          widget.band.setGain(val);
                        }
                        : null,
              ),
            ),
          ),
          Text(
            '${_currentGain.toStringAsFixed(1)} dB',
            style: const TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }
}
