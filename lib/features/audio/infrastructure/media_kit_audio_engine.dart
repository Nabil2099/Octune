import 'dart:async';

import 'package:media_kit/media_kit.dart';

import '../domain/entities/octune_track.dart';

class MediaKitAudioEngine {
  MediaKitAudioEngine({Player? player}) : _player = player ?? Player();

  final Player _player;

  Stream<Duration> get positionStream => _player.stream.position;
  Stream<Duration> get bufferedPositionStream => _player.stream.buffer;
  Stream<Duration> get durationStream => _player.stream.duration;
  Stream<bool> get playingStream => _player.stream.playing;
  Stream<bool> get completedStream => _player.stream.completed;
  Stream<String> get errorStream => _player.stream.error;

  Future<void> openTrack(
    OctuneTrack track, {
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    final url = track.audioUrl;
    if (url == null || url.isEmpty) {
      throw StateError('Track "${track.title}" has no playable URL.');
    }

    await _player.open(
      Media(
        url,
        httpHeaders: track.httpHeaders,
        extras: {
          'id': track.id,
          'title': track.title,
          'artist': track.artist,
          'album': track.album,
          'artworkUrl': track.artworkUrl,
        },
      ),
      play: play,
    );
    if (initialPosition > Duration.zero) {
      await _player.seek(initialPosition);
    }
  }

  Future<void> play() => _player.play();

  Future<void> pause() => _player.pause();

  Future<void> stop() => _player.stop();

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setRate(double value) => _player.setRate(value);

  Future<void> setPitch(double value) => _player.setPitch(value);

  Future<void> dispose() => _player.dispose();
}
