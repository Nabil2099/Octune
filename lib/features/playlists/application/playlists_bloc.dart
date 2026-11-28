import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/repositories/playlist_repository.dart';
import 'playlists_event.dart';
import 'playlists_state.dart';

class PlaylistsBloc extends Bloc<PlaylistsEvent, PlaylistsState> {
  PlaylistsBloc(this._repository) : super(const PlaylistsState()) {
    on<PlaylistsStarted>(
      (event, emit) => emit.forEach(
        _repository.watchAll(),
        onData:
            (items) => state.copyWith(items: Loaded(List.unmodifiable(items))),
        onError:
            (error, stack) => state.copyWith(items: LoadFailed(error, stack)),
      ),
    );
    on<PlaylistDetailsRequested>((event, emit) => _loadDetail(event.id, emit));
    on<PlaylistMutation<dynamic>>(
      _onMutation,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final PlaylistRepository _repository;
  final _loadVersions = <int, int>{};

  Future<void> _loadDetail(int id, Emitter<PlaylistsState> emit) async {
    final version = _loadVersions.update(
      id,
      (version) => version + 1,
      ifAbsent: () => 1,
    );
    final detail = await LoadState.capture(() => _repository.getById(id));
    if (!emit.isDone && _loadVersions[id] == version) {
      emit(
        state.copyWith(
          details: Map.unmodifiable({...state.details, id: detail}),
        ),
      );
    }
  }

  Future<void> _onMutation(
    PlaylistMutation<dynamic> event,
    Emitter<PlaylistsState> emit,
  ) async {
    if (event is PlaylistCreated) {
      await event.completeWith(() => _repository.create(event.name));
      return;
    }
    final id = switch (event) {
      PlaylistRenamed(:final id) ||
      PlaylistDeleted(:final id) ||
      PlaylistSongAdded(:final id) ||
      PlaylistSongRemoved(:final id) ||
      PlaylistReordered(:final id) => id,
      PlaylistCreated() =>
        throw StateError('Creation has no existing playlist ID'),
    };
    await event.completeWith(() async {
      switch (event) {
        case PlaylistRenamed(:final name):
          await _repository.rename(id, name);
        case PlaylistDeleted():
          await _repository.delete(id);
        case PlaylistSongAdded(:final song, :final allowDuplicate):
          await _repository.addSongModel(
            id,
            song,
            allowDuplicate: allowDuplicate,
          );
        case PlaylistSongRemoved(:final songId):
          await _repository.removeSong(id, songId);
        case PlaylistReordered(:final songIds):
          await _repository.reorderSongs(id, songIds);
        case PlaylistCreated():
          break;
      }
      if (state.details.containsKey(id)) await _loadDetail(id, emit);
    });
  }
}
