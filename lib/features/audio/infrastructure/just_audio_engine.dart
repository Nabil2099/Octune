import 'dart:async';

import 'package:just_audio/just_audio.dart';

import '../domain/entities/octune_track.dart';

class JustAudioEngine {
  JustAudioEngine({AudioPlayer? player}) : _player = player ?? AudioPlayer() {
    _player.playbackEventStream.listen(
      (event) {},
      onError: (Object error) {
        _errorController.add(error.toString());
      },
    );
  }

  final AudioPlayer _player;
  final StreamController<String> _errorController = StreamController<String>.broadcast();

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration> get bufferedPositionStream => _player.bufferedPositionStream;
  
  Stream<Duration> get durationStream => _player.durationStream
      .map((d) => d ?? Duration.zero);
      
  Stream<bool> get playingStream => _player.playingStream;
  
  Stream<bool> get completedStream => _player.processingStateStream
      .map((state) => state == ProcessingState.completed);
      
  Stream<String> get errorStream => _errorController.stream;

  Future<void> openTrack(
    OctuneTrack track, {
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    final url = track.audioUrl;
    if (url == null || url.isEmpty) {
      throw StateError('Track "${track.title}" has no playable URL.');
    }

    final headers = track.httpHeaders;
    final source = AudioSource.uri(
      Uri.parse(url),
      headers: headers.map((k, v) => MapEntry(k, v.toString())),
    );

    await _player.setAudioSource(source, initialPosition: initialPosition);
    if (play) {
      unawaited(_player.play());
    }
  }

  Future<void> play() => _player.play();

  Future<void> pause() => _player.pause();

  Future<void> stop() => _player.stop();

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setVolume(double value) => _player.setVolume(value);

  Future<void> setRate(double value) => _player.setSpeed(value);

  Future<void> setPitch(double value) => _player.setPitch(value);

  Future<void> setAudioFilter(String filter) async {
    // Suppress as mpv-specific audio filter strings are not natively applicable in just_audio
  }

  Future<void> dispose() async {
    await _player.dispose();
    await _errorController.close();
  }
}
