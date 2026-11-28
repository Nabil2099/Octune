sealed class DiagnosticsEvent {
  const DiagnosticsEvent();
}

final class BackendHealthRequested extends DiagnosticsEvent {
  const BackendHealthRequested();
}

final class BackendReadinessRequested extends DiagnosticsEvent {
  const BackendReadinessRequested();
}

final class LibraryPermissionChecked extends DiagnosticsEvent {
  const LibraryPermissionChecked();
}

final class LibraryPermissionRequested extends DiagnosticsEvent {
  const LibraryPermissionRequested();
}
