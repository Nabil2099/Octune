import '../../data/models/song.dart';

class Recommendation {
  const Recommendation({
    required this.song,
    required this.score,
    required this.reason,
  });

  final Song song;
  final double score;
  final String reason;
}
