import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/backend_health.dart';
import '../../../data/models/library_permission.dart';
import '../../../data/repositories/backend_health_repository.dart';

final class DiagnosticsState extends Equatable {
  const DiagnosticsState({
    this.health = const Loading(),
    this.readiness = const Loading(),
    this.permission = const Loading(),
  });

  final LoadState<BackendHealth> health;
  final LoadState<BackendReadiness> readiness;
  final LoadState<LibraryPermissionState> permission;

  DiagnosticsState copyWith({
    LoadState<BackendHealth>? health,
    LoadState<BackendReadiness>? readiness,
    LoadState<LibraryPermissionState>? permission,
  }) => DiagnosticsState(
    health: health ?? this.health,
    readiness: readiness ?? this.readiness,
    permission: permission ?? this.permission,
  );

  @override
  List<Object?> get props => [health, readiness, permission];
}
