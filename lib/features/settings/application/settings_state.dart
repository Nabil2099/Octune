import 'package:equatable/equatable.dart';

const defaultTidalShiftSeconds = 2;

int sanitizeTidalShiftSeconds(int? seconds) {
  return switch (seconds) {
    0 || 2 || 5 => seconds!,
    _ => defaultTidalShiftSeconds,
  };
}

final class AppSettingsState extends Equatable {
  const AppSettingsState({
    this.tidalShiftSeconds = defaultTidalShiftSeconds,
    this.useDynamicColors = true,
    this.playbackSpeed = 1.0,
    this.playbackPitch = 1.0,
    this.virtualEqGain = 0.0,
    this.equalizerEnabled = true,
    this.lyricsEnabled = true,
    this.lyricsAutoScroll = true,
    this.lyricsProviderPreference = 'lrclib',
  });

  final int tidalShiftSeconds;
  final bool useDynamicColors;
  final double playbackSpeed;
  final double playbackPitch;
  final double virtualEqGain;
  final bool equalizerEnabled;
  final bool lyricsEnabled;
  final bool lyricsAutoScroll;
  final String lyricsProviderPreference;

  @override
  List<Object?> get props => [
    tidalShiftSeconds,
    useDynamicColors,
    playbackSpeed,
    playbackPitch,
    virtualEqGain,
    equalizerEnabled,
    lyricsEnabled,
    lyricsAutoScroll,
    lyricsProviderPreference,
  ];

  AppSettingsState copyWith({
    int? tidalShiftSeconds,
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
      tidalShiftSeconds: tidalShiftSeconds ?? this.tidalShiftSeconds,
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
