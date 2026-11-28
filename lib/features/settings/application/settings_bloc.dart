import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sembast/sembast.dart';

import '../../../data/local/database/app_database.dart';
import 'settings_event.dart';
import 'settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, AppSettingsState> {
  SettingsBloc(this._database) : super(const AppSettingsState()) {
    on<SettingsEvent>(
      _onSettings,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final Database _database;
  static const _tidalShiftKey = 'tidal_shift_transition_seconds';

  Future<void> _onSettings(
    SettingsEvent event,
    Emitter<AppSettingsState> emit,
  ) async {
    final next = switch (event) {
      SettingsStarted() => state.copyWith(
        tidalShiftSeconds: sanitizeTidalShiftSeconds(
          (await AppDatabase.settingsStore
                  .record(_tidalShiftKey)
                  .get(_database))?['value']
              as int?,
        ),
      ),
      TidalShiftChanged(:final seconds) => state.copyWith(
        tidalShiftSeconds: sanitizeTidalShiftSeconds(seconds),
      ),
      PlaybackEffectsReset() => state.copyWith(
        playbackSpeed: 1.0,
        playbackPitch: 1.0,
      ),
      DynamicColorsChanged(:final value) => state.copyWith(
        useDynamicColors: value,
      ),
      PlaybackSpeedChanged(:final value) => state.copyWith(
        playbackSpeed: value,
      ),
      PlaybackPitchChanged(:final value) => state.copyWith(
        playbackPitch: value,
      ),
      VirtualEqGainChanged(:final value) => state.copyWith(
        virtualEqGain: value,
      ),
      EqualizerEnabledChanged(:final value) => state.copyWith(
        equalizerEnabled: value,
      ),
      LyricsEnabledChanged(:final value) => state.copyWith(
        lyricsEnabled: value,
      ),
      LyricsAutoScrollChanged(:final value) => state.copyWith(
        lyricsAutoScroll: value,
      ),
      LyricsProviderChanged(:final value) => state.copyWith(
        lyricsProviderPreference: value,
      ),
    };
    emit(next);
    if (event is TidalShiftChanged) {
      await AppDatabase.settingsStore.record(_tidalShiftKey).put(_database, {
        'value': next.tidalShiftSeconds,
      });
    }
  }
}
