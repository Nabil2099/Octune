import '../../../core/state/command_result.dart';
import '../../../data/models/song.dart';
import 'library_state.dart';

sealed class LibraryEvent {
  const LibraryEvent();
}

final class LibraryStarted extends LibraryEvent {
  const LibraryStarted();
}

final class DeviceLibrarySyncRequested extends LibraryEvent {
  const DeviceLibrarySyncRequested();
}

final class LibrarySortChanged extends LibraryEvent {
  const LibrarySortChanged(this.option);
  final LibrarySortOption option;
}

final class FavoriteToggled extends CommandResult<void>
    implements LibraryEvent {
  FavoriteToggled(this.song);
  final Song song;
}

final class SmartPlaylistsRequested extends LibraryEvent {
  const SmartPlaylistsRequested();
}
