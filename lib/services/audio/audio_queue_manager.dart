import '../../data/models/song.dart';
import '../../features/audio/application/octune_queue_controller.dart';
import '../../features/audio/application/queue_merge_result.dart';

String queueIdentityForSong(Song song) {
  if (song.isYoutube) return 'youtube:${song.youtubeId ?? song.id}';
  return 'local:${song.localPath ?? song.id}';
}

class AudioQueueManager {
  const AudioQueueManager(this._controller);

  final OctuneQueueController _controller;

  Future<int?> loadQueue(
    List<Song> songs, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
  }) async {
    await _controller.setSongQueue(
      songs,
      startIndex: initialIndex,
      initialPosition: initialPosition,
    );
    return _controller.currentIndex;
  }

  Future<void> skipToIndex(int index) => _controller.skipToIndex(index);

  Future<QueueMergeResult> playNext(Song song) => _controller.playNext(song);

  Future<QueueMergeResult> addToQueue(Song song) =>
      _controller.addToQueue(song);

  Future<QueueMergeResult> appendDedupedToQueue(List<Song> songs) {
    return _controller.appendDedupedToQueue(songs);
  }

  Future<void> skipNext() => _controller.next();

  Future<void> skipPrevious() => _controller.previous();

  Future<void> setShuffleEnabled(bool enabled) {
    return enabled ? _controller.enableShuffle() : _controller.disableShuffle();
  }

  Future<void> removeQueueItem(int index) => _controller.removeQueueItem(index);

  Future<void> moveQueueItem(int oldIndex, int newIndex) {
    return _controller.moveQueueItem(oldIndex, newIndex);
  }
}
