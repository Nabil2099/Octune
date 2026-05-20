import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../models/library_permission.dart';

part 'media_store_repo.g.dart';

class MediaStoreRepo {
  final OnAudioQuery _audioQuery = OnAudioQuery();

  Future<bool> requestPermission() async {
    return await _audioQuery.permissionsRequest();
  }

  Future<LibraryPermissionState> permissionState() async {
    final granted = await _audioQuery.permissionsStatus();
    return LibraryPermissionState(
      status:
          granted
              ? LibraryPermissionStatus.granted
              : LibraryPermissionStatus.denied,
    );
  }

  Future<bool> openSystemSettings() {
    return openAppSettings();
  }

  Future<List<SongModel>> getLocalSongs() async {
    final hasPermission = await _audioQuery.permissionsStatus();
    if (!hasPermission) {
      final granted = await _audioQuery.permissionsRequest();
      if (!granted) return [];
    }

    return await _audioQuery.querySongs(
      sortType: SongSortType.TITLE,
      orderType: OrderType.ASC_OR_SMALLER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );
  }
}

@riverpod
MediaStoreRepo mediaStoreRepo(Ref ref) => MediaStoreRepo();
