import '../../../core/state/command_result.dart';
import '../../../data/models/song.dart';

sealed class PlaylistsEvent {
  const PlaylistsEvent();
}

final class PlaylistsStarted extends PlaylistsEvent {
  const PlaylistsStarted();
}

final class PlaylistDetailsRequested extends PlaylistsEvent {
  const PlaylistDetailsRequested(this.id);
  final int id;
}

sealed class PlaylistMutation<T> extends CommandResult<T>
    implements PlaylistsEvent {}

final class PlaylistCreated extends PlaylistMutation<int> {
  PlaylistCreated(this.name);
  final String name;
}

final class PlaylistRenamed extends PlaylistMutation<void> {
  PlaylistRenamed(this.id, this.name);
  final int id;
  final String name;
}

final class PlaylistDeleted extends PlaylistMutation<void> {
  PlaylistDeleted(this.id);
  final int id;
}

final class PlaylistSongAdded extends PlaylistMutation<void> {
  PlaylistSongAdded(this.id, this.song, {this.allowDuplicate = false});
  final int id;
  final Song song;
  final bool allowDuplicate;
}

final class PlaylistSongRemoved extends PlaylistMutation<void> {
  PlaylistSongRemoved(this.id, this.songId);
  final int id;
  final int songId;
}

final class PlaylistReordered extends PlaylistMutation<void> {
  PlaylistReordered(this.id, List<int> songIds)
    : songIds = List.unmodifiable(songIds);
  final int id;
  final List<int> songIds;
}
