import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/audio/application/octune_queue_controller.dart';
import '../features/audio/domain/entities/octune_track.dart';

part 'queue_provider.g.dart';

@riverpod
List<OctuneTrack> queueItems(Ref ref) {
  return ref.watch(octuneQueueControllerProvider).playQueue;
}

@riverpod
int? currentQueueIndex(Ref ref) {
  final index = ref.watch(octuneQueueControllerProvider).currentIndex;
  return index == -1 ? null : index;
}
