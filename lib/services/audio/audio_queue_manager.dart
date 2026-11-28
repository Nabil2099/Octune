import '../../data/models/song.dart';

String queueIdentityForSong(Song song) {
  if (song.isYoutube) return 'youtube:${song.youtubeId ?? song.id}';
  return 'local:${song.localPath ?? song.id}';
}
