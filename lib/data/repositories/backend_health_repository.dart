import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/backend_health.dart';
import '../models/discovery.dart';
import '../models/song.dart';
import '../youtube/api_client.dart';

final backendHealthRepositoryProvider = Provider<BackendHealthRepository>((
  ref,
) {
  return BackendHealthRepository(ref.watch(apiClientProvider));
});

final backendHealthProvider = FutureProvider<BackendHealth>((ref) {
  return ref.watch(backendHealthRepositoryProvider).checkHealth();
});

final backendReadinessProvider = FutureProvider<BackendReadiness>((ref) {
  return ref.watch(backendHealthRepositoryProvider).runReadinessProbe();
});

class BackendHealthRepository {
  const BackendHealthRepository(this._client);

  final ApiClient _client;

  Future<BackendHealth> checkHealth() async {
    final data = await _client.get('/health');
    return BackendHealth.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<BackendReadiness> runReadinessProbe() async {
    final healthWatch = Stopwatch()..start();
    final health = await checkHealth();
    final healthMs = healthWatch.elapsedMilliseconds;

    final searchWatch = Stopwatch()..start();
    await _client.get('/search', queryParameters: {'q': 'octune', 'limit': 1});
    final searchMs = searchWatch.elapsedMilliseconds;

    final discoveryWatch = Stopwatch()..start();
    await _client.post(
      '/discovery',
      data: {
        'mode': DiscoveryMode.mixtape.apiValue,
        'seeds': [
          {
            'id': 'dQw4w9WgXcQ',
            'title': 'Health Check',
            'artist': 'Diagnostics',
            'album': 'YouTube Music',
            'duration_ms': 180000,
            'source': SongSource.youtube.name,
            'youtube_id': 'dQw4w9WgXcQ',
          },
        ],
        'limit': 1,
        'filters': {'novelty': 0.5},
      },
    );
    final discoveryMs = discoveryWatch.elapsedMilliseconds;

    return BackendReadiness(
      health: health,
      healthMs: healthMs,
      searchMs: searchMs,
      discoveryMs: discoveryMs,
    );
  }
}

class BackendReadiness {
  const BackendReadiness({
    required this.health,
    required this.healthMs,
    required this.searchMs,
    required this.discoveryMs,
  });

  final BackendHealth health;
  final int healthMs;
  final int searchMs;
  final int discoveryMs;
}
