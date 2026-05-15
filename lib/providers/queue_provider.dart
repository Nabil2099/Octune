import 'package:audio_service/audio_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'audio_provider.dart';

part 'queue_provider.g.dart';

@riverpod
Stream<List<MediaItem>> queueItems(Ref ref) async* {
  final handler = await ref.watch(audioHandlerProvider.future);
  yield* handler.queue;
}

@riverpod
Stream<int?> currentQueueIndex(Ref ref) {
  final player = ref.watch(audioPlayerProvider);
  return player.sequenceStateStream.map((sequenceState) {
    final currentSource = sequenceState.currentSource;
    final effectiveSequence = sequenceState.effectiveSequence;
    if (currentSource == null || effectiveSequence.isEmpty) return null;
    final currentQueueKey =
        (currentSource.tag as MediaItem?)?.extras?['queueKey'] as String?;
    return effectiveSequence.indexWhere((source) {
      if (identical(source, currentSource)) return true;
      if (currentQueueKey == null) return false;
      final item = source.tag as MediaItem?;
      return item?.extras?['queueKey'] == currentQueueKey;
    });
  });
}
