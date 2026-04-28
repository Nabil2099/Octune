class PlaylistEntity {
  static const localSongsSystemType = 'localSongs';

  PlaylistEntity({
    required this.id,
    required this.name,
    required this.dateCreated,
    this.imagePath,
    this.systemType,
    List<int>? songIds,
  }) : songIds = songIds ?? <int>[];

  final int id;
  String name;
  int dateCreated;
  String? imagePath;
  String? systemType;
  List<int> songIds;

  bool get isSystem => systemType != null && systemType!.isNotEmpty;

  Map<String, Object?> toMap() {
    return {
      'name': name,
      'dateCreated': dateCreated,
      'imagePath': imagePath,
      'systemType': systemType,
      'songIds': songIds,
    };
  }

  factory PlaylistEntity.fromMap(int id, Map<String, Object?> map) {
    final rawSongIds = map['songIds'];
    return PlaylistEntity(
      id: id,
      name: map['name'] as String? ?? 'Untitled playlist',
      dateCreated:
          map['dateCreated'] as int? ?? DateTime.now().millisecondsSinceEpoch,
      imagePath: map['imagePath'] as String?,
      systemType: map['systemType'] as String?,
      songIds:
          rawSongIds is List
              ? rawSongIds.whereType<num>().map((id) => id.toInt()).toList()
              : <int>[],
    );
  }
}
