import '../../features/audio/application/octune_queue_controller.dart';

class AudioEffects {
  AudioEffects(this._controller);

  final OctuneQueueController _controller;

  double _speed = 1.0;
  double _pitch = 1.0;

  bool _eqEnabled = true;
  double _gain60 = 0.0;
  double _gain230 = 0.0;
  double _gain910 = 0.0;
  double _gain4k = 0.0;
  double _gain14k = 0.0;

  double get speed => _speed;
  double get pitch => _pitch;
  bool get eqEnabled => _eqEnabled;
  double get gain60 => _gain60;
  double get gain230 => _gain230;
  double get gain910 => _gain910;
  double get gain4k => _gain4k;
  double get gain14k => _gain14k;
  bool get isEqualizerSupported => false;

  Future<void> setSpeed(double value) async {
    _speed = value;
    await _controller.setSpeed(value);
  }

  Future<void> setPitch(double value) async {
    _pitch = value;
    await _controller.setPitch(value);
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    _eqEnabled = enabled;
    await _updateFilters();
  }

  Future<void> setBands({
    required double g60,
    required double g230,
    required double g910,
    required double g4k,
    required double g14k,
  }) async {
    _gain60 = g60.clamp(-12.0, 12.0);
    _gain230 = g230.clamp(-12.0, 12.0);
    _gain910 = g910.clamp(-12.0, 12.0);
    _gain4k = g4k.clamp(-12.0, 12.0);
    _gain14k = g14k.clamp(-12.0, 12.0);
    await _updateFilters();
  }

  Future<void> setBand(int bandIndex, double gain) async {
    final clamped = gain.clamp(-12.0, 12.0);
    switch (bandIndex) {
      case 0:
        _gain60 = clamped;
      case 1:
        _gain230 = clamped;
      case 2:
        _gain910 = clamped;
      case 3:
        _gain4k = clamped;
      case 4:
        _gain14k = clamped;
    }
    await _updateFilters();
  }

  Future<void> _updateFilters() async {
    if (!_eqEnabled) {
      await _controller.setAudioFilter('');
      return;
    }

    final filter = [
      'equalizer=f=60:width_type=h:width=40:g=$_gain60',
      'equalizer=f=230:width_type=h:width=150:g=$_gain230',
      'equalizer=f=910:width_type=h:width=600:g=$_gain910',
      'equalizer=f=4000:width_type=h:width=2500:g=$_gain4k',
      'equalizer=f=14000:width_type=h:width=9000:g=$_gain14k',
    ].join(',');

    await _controller.setAudioFilter(filter);
  }
}
