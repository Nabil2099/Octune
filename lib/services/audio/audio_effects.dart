import '../../features/audio/application/octune_queue_controller.dart';

class AudioEffects {
  AudioEffects(this._controller);

  final OctuneQueueController _controller;

  double _speed = 1.0;
  double _pitch = 1.0;

  double get speed => _speed;
  double get pitch => _pitch;
  bool get isEqualizerSupported => false;

  Future<void> setSpeed(double value) async {
    _speed = value;
    await _controller.setSpeed(value);
  }

  Future<void> setPitch(double value) async {
    _pitch = value;
    await _controller.setPitch(value);
  }

  Future<void> setVirtualEqGain(double value) async {}

  Future<void> setEqualizerEnabled(bool enabled) async {}
}
