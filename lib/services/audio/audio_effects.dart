import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';

class AudioEffects {
  AudioEffects(this._player, this.equalizer);

  final AudioPlayer _player;
  final AndroidEqualizer equalizer;

  double _speed = 1.0;
  double _pitch = 1.0;
  double _virtualEqGain = 0.0;

  double get speed => _speed;
  double get pitch => _pitch;
  double get virtualEqGain => _virtualEqGain;
  bool get isEqualizerSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> setSpeed(double value) async {
    _speed = value;
    await _player.setSpeed(value);
  }

  Future<void> setPitch(double value) async {
    _pitch = value;
    await _player.setPitch(value);
  }

  Future<void> setVirtualEqGain(double value) async {
    _virtualEqGain = value;
    // On Android, we just use the first few bands as a proxy for virtual eq gain if needed,
    // but the real equalizer is exposed directly via the equalizer property.
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    if (isEqualizerSupported) {
      await equalizer.setEnabled(enabled);
    }
  }
}
