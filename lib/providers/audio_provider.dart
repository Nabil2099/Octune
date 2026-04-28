import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/audio/audio_service_handler.dart';
import '../services/audio/audio_queue_manager.dart';
import '../services/cache/youtube_cache_service.dart';
import '../data/youtube/api_client.dart';
import 'youtube_provider.dart';

part 'audio_provider.g.dart';

@Riverpod(keepAlive: true)
AndroidEqualizer androidEqualizer(Ref ref) {
  return AndroidEqualizer();
}

@Riverpod(keepAlive: true)
AudioPlayer audioPlayer(Ref ref) {
  final equalizer = ref.watch(androidEqualizerProvider);
  final androidEffects =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? [equalizer]
          : <AndroidAudioEffect>[];

  return AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: androidEffects),
  );
}

@Riverpod(keepAlive: true)
Future<AudioHandler> audioHandler(Ref ref) async {
  final player = ref.watch(audioPlayerProvider);
  return await AudioService.init(
    builder: () => AudioServiceHandler(player),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.octune.app.channel.audio',
      androidNotificationChannelName: 'Octune Playback',
      androidNotificationOngoing: true,
    ),
  );
}

@Riverpod(keepAlive: true)
Future<AudioQueueManager> audioQueueManager(Ref ref) async {
  final player = ref.watch(audioPlayerProvider);
  final handler = await ref.watch(audioHandlerProvider.future);
  final ytRepo = ref.watch(ytStreamRepoProvider);
  final apiClient = ref.watch(apiClientProvider);
  final cacheService = await ref.watch(youtubeCacheServiceProvider.future);
  return AudioQueueManager(player, handler, ytRepo, apiClient, cacheService);
}
