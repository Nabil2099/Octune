import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:octune/data/models/song.dart';
import 'package:octune/features/audio/application/octune_queue_ordering.dart';
import 'package:octune/features/audio/domain/entities/octune_track.dart';

void main() {
  group('Octune queue ordering', () {
    test('shuffle keeps current track first and preserves all items once', () {
      final tracks = [_track('a'), _track('b'), _track('c'), _track('d')];
      final shuffled = shuffledWithCurrentFirst(
        tracks,
        tracks[2],
        random: Random(1),
      );

      expect(shuffled.first.id, 'c');
      expect(shuffled.map((track) => track.id).toSet(), {'a', 'b', 'c', 'd'});
      expect(shuffled.length, tracks.length);
    });

    test('reorder preserves current track identity and recalculates index', () {
      final tracks = [_track('a'), _track('b'), _track('c'), _track('d')];
      final result = reorderPreservingCurrent(
        queue: tracks,
        oldIndex: 3,
        newIndex: 1,
        currentIdentity: tracks[1].queueIdentity,
      );

      expect(result.queue.map((track) => track.id), ['a', 'd', 'b', 'c']);
      expect(result.currentIndex, 2);
    });

    test('identity lookup tracks YouTube songs by video id', () {
      final tracks = [_track('a'), _track('b')];

      expect(indexOfTrackIdentity(tracks, 'youtube:b'), 1);
    });
  });
}

OctuneTrack _track(String id) {
  return OctuneTrack(
    id: id,
    title: 'Song $id',
    artist: 'Artist',
    album: 'Album',
    source: SongSource.youtube,
    duration: const Duration(minutes: 3),
    youtubeId: id,
  );
}
