import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:octune/core/state/command_result.dart';
import 'package:octune/data/models/song.dart';
import 'package:octune/data/repositories/history_repository.dart';
import 'package:octune/data/repositories/mixtape_feedback_repository.dart';
import 'package:octune/data/repositories/playlist_playback_state_repository.dart';
import 'package:octune/features/audio/application/octune_queue_controller.dart';
import 'package:octune/features/audio/application/player_bloc.dart';
import 'package:octune/features/audio/application/player_event.dart';
import 'package:octune/features/audio/domain/entities/octune_track.dart';
import 'package:octune/features/audio/infrastructure/just_audio_engine.dart';
import 'package:octune/features/audio/infrastructure/octune_audio_service_handler.dart';
import 'package:octune/features/audio/infrastructure/youtube_stream_resolver.dart';
import 'package:octune/features/downloads/application/smart_downloads_bloc.dart';
import 'package:octune/features/downloads/application/smart_downloads_event.dart';
import 'package:octune/services/cache/youtube_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'notification pause can run while the audio play future is pending',
    () async {
      final engine = _EngineFake();
      final handler = OctuneAudioServiceHandler();
      final player = _player(engine, handler);
      addTearDown(player.close);

      final song = _localSong('one');
      await player.dispatch(PlaySongRequested(song, [song]));
      expect(handler.mediaItem.value?.id, 'one');
      await handler.play().timeout(const Duration(seconds: 2));
      expect(engine.playback?.isCompleted, isFalse);
      final paused = player.stream.firstWhere((state) => !state.isPlaying);
      await handler.pause().timeout(const Duration(seconds: 2));
      await paused.timeout(const Duration(seconds: 2));
      expect(engine.playback?.isCompleted, isTrue);
      expect(player.state.isPlaying, isFalse);
    },
  );

  test(
    'engine completion advances and close detaches playback listeners',
    () async {
      final engine = _EngineFake();
      final handler = OctuneAudioServiceHandler();
      final player = _player(engine, handler);
      addTearDown(() async {
        if (!player.isClosed) await player.close();
      });

      final first = _localSong('one');
      final second = _localSong('two');
      await player.dispatch(PlaySongRequested(first, [first, second]));
      final nextTrack = player.stream.firstWhere(
        (state) => state.song?.id == 'two',
      );
      engine.completion.add(true);
      await nextTrack.timeout(const Duration(seconds: 2));
      expect(handler.mediaItem.value?.id, 'two');

      await player.close();
      expect(engine.completion.hasListener, isFalse);
      expect(engine.disposed, isTrue);
      expect(handler.onPlayCommand, isNull);
      expect(handler.onSkipToQueueItemCommand, isNull);
    },
  );
}

PlayerBloc _player(_EngineFake engine, OctuneAudioServiceHandler handler) {
  final queue = OctuneQueueController(
    engine,
    _UnusedCache(),
    _UnusedResolver(),
    () => 0,
  );
  return PlayerBloc(
    queue,
    _HistoryFake(),
    _UnusedFeedback(),
    _DownloadsFake(),
    _UnusedPlaylistPlayback(),
    initializeBackgroundAudio: () async => handler,
  );
}

Song _localSong(String id) => Song(
  id: id,
  title: id,
  artist: 'Artist',
  album: 'Album',
  source: SongSource.local,
  duration: const Duration(minutes: 2),
  localPath: '/music/$id.mp3',
);

class _EngineFake extends Fake implements JustAudioEngine {
  final completion = StreamController<bool>.broadcast();
  final playing = StreamController<bool>.broadcast();
  Completer<void>? playback;
  bool disposed = false;

  @override
  Stream<Duration> get positionStream => const Stream.empty();

  @override
  Stream<Duration> get bufferedPositionStream => const Stream.empty();

  @override
  Stream<Duration> get durationStream => const Stream.empty();

  @override
  Stream<bool> get playingStream => playing.stream;

  @override
  Stream<bool> get completedStream => completion.stream;

  @override
  Stream<String> get errorStream => const Stream.empty();

  @override
  Future<void> openTrack(
    OctuneTrack track, {
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    playing.add(play);
  }

  @override
  Future<void> play() {
    playback = Completer<void>();
    return playback!.future;
  }

  @override
  Future<void> pause() async {
    playback?.complete();
    playing.add(false);
  }

  @override
  Future<void> setVolume(double value) async {}

  @override
  Future<void> dispose() async {
    disposed = true;
    await completion.close();
    await playing.close();
  }
}

class _HistoryFake extends Fake implements HistoryRepository {
  @override
  Future<void> recordPlay(Song song) async {}
}

class _DownloadsFake extends Fake implements SmartDownloadsBloc {
  @override
  bool get isClosed => false;

  @override
  void add(SmartDownloadsEvent event) {}
}

class _UnusedResolver extends Fake implements YoutubeStreamResolver {}

class _UnusedCache extends Fake implements YoutubeCacheService {}

class _UnusedFeedback extends Fake implements MixtapeFeedbackRepository {}

class _UnusedPlaylistPlayback extends Fake
    implements PlaylistPlaybackStateRepository {}
