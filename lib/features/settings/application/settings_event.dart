sealed class SettingsEvent {
  const SettingsEvent();
}

final class DynamicColorsChanged extends SettingsEvent {
  const DynamicColorsChanged(this.value);
  final bool value;
}

final class PlaybackSpeedChanged extends SettingsEvent {
  const PlaybackSpeedChanged(this.value);
  final double value;
}

final class PlaybackPitchChanged extends SettingsEvent {
  const PlaybackPitchChanged(this.value);
  final double value;
}

final class VirtualEqGainChanged extends SettingsEvent {
  const VirtualEqGainChanged(this.value);
  final double value;
}

final class EqualizerEnabledChanged extends SettingsEvent {
  const EqualizerEnabledChanged(this.value);
  final bool value;
}

final class LyricsEnabledChanged extends SettingsEvent {
  const LyricsEnabledChanged(this.value);
  final bool value;
}

final class LyricsAutoScrollChanged extends SettingsEvent {
  const LyricsAutoScrollChanged(this.value);
  final bool value;
}

final class LyricsProviderChanged extends SettingsEvent {
  const LyricsProviderChanged(this.value);
  final String value;
}

final class TidalShiftChanged extends SettingsEvent {
  const TidalShiftChanged(this.seconds);
  final int seconds;
}

final class SettingsStarted extends SettingsEvent {
  const SettingsStarted();
}

final class PlaybackEffectsReset extends SettingsEvent {
  const PlaybackEffectsReset();
}
