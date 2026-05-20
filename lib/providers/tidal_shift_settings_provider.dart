import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sembast/sembast.dart';

import '../data/local/database/app_database.dart';

const defaultTidalShiftSeconds = 2;
const _tidalShiftSettingsKey = 'tidal_shift_transition_seconds';

@visibleForTesting
int sanitizeTidalShiftSeconds(int? seconds) {
  return switch (seconds) {
    0 || 2 || 5 => seconds!,
    _ => defaultTidalShiftSeconds,
  };
}

final tidalShiftSettingsProvider =
    AsyncNotifierProvider<TidalShiftSettings, int>(TidalShiftSettings.new);

class TidalShiftSettings extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final db = await AppDatabase.getInstance();
    final raw = await AppDatabase.settingsStore
        .record(_tidalShiftSettingsKey)
        .get(db);
    return sanitizeTidalShiftSeconds(raw?['value'] as int?);
  }

  Future<void> setSeconds(int seconds) async {
    final next = sanitizeTidalShiftSeconds(seconds);
    state = AsyncData(next);
    final db = await AppDatabase.getInstance();
    await AppDatabase.settingsStore.record(_tidalShiftSettingsKey).put(db, {
      'value': next,
    });
  }
}
