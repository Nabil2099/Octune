import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local/media_store/media_store_repo.dart';
import '../data/models/library_permission.dart';

final libraryPermissionProvider = FutureProvider<LibraryPermissionState>((ref) {
  return ref.watch(mediaStoreRepoProvider).permissionState();
});
