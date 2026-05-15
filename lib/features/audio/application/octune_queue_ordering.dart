import 'dart:math';

import '../domain/entities/octune_track.dart';

List<OctuneTrack> shuffledWithCurrentFirst(
  List<OctuneTrack> queue,
  OctuneTrack current, {
  Random? random,
}) {
  final remaining =
      queue
          .where((track) => track.queueIdentity != current.queueIdentity)
          .toList()
        ..shuffle(random);
  return [current, ...remaining];
}

int indexOfTrackIdentity(List<OctuneTrack> queue, String queueIdentity) {
  return queue.indexWhere((track) => track.queueIdentity == queueIdentity);
}

QueueReorderResult reorderPreservingCurrent({
  required List<OctuneTrack> queue,
  required int oldIndex,
  required int newIndex,
  required String currentIdentity,
}) {
  if (oldIndex < 0 || oldIndex >= queue.length) {
    return QueueReorderResult(queue: queue, currentIndex: -1);
  }
  var targetIndex = newIndex;
  if (targetIndex > oldIndex) targetIndex -= 1;
  if (targetIndex < 0 || targetIndex >= queue.length) {
    return QueueReorderResult(queue: queue, currentIndex: -1);
  }

  final updated = List<OctuneTrack>.from(queue);
  final moved = updated.removeAt(oldIndex);
  updated.insert(targetIndex, moved);
  return QueueReorderResult(
    queue: updated,
    currentIndex: indexOfTrackIdentity(updated, currentIdentity),
  );
}

class QueueReorderResult {
  const QueueReorderResult({required this.queue, required this.currentIndex});

  final List<OctuneTrack> queue;
  final int currentIndex;
}
