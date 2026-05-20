enum LibraryPermissionStatus { granted, denied }

class LibraryPermissionState {
  const LibraryPermissionState({required this.status});

  final LibraryPermissionStatus status;

  bool get isGranted => status == LibraryPermissionStatus.granted;
}
