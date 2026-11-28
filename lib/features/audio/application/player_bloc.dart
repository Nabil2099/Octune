import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../data/repositories/mixtape_feedback_repository.dart';
import '../../../data/repositories/playlist_playback_state_repository.dart';
import '../../../services/audio/audio_effects.dart';
import '../../../services/audio/audio_queue_manager.dart';
import '../../downloads/application/smart_downloads_bloc.dart';
import '../../downloads/application/smart_downloads_event.dart';
import '../domain/enums/repeat_mode.dart';
import '../infrastructure/octune_audio_service_handler.dart';
import 'octune_queue_controller.dart';
import 'player_event.dart';
import 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc(
    this._queue,
    this._history,
    this._feedback,
    this._downloads,
    this._playlistPlayback, {
    Future<OctuneAudioServiceHandler> Function()? initializeBackgroundAudio,
  }) : super(const PlayerState()) {
    on<PlayerQueueChanged>(_onQueueChanged);
    on<PlayerNoticeChanged>((event, emit) {
      emit(
        state.copyWith(playbackError: event.message, isLoadingStream: false),
      );
    });
    on<PlayerCommand>(
      (event, emit) => event.completeWith(() => _runCommand(event)),
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    on<QueueMergeCommand>(
      (event, emit) => event.completeWith(
        () => switch (event) {
          QueuePlayNextRequested(:final song) => _queue.playNext(song),
          QueueAddRequested(:final song) => _queue.addToQueue(song),
          QueueAppendRequested(:final songs) => _queue.appendDedupedToQueue(
            songs,
          ),
        },
      ),
    );
    final engine = _queue.engine;
    _subscriptions.addAll([
      _queue.changes.listen((queue) => add(PlayerQueueChanged(queue))),
      engine.positionStream.listen(_queue.updatePosition),
      engine.bufferedPositionStream.listen(_queue.updateBufferedPosition),
      engine.durationStream.listen(_queue.updateDuration),
      engine.playingStream.listen(_queue.updatePlaying),
      engine.errorStream.listen(_queue.updateError),
      engine.completedStream.distinct().where((completed) => completed).listen((
        _,
      ) {
        unawaited(
          _queue.next(fromCompletion: true).catchError((Object error) {
            _showPlaybackError('Could not play the next track.');
          }),
        );
      }),
    ]);
    unawaited(
      _connectAudioService(
        initializeBackgroundAudio ?? _initializeAudioService,
      ),
    );
  }

  final OctuneQueueController _queue;
  late final effects = AudioEffects(_queue);
  final HistoryRepository _history;
  final MixtapeFeedbackRepository _feedback;
  final SmartDownloadsBloc _downloads;
  final PlaylistPlaybackStateRepository _playlistPlayback;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  OctuneAudioServiceHandler? _audioHandler;
  Timer? _errorTimer;
  bool _closing = false;

  Future<void> _runCommand(PlayerCommand event) => switch (event) {
    PlaySongRequested() => _playSong(
      event.song,
      event.queue,
      origin: event.origin,
      initialPosition: event.initialPosition,
      surfaceId: event.surfaceId,
    ),
    PlayRequested() => _queue.play(),
    PauseRequested() => _saveCurrentProgress().then((_) => _queue.pause()),
    TogglePlaybackRequested() => _togglePlayPause(),
    SeekRequested(:final position, :final play) =>
      play ? _queue.seekAndPlay(position) : _queue.seek(position),
    ReplayTrackRequested() => _queue.replayCurrent(),
    SkipNextRequested() => _skipNext(),
    SkipPreviousRequested() => _skipPrevious(),
    SkipToTrackRequested(:final index) => _skipToQueueIndex(index),
    ToggleShuffleRequested() => _queue.toggleShuffle(),
    CycleRepeatRequested() => _cycleRepeat(),
    SetPlaybackSpeedRequested(:final speed) => effects.setSpeed(speed),
    SetPlaybackPitchRequested(:final pitch) => effects.setPitch(pitch),
    ResetAudioEffectsRequested() => _resetAudioEffects(),
    SetEqualizerEnabledRequested(:final enabled) => effects.setEqualizerEnabled(
      enabled,
    ),
    SetEqualizerBandRequested(:final index, :final gain) => effects.setBand(
      index,
      gain,
    ),
    SetEqualizerBandsRequested() => effects.setBands(
      g60: event.g60,
      g230: event.g230,
      g910: event.g910,
      g4k: event.g4k,
      g14k: event.g14k,
    ),
    QueueRemoveRequested(:final index) => _queue.removeQueueItem(index),
    QueueMoveRequested(:final oldIndex, :final newIndex) => _queue
        .moveQueueItem(oldIndex, newIndex),
  };

  Future<void> _resetAudioEffects() async {
    await effects.setSpeed(1.0);
    await effects.setPitch(1.0);
  }

  PlaybackOrigin _origin = PlaybackOrigin.normal;
  DateTime? _songStartedAt;
  String? _lastRecordedEarlyExitToken;
  DateTime? _lastProgressSavedAt;

  Song? _currentSong;
  Duration _currentPosition = Duration.zero;
  Duration _currentTotal = Duration.zero;

  Future<void> _playSong(
    Song song,
    List<Song> queueSongs, {
    PlaybackOrigin origin = PlaybackOrigin.normal,
    Duration initialPosition = Duration.zero,
    String? surfaceId,
  }) async {
    if (surfaceId != null) {
      await _playlistPlayback.save(surfaceId: surfaceId, song: song);
    }
    final watch = Stopwatch()..start();
    _debugLog(
      'playSong start id=${song.id} title="${song.title}" queue=${queueSongs.length}',
    );
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded(
      nextSongIdentity: queueIdentityForSong(song),
    );
    _origin = origin;
    _songStartedAt = DateTime.now();
    try {
      final selectedIdentity = queueIdentityForSong(song);
      final index = queueSongs.indexWhere(
        (s) => queueIdentityForSong(s) == selectedIdentity,
      );
      await _queue.setSongQueue(
        queueSongs,
        startIndex: index == -1 ? 0 : index,
        initialPosition: initialPosition,
      );
      final playedSong = _queue.state.currentTrack?.toSong() ?? song;
      await _history.recordPlay(playedSong);
      if (!_downloads.isClosed) _downloads.add(CacheRecentlyPlayed(playedSong));
      _debugLog(
        'playSong done id=${playedSong.id} duration=${watch.elapsedMilliseconds}ms',
      );
    } catch (error) {
      _debugLog(
        'playSong fail id=${song.id} duration=${watch.elapsedMilliseconds}ms error=$error',
      );
      await _queue.stop();
    }
  }

  Future<void> _togglePlayPause() async {
    final queue = _queue.state;
    if (queue.isLoading) return;
    try {
      if (queue.isPlaying) {
        await _saveCurrentProgress();
        await _queue.pause();
      } else {
        await _queue.play();
      }
    } catch (_) {
      _showPlaybackError('Could not update playback.');
    }
  }

  Future<void> _skipNext() async {
    if (state.isLoadingStream) return;
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded();
    try {
      await _queue.next();
    } catch (_) {
      _showPlaybackError('Could not play the next track.');
    }
  }

  Future<void> _skipPrevious() async {
    if (state.isLoadingStream) return;
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded();
    try {
      await _queue.previous();
    } catch (_) {
      _showPlaybackError('Could not play the previous track.');
    }
  }

  Future<void> _skipToQueueIndex(int index) async {
    final queue = _queue.state;
    if (queue.isLoading ||
        index == queue.currentIndex ||
        index < 0 ||
        index >= queue.playQueue.length) {
      return;
    }
    await _saveCurrentProgress();
    await _recordMixtapeEarlyExitIfNeeded(
      nextSongIdentity: queue.playQueue[index].queueIdentity,
    );
    try {
      await _queue.skipToIndex(index);
    } catch (_) {
      _showPlaybackError('Could not play this queued track.');
    }
  }

  Future<void> _cycleRepeat() async {
    final current = _queue.state.repeatMode;
    final next = switch (current) {
      OctuneRepeatMode.off => OctuneRepeatMode.one,
      OctuneRepeatMode.one => OctuneRepeatMode.all,
      OctuneRepeatMode.all => OctuneRepeatMode.off,
    };
    await _queue.setRepeatMode(next);
  }

  void _onQueueChanged(PlayerQueueChanged event, Emitter<PlayerState> emit) {
    final next = event.queue;
    final previous = state.queue.currentTrack;
    final track = next.currentTrack;
    final changed = track?.queueIdentity != previous?.queueIdentity;
    if (changed) {
      _songStartedAt = track == null ? null : DateTime.now();
      if (track != null && !_downloads.isClosed) {
        _downloads.add(CacheRecentlyPlayed(track.toSong()));
      }
    }

    final song =
        changed || !identical(track, previous) ? track?.toSong() : state.song;
    _currentSong = song;
    _currentPosition = next.position;
    _currentTotal = next.duration ?? track?.duration ?? Duration.zero;
    emit(
      PlayerState(
        queue: next,
        song: song,
        position: next.position,
        total: _currentTotal,
        isPlaying: next.isPlaying,
        isShuffled: next.shuffleEnabled,
        repeat: _repeatModeFromQueue(next.repeatMode),
        isLoadingStream: next.isLoading,
        playbackError: next.error == null ? null : 'Could not play this track.',
        origin: _origin,
        songStartedAt: _songStartedAt,
      ),
    );
    _audioHandler?.sync(next);
  }

  static Future<OctuneAudioServiceHandler> _initializeAudioService() =>
      AudioService.init(
        builder: OctuneAudioServiceHandler.new,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.octune.app.channel.audio',
          androidNotificationChannelName: 'Octune Playback',
          androidNotificationOngoing: true,
        ),
      );

  Future<void> _connectAudioService(
    Future<OctuneAudioServiceHandler> Function() initialize,
  ) async {
    try {
      final handler = await initialize();
      if (_closing) return;
      _audioHandler = handler;
      handler.onPlayCommand = () => dispatch(PlayRequested());
      handler.onPauseCommand = () => dispatch(PauseRequested());
      handler.onNextCommand = () => dispatch(SkipNextRequested());
      handler.onPreviousCommand = () => dispatch(SkipPreviousRequested());
      handler.onSeekCommand = (position) => dispatch(SeekRequested(position));
      handler.onSkipToQueueItemCommand =
          (index) => dispatch(SkipToTrackRequested(index));
      handler.sync(_queue.state);
    } catch (error, stackTrace) {
      if (!_closing) addError(error, stackTrace);
    }
  }

  PlayerRepeatMode _repeatModeFromQueue(OctuneRepeatMode mode) {
    return switch (mode) {
      OctuneRepeatMode.off => PlayerRepeatMode.off,
      OctuneRepeatMode.one => PlayerRepeatMode.one,
      OctuneRepeatMode.all => PlayerRepeatMode.all,
    };
  }

  void _showPlaybackError(String message) {
    if (_closing) return;
    add(PlayerNoticeChanged(message));
    _errorTimer?.cancel();
    _errorTimer = Timer(const Duration(seconds: 4), () {
      if (!_closing) add(const PlayerNoticeChanged(null));
    });
  }

  @override
  Future<void> close() async {
    _closing = true;
    _errorTimer?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    final handler = _audioHandler;
    if (handler != null) {
      handler.onPlayCommand = null;
      handler.onPauseCommand = null;
      handler.onNextCommand = null;
      handler.onPreviousCommand = null;
      handler.onSeekCommand = null;
      handler.onSkipToQueueItemCommand = null;
    }
    await super.close();
    try {
      await _saveCurrentProgress();
    } finally {
      await _queue.close();
    }
  }

  Future<void> _recordMixtapeEarlyExitIfNeeded({
    String? nextSongIdentity,
  }) async {
    final current = state.song;
    if (current == null || !current.isYoutube) return;
    if (state.origin != PlaybackOrigin.mixtape) return;
    if (nextSongIdentity != null &&
        nextSongIdentity == queueIdentityForSong(current)) {
      return;
    }

    final startedAt = state.songStartedAt;
    final token = '${current.id}:${startedAt?.millisecondsSinceEpoch ?? 0}';
    if (_lastRecordedEarlyExitToken == token) return;

    final total = state.total > Duration.zero ? state.total : current.duration;
    final percentThreshold =
        total > Duration.zero
            ? Duration(milliseconds: (total.inMilliseconds * 0.35).round())
            : const Duration(seconds: 30);
    final threshold =
        percentThreshold < const Duration(seconds: 30)
            ? percentThreshold
            : const Duration(seconds: 30);

    if (state.position <= Duration.zero || state.position >= threshold) return;

    _lastRecordedEarlyExitToken = token;
    await _feedback.recordSkip(current);
  }

  Future<void> _saveCurrentProgress() async {
    final song = _currentSong;
    if (song == null || _currentPosition <= Duration.zero) return;
    final now = DateTime.now();
    if (_lastProgressSavedAt != null &&
        now.difference(_lastProgressSavedAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastProgressSavedAt = now;
    final total = _currentTotal > Duration.zero ? _currentTotal : song.duration;
    await _history.savePosition(song, _currentPosition, total);
  }

  void _debugLog(String message) {
    if (kDebugMode) debugPrint('[NowPlaying] $message');
  }
}
