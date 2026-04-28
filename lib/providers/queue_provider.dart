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
  return ref.watch(audioPlayerProvider).currentIndexStream;
}
