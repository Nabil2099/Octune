import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

class AudioServiceHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player;
  Future<void> Function(int index)? resolveAndSkipToQueueItem;
  Future<void> Function()? resolveAndSkipToNext;
  Future<void> Function()? resolveAndSkipToPrevious;
  bool _isReplacingQueue = false;

  AudioServiceHandler(this._player) {
    _notifyAudioHandlerAboutPlaybackEvents();
    _listenForDurationChanges();
    _listenForCurrentSongIndexChanges();
    _listenForSequenceStateChanges();
  }

  void _notifyAudioHandlerAboutPlaybackEvents() {
    _player.playbackEventStream.listen((PlaybackEvent event) {
      _broadcastPlaybackState(queueIndex: event.currentIndex);
    });
  }

  void _broadcastPlaybackState({int? queueIndex}) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 3],
        processingState:
            const {
              ProcessingState.idle: AudioProcessingState.idle,
              ProcessingState.loading: AudioProcessingState.loading,
              ProcessingState.buffering: AudioProcessingState.buffering,
              ProcessingState.ready: AudioProcessingState.ready,
              ProcessingState.completed: AudioProcessingState.completed,
            }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: queueIndex ?? _player.currentIndex,
      ),
    );
  }

  void _listenForDurationChanges() {
    _player.durationStream.listen((duration) {
      if (_isReplacingQueue) return;
      final currentSource = _player.sequenceState.currentSource;
      final oldMediaItem = currentSource?.tag as MediaItem?;
      final newQueue = List<MediaItem>.from(queue.value);
      if (oldMediaItem == null || newQueue.isEmpty) return;
      final newMediaItem = oldMediaItem.copyWith(duration: duration);
      final queueKey = oldMediaItem.extras?['queueKey'] as String?;
      final queueIndex = newQueue.indexWhere((item) {
        if (queueKey != null) return item.extras?['queueKey'] == queueKey;
        return item.id == oldMediaItem.id;
      });
      if (queueIndex != -1) {
        newQueue[queueIndex] = newMediaItem;
        queue.add(newQueue);
      }
      mediaItem.add(newMediaItem);
    });
  }

  void _listenForCurrentSongIndexChanges() {
    _player.currentIndexStream.listen((index) {
      if (_isReplacingQueue) return;
      if (index == null) return;
      final currentSource = _player.sequenceState.currentSource;
      final item = currentSource?.tag as MediaItem?;
      if (item == null) return;
      mediaItem.add(item);
    });
  }

  void _listenForSequenceStateChanges() {
    _player.sequenceStateStream.listen((SequenceState? sequenceState) {
      if (_isReplacingQueue) return;
      final sequence = sequenceState?.effectiveSequence;
      if (sequence == null || sequence.isEmpty) return;
      queue.add(sequence.map((source) => source.tag as MediaItem).toList());
    });
  }

  void beginQueueReplacement(
    List<MediaItem> pendingQueue, {
    MediaItem? pendingItem,
  }) {
    _isReplacingQueue = true;
    queue.add(pendingQueue);
    mediaItem.add(pendingItem);
  }

  void endQueueReplacement() {
    _isReplacingQueue = false;
    final sequence = _player.sequenceState.effectiveSequence;
    if (sequence.isNotEmpty) {
      queue.add(sequence.map((source) => source.tag as MediaItem).toList());
    }

    final item = _player.sequenceState.currentSource?.tag as MediaItem?;
    if (item != null) mediaItem.add(item);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToQueueItem(int index) async {
    if (resolveAndSkipToQueueItem != null) {
      return resolveAndSkipToQueueItem!(index);
    }
    return _player.seek(Duration.zero, index: index);
  }

  @override
  Future<void> skipToNext() async {
    if (resolveAndSkipToNext != null) return resolveAndSkipToNext!();
    return _player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    if (resolveAndSkipToPrevious != null) return resolveAndSkipToPrevious!();
    return _player.seekToPrevious();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    return super.stop();
  }
}
