import 'package:equatable/equatable.dart';

import '../../../core/state/load_state.dart';
import '../../../data/local/database/mixtape_feedback_entity.dart';
import '../../../data/models/discovery.dart';
import '../../../services/ml/recommendation_engine.dart';

final class DiscoveryControlsState extends Equatable {
  const DiscoveryControlsState({
    this.novelty = 0.65,
    this.energy = 0.5,
    this.vocalBias = 0.0,
    this.avoidArtists = const [],
  });

  final double novelty;
  final double energy;
  final double vocalBias;
  final List<String> avoidArtists;

  @override
  List<Object?> get props => [novelty, energy, vocalBias, avoidArtists];

  DiscoveryControlsState copyWith({
    double? novelty,
    double? energy,
    double? vocalBias,
    List<String>? avoidArtists,
  }) {
    return DiscoveryControlsState(
      novelty: novelty ?? this.novelty,
      energy: energy ?? this.energy,
      vocalBias: vocalBias ?? this.vocalBias,
      avoidArtists:
          avoidArtists == null
              ? this.avoidArtists
              : List.unmodifiable(avoidArtists),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'novelty': novelty,
      'energy': energy,
      'vocalBias': vocalBias,
      'avoidArtists': avoidArtists,
    };
  }

  factory DiscoveryControlsState.fromMap(Map<String, Object?> map) {
    return DiscoveryControlsState(
      novelty: _clampUnit(map['novelty']),
      energy: _clampUnit(map['energy']),
      vocalBias: _clampSigned(map['vocalBias']),
      avoidArtists: List.unmodifiable(
        (map['avoidArtists'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .map((artist) => artist.trim())
            .where((artist) => artist.isNotEmpty),
      ),
    );
  }

  static double _clampUnit(Object? value) {
    final number = value is num ? value.toDouble() : 0.5;
    return number.clamp(0.0, 1.0);
  }

  static double _clampSigned(Object? value) {
    final number = value is num ? value.toDouble() : 0.0;
    return number.clamp(-1.0, 1.0);
  }
}

final class DiscoveryState extends Equatable {
  const DiscoveryState({
    this.mode = DiscoveryMode.freshFinds,
    this.controls = const Loading(),
    this.dashboard = const Loaded(DiscoveryResponse.empty()),
    this.feedback = const Loaded([]),
    this.radio = const {},
    this.mixtape = const Loaded([]),
  });

  final DiscoveryMode mode;
  final LoadState<DiscoveryControlsState> controls;
  final LoadState<DiscoveryResponse> dashboard;
  final LoadState<List<MixtapeFeedbackEntity>> feedback;
  final Map<String, LoadState<DiscoveryResponse>> radio;
  final LoadState<List<Recommendation>> mixtape;

  LoadState<DiscoveryResponse> radioFor(String id) =>
      radio[id] ?? const Loading();

  DiscoveryState copyWith({
    DiscoveryMode? mode,
    LoadState<DiscoveryControlsState>? controls,
    LoadState<DiscoveryResponse>? dashboard,
    LoadState<List<MixtapeFeedbackEntity>>? feedback,
    Map<String, LoadState<DiscoveryResponse>>? radio,
    LoadState<List<Recommendation>>? mixtape,
  }) => DiscoveryState(
    mode: mode ?? this.mode,
    controls: controls ?? this.controls,
    dashboard: dashboard ?? this.dashboard,
    feedback: feedback ?? this.feedback,
    radio: radio ?? this.radio,
    mixtape: mixtape ?? this.mixtape,
  );

  @override
  List<Object?> get props => [
    mode,
    controls,
    dashboard,
    feedback,
    radio,
    mixtape,
  ];
}
