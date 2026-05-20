import 'song.dart';

enum DiscoveryMode {
  mixtape,
  freshFinds,
  deepCuts,
  sameVibe,
  trackRadio;

  String get apiValue {
    return switch (this) {
      DiscoveryMode.mixtape => 'mixtape',
      DiscoveryMode.freshFinds => 'fresh_finds',
      DiscoveryMode.deepCuts => 'deep_cuts',
      DiscoveryMode.sameVibe => 'same_vibe',
      DiscoveryMode.trackRadio => 'track_radio',
    };
  }

  String get label {
    return switch (this) {
      DiscoveryMode.mixtape => 'Mixtape',
      DiscoveryMode.freshFinds => 'Fresh Finds',
      DiscoveryMode.deepCuts => 'Deep Cuts',
      DiscoveryMode.sameVibe => 'Same Vibe',
      DiscoveryMode.trackRadio => 'Track Radio',
    };
  }

  factory DiscoveryMode.fromApi(String value) {
    return switch (value) {
      'fresh_finds' => DiscoveryMode.freshFinds,
      'deep_cuts' => DiscoveryMode.deepCuts,
      'same_vibe' => DiscoveryMode.sameVibe,
      'track_radio' => DiscoveryMode.trackRadio,
      _ => DiscoveryMode.mixtape,
    };
  }
}

class DiscoveryResponse {
  const DiscoveryResponse({
    required this.model,
    required this.mode,
    required this.sections,
  });

  final String model;
  final DiscoveryMode mode;
  final List<DiscoverySection> sections;

  List<Song> get allSongs =>
      sections
          .expand((section) => section.items.map((item) => item.song))
          .toList();

  const DiscoveryResponse.empty()
    : model = '',
      mode = DiscoveryMode.mixtape,
      sections = const [];
}

class DiscoverySection {
  const DiscoverySection({
    required this.id,
    required this.title,
    this.subtitle,
    required this.items,
  });

  final String id;
  final String title;
  final String? subtitle;
  final List<DiscoveryItem> items;
}

class DiscoveryItem {
  const DiscoveryItem({
    required this.song,
    required this.score,
    required this.reason,
    this.sourceSeedId,
    this.badges = const [],
    this.explanation = const {},
  });

  final Song song;
  final double score;
  final String reason;
  final String? sourceSeedId;
  final List<String> badges;
  final Map<String, Object?> explanation;
}
