import '../../../core/state/command_result.dart';
import '../../../data/models/discovery.dart';
import '../../../data/models/song.dart';

sealed class DiscoveryEvent {
  const DiscoveryEvent();
}

final class DiscoveryStarted extends DiscoveryEvent {
  const DiscoveryStarted();
}

final class DiscoveryRefreshed extends DiscoveryEvent {
  const DiscoveryRefreshed({this.mode});
  final DiscoveryMode? mode;
}

final class TrackRadioRequested extends DiscoveryEvent {
  const TrackRadioRequested(this.song);
  final Song song;
}

final class MixtapeRequested extends DiscoveryEvent {
  const MixtapeRequested();
}

sealed class DiscoveryControlChanged extends DiscoveryEvent {
  const DiscoveryControlChanged();
}

final class DiscoveryNoveltyChanged extends DiscoveryControlChanged {
  const DiscoveryNoveltyChanged(this.value);
  final double value;
}

final class DiscoveryEnergyChanged extends DiscoveryControlChanged {
  const DiscoveryEnergyChanged(this.value);
  final double value;
}

final class DiscoveryVocalBiasChanged extends DiscoveryControlChanged {
  const DiscoveryVocalBiasChanged(this.value);
  final double value;
}

final class DiscoveryArtistToggled extends DiscoveryControlChanged {
  const DiscoveryArtistToggled(this.artist);
  final String artist;
}

enum DiscoveryFeedbackAction { like, toggleLike, skip, notInterested }

final class DiscoveryFeedbackRequested extends CommandResult<void>
    implements DiscoveryEvent {
  DiscoveryFeedbackRequested(this.song, this.action);
  final Song song;
  final DiscoveryFeedbackAction action;
}
