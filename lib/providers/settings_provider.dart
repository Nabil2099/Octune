import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_provider.g.dart';

class AppSettingsState {
  const AppSettingsState({
    this.useDynamicColors = true,
    this.playbackSpeed = 1.0,
    this.playbackPitch = 1.0,
    this.virtualEqGain = 0.0,
    this.equalizerEnabled = true,
    this.lyricsEnabled = true,
    this.lyricsAutoScroll = true,
    this.lyricsProviderPreference = 'lrclib',
  });

  final bool useDynamicColors;
  final double playbackSpeed;
  final double playbackPitch;
  final double virtualEqGain;
  final bool equalizerEnabled;
  final bool lyricsEnabled;
  final bool lyricsAutoScroll;
  final String lyricsProviderPreference;

  AppSettingsState copyWith({
    bool? useDynamicColors,
    double? playbackSpeed,
    double? playbackPitch,
    double? virtualEqGain,
    bool? equalizerEnabled,
    bool? lyricsEnabled,
    bool? lyricsAutoScroll,
    String? lyricsProviderPreference,
  }) {
    return AppSettingsState(
      useDynamicColors: useDynamicColors ?? this.useDynamicColors,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      playbackPitch: playbackPitch ?? this.playbackPitch,
      virtualEqGain: virtualEqGain ?? this.virtualEqGain,
      equalizerEnabled: equalizerEnabled ?? this.equalizerEnabled,
      lyricsEnabled: lyricsEnabled ?? this.lyricsEnabled,
      lyricsAutoScroll: lyricsAutoScroll ?? this.lyricsAutoScroll,
      lyricsProviderPreference:
          lyricsProviderPreference ?? this.lyricsProviderPreference,
    );
  }
}

@Riverpod(keepAlive: true)
class AppSettings extends _$AppSettings {
  @override
  AppSettingsState build() => const AppSettingsState();

  void toggleDynamicColors(bool value) {
    state = state.copyWith(useDynamicColors: value);
  }

  void setPlaybackSpeed(double value) {
    state = state.copyWith(playbackSpeed: value);
  }

  void setPlaybackPitch(double value) {
    state = state.copyWith(playbackPitch: value);
  }

  void setVirtualEqGain(double value) {
    state = state.copyWith(virtualEqGain: value);
  }

  void toggleEqualizer(bool value) {
    state = state.copyWith(equalizerEnabled: value);
  }

  void toggleLyrics(bool value) {
    state = state.copyWith(lyricsEnabled: value);
  }

  void toggleLyricsAutoScroll(bool value) {
    state = state.copyWith(lyricsAutoScroll: value);
  }

  void setLyricsProviderPreference(String value) {
    state = state.copyWith(lyricsProviderPreference: value);
  }

  void resetPlaybackEffects() {
    state = state.copyWith(playbackSpeed: 1.0, playbackPitch: 1.0);
  }
}
