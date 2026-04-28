class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.dateCreated,
    this.imagePath,
    this.systemType,
    this.songIds = const [],
  });

  final int id;
  final String name;
  final DateTime dateCreated;
  final String? imagePath;
  final String? systemType;
  final List<int> songIds;

  bool get isSystem => systemType != null && systemType!.isNotEmpty;
}
