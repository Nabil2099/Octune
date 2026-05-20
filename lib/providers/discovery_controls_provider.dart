import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sembast/sembast.dart';

import '../data/local/database/app_database.dart';

const _discoveryControlsKey = 'discovery_controls';

class DiscoveryControlsState {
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
      avoidArtists: avoidArtists ?? this.avoidArtists,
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
      avoidArtists:
          (map['avoidArtists'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .map((artist) => artist.trim())
              .where((artist) => artist.isNotEmpty)
              .toList(),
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

final discoveryControlsProvider =
    AsyncNotifierProvider<DiscoveryControls, DiscoveryControlsState>(
      DiscoveryControls.new,
    );

class DiscoveryControls extends AsyncNotifier<DiscoveryControlsState> {
  @override
  Future<DiscoveryControlsState> build() async {
    final db = await AppDatabase.getInstance();
    final raw = await AppDatabase.settingsStore
        .record(_discoveryControlsKey)
        .get(db);
    if (raw == null) return const DiscoveryControlsState();
    return DiscoveryControlsState.fromMap(raw);
  }

  Future<void> setNovelty(double value) {
    return _update((current) => current.copyWith(novelty: value));
  }

  Future<void> setEnergy(double value) {
    return _update((current) => current.copyWith(energy: value));
  }

  Future<void> setVocalBias(double value) {
    return _update((current) => current.copyWith(vocalBias: value));
  }

  Future<void> toggleAvoidArtist(String artist) {
    final normalized = artist.trim();
    if (normalized.isEmpty) return Future.value();
    return _update((current) {
      final next = [...current.avoidArtists];
      final existingIndex = next.indexWhere(
        (item) => item.toLowerCase() == normalized.toLowerCase(),
      );
      if (existingIndex >= 0) {
        next.removeAt(existingIndex);
      } else {
        next.add(normalized);
      }
      return current.copyWith(avoidArtists: next.take(12).toList());
    });
  }

  Future<void> _update(
    DiscoveryControlsState Function(DiscoveryControlsState current) update,
  ) async {
    final current = state.value ?? const DiscoveryControlsState();
    final next = update(current);
    state = AsyncData(next);
    final db = await AppDatabase.getInstance();
    await AppDatabase.settingsStore
        .record(_discoveryControlsKey)
        .put(db, next.toMap());
  }
}
