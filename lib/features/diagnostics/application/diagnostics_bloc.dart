import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/local/media_store/media_store_repo.dart';
import '../../../data/repositories/backend_health_repository.dart';
import 'diagnostics_event.dart';
import 'diagnostics_state.dart';

class DiagnosticsBloc extends Bloc<DiagnosticsEvent, DiagnosticsState> {
  DiagnosticsBloc(this._backend, this._media)
    : super(const DiagnosticsState()) {
    on<BackendHealthRequested>((event, emit) async {
      final health = await LoadState.capture(_backend.checkHealth);
      if (!emit.isDone) emit(state.copyWith(health: health));
    });
    on<BackendReadinessRequested>((event, emit) async {
      emit(state.copyWith(readiness: const Loading()));
      final readiness = await LoadState.capture(_backend.runReadinessProbe);
      if (!emit.isDone) emit(state.copyWith(readiness: readiness));
    });
    on<LibraryPermissionChecked>((event, emit) async {
      final permission = await LoadState.capture(_media.permissionState);
      if (!emit.isDone) emit(state.copyWith(permission: permission));
    });
    on<LibraryPermissionRequested>((event, emit) async {
      if (!await _media.requestPermission()) await _media.openSystemSettings();
      if (!isClosed) add(const LibraryPermissionChecked());
    });
  }

  final BackendHealthRepository _backend;
  final MediaStoreRepo _media;
}
