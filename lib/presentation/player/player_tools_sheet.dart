import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/state/command_result.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_event.dart';
import '../../features/audio/application/player_state.dart';
import '../../features/settings/application/settings_bloc.dart';
import '../../features/settings/application/settings_event.dart';
import '../../features/settings/application/settings_state.dart';
import '../../features/settings/application/sleep_timer_bloc.dart';
import '../../features/settings/application/sleep_timer_event.dart';
import '../../features/settings/application/sleep_timer_state.dart';
import '../../services/audio/audio_effects.dart';

class PlayerToolsSheet extends StatelessWidget {
  const PlayerToolsSheet({super.key});

  static const _speedPresets = [0.75, 1.0, 1.25, 1.5, 2.0];
  static const _timerPresets = [
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 45),
    Duration(hours: 1),
  ];

  @override
  Widget build(BuildContext context) {
    final settingsNotifier = context.read<SettingsBloc>();
    final effects = context.read<PlayerBloc>().effects;
    final nowPlayingNotifier = context.read<PlayerBloc>();

    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.28),
                  ),
                ),
              ),
              Text(
                'Player Tools',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              BlocSelector<SleepTimerBloc, SleepTimerState, SleepTimerState>(
                selector: (state) => state,
                builder:
                    (context, sleepTimer) => _ToolSection(
                      title: 'Sleep Timer',
                      trailing:
                          sleepTimer.isActive
                              ? Text(_formatDuration(sleepTimer.timeLeft))
                              : null,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final preset in _timerPresets)
                            ActionChip(
                              label: Text(_timerLabel(preset)),
                              onPressed:
                                  () => context.read<SleepTimerBloc>().add(
                                    SleepTimerStarted(preset),
                                  ),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.close_rounded, size: 18),
                            label: const Text('Cancel'),
                            onPressed:
                                sleepTimer.isActive
                                    ? () => context.read<SleepTimerBloc>().add(
                                      SleepTimerCancelled(),
                                    )
                                    : null,
                          ),
                        ],
                      ),
                    ),
              ),
              BlocSelector<SettingsBloc, AppSettingsState, double>(
                selector: (state) => state.playbackSpeed,
                builder:
                    (context, playbackSpeed) => _ToolSection(
                      title: 'Playback Speed',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final speed in _speedPresets)
                            ChoiceChip(
                              label: Text('${speed.toStringAsFixed(2)}x'),
                              selected: (playbackSpeed - speed).abs() < 0.01,
                              onSelected: (_) async {
                                settingsNotifier.add(
                                  PlaybackSpeedChanged(speed),
                                );
                                context.read<PlayerBloc>().add(
                                  SetPlaybackSpeedRequested(speed),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
              ),
              BlocSelector<
                PlayerBloc,
                PlayerState,
                ({bool isShuffled, PlayerRepeatMode repeat})
              >(
                selector:
                    (state) => (
                      isShuffled: state.isShuffled,
                      repeat: state.repeat,
                    ),
                builder:
                    (context, nowPlaying) => _ToolSection(
                      title: 'Queue Modes',
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed:
                                  () => nowPlayingNotifier.add(
                                    ToggleShuffleRequested(),
                                  ),
                              icon: Icon(
                                nowPlaying.isShuffled
                                    ? Icons.shuffle_on_rounded
                                    : Icons.shuffle_rounded,
                              ),
                              label: Text(
                                nowPlaying.isShuffled
                                    ? 'Shuffle On'
                                    : 'Shuffle',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed:
                                  () => nowPlayingNotifier.add(
                                    CycleRepeatRequested(),
                                  ),
                              icon: Icon(_repeatIcon(nowPlaying.repeat)),
                              label: Text(_repeatLabel(nowPlaying.repeat)),
                            ),
                          ),
                        ],
                      ),
                    ),
              ),
              _ToolSection(
                title: 'Audio Effects',
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              settingsNotifier.add(PlaybackEffectsReset());
                              context.read<PlayerBloc>().add(
                                ResetAudioEffectsRequested(),
                              );
                            },
                            icon: const Icon(Icons.restart_alt_rounded),
                            label: const Text('Reset Speed/Pitch'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _EqualizerPanel(effects: effects),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _timerLabel(Duration duration) {
    if (duration.inHours >= 1) return '${duration.inHours} hr';
    return '${duration.inMinutes} min';
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  static IconData _repeatIcon(PlayerRepeatMode mode) {
    return switch (mode) {
      PlayerRepeatMode.off => Icons.repeat_rounded,
      PlayerRepeatMode.one => Icons.repeat_one_rounded,
      PlayerRepeatMode.all => Icons.repeat_on_rounded,
    };
  }

  static String _repeatLabel(PlayerRepeatMode mode) {
    return switch (mode) {
      PlayerRepeatMode.off => 'Repeat',
      PlayerRepeatMode.one => 'Repeat One',
      PlayerRepeatMode.all => 'Repeat All',
    };
  }
}

class _EqualizerPanel extends StatefulWidget {
  const _EqualizerPanel({required this.effects});

  final AudioEffects effects;

  @override
  State<_EqualizerPanel> createState() => _EqualizerPanelState();
}

class _EqualizerPanelState extends State<_EqualizerPanel> {
  static const _presets = [
    (name: 'Flat', values: [0.0, 0.0, 0.0, 0.0, 0.0]),
    (name: 'Deep Sea', values: [8.0, 4.0, -2.0, -6.0, -12.0]),
    (name: 'Bass Boost', values: [10.0, 5.0, 0.0, 0.0, 0.0]),
    (name: 'Vocal Focus', values: [-4.0, 0.0, 6.0, 4.0, -2.0]),
  ];

  @override
  Widget build(BuildContext context) {
    final eq = widget.effects;
    if (!eq.isEqualizerSupported) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.tune_rounded),
        title: const Text('Equalizer'),
        subtitle: const Text('Coming soon for the current audio engine.'),
      );
    }

    final bands = [
      (label: '60 Hz', value: eq.gain60, index: 0),
      (label: '230 Hz', value: eq.gain230, index: 1),
      (label: '910 Hz', value: eq.gain910, index: 2),
      (label: '4 kHz', value: eq.gain4k, index: 3),
      (label: '14 kHz', value: eq.gain14k, index: 4),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Equalizer', style: Theme.of(context).textTheme.titleSmall),
            Switch(
              value: eq.eqEnabled,
              onChanged: (value) async {
                await context.read<PlayerBloc>().dispatch(
                  SetEqualizerEnabledRequested(value),
                );
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (eq.eqEnabled) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  _presets.map((preset) {
                    final isSelected = _matchesPreset(preset.values);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(preset.name),
                        selected: isSelected,
                        onSelected: (selected) async {
                          if (selected) {
                            await context.read<PlayerBloc>().dispatch(
                              SetEqualizerBandsRequested(
                                g60: preset.values[0],
                                g230: preset.values[1],
                                g910: preset.values[2],
                                g4k: preset.values[3],
                                g14k: preset.values[4],
                              ),
                            );
                            if (mounted) setState(() {});
                          }
                        },
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          for (final band in bands)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 54,
                    child: Text(
                      band.label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: band.value,
                      min: -12.0,
                      max: 12.0,
                      divisions: 24,
                      label: '${band.value.toStringAsFixed(1)} dB',
                      onChanged: (val) async {
                        await context.read<PlayerBloc>().dispatch(
                          SetEqualizerBandRequested(band.index, val),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '${band.value > 0 ? '+' : ''}${band.value.toStringAsFixed(1)} dB',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  bool _matchesPreset(List<double> values) {
    final eq = widget.effects;
    return (eq.gain60 - values[0]).abs() < 0.1 &&
        (eq.gain230 - values[1]).abs() < 0.1 &&
        (eq.gain910 - values[2]).abs() < 0.1 &&
        (eq.gain4k - values[3]).abs() < 0.1 &&
        (eq.gain14k - values[4]).abs() < 0.1;
  }
}

class _ToolSection extends StatelessWidget {
  const _ToolSection({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
