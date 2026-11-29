import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../features/diagnostics/application/diagnostics_bloc.dart';
import '../../../features/diagnostics/application/diagnostics_event.dart';
import '../../../features/lyrics/application/lyrics_bloc.dart';
import '../../../features/lyrics/application/lyrics_event.dart';
import '../../../features/settings/application/settings_bloc.dart';
import '../../../features/settings/application/settings_state.dart';
import 'widgets/settings_sections.dart';

const _sectionSpacing = SizedBox(height: 10);
const _miniPlayerBottomClearance = 120.0;

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  void initState() {
    super.initState();
    context.read<LyricsBloc>().add(const LyricsCacheStatsRequested());
    context.read<DiagnosticsBloc>().add(const LibraryPermissionChecked());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsBloc, AppSettingsState>(
      builder: (context, settings) {
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              12,
              12,
              12,
              _miniPlayerBottomClearance,
            ),
            children: [
              const ReleaseReadinessSection(),
              _sectionSpacing,
              NowPlayingSection(useDynamicColors: settings.useDynamicColors),
              _sectionSpacing,
              const RecapSettingsSection(),
              _sectionSpacing,
              PlaybackSettingsSection(settings: settings),
              _sectionSpacing,
              LyricsSettingsSection(settings: settings),
              _sectionSpacing,
              const OfflineCacheSettingsSection(),
              _sectionSpacing,
              const LibrarySettingsSection(),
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
      },
    );
  }
}
