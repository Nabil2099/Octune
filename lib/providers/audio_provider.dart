import 'package:audio_service/audio_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/audio/application/octune_queue_controller.dart';
import '../features/audio/infrastructure/octune_audio_service_handler.dart';
import '../services/audio/audio_queue_manager.dart';

part 'audio_provider.g.dart';

@Riverpod(keepAlive: true)
Future<AudioHandler> audioHandler(Ref ref) async {
  final handler = await AudioService.init(
    builder: OctuneAudioServiceHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.octune.app.channel.audio',
      androidNotificationChannelName: 'Octune Playback',
      androidNotificationOngoing: true,
    ),
  );
  handler.onPlayCommand =
      () => ref.read(octuneQueueControllerProvider.notifier).play();
  handler.onPauseCommand =
      () => ref.read(octuneQueueControllerProvider.notifier).pause();
  handler.onNextCommand =
      () => ref.read(octuneQueueControllerProvider.notifier).next();
  handler.onPreviousCommand =
      () => ref.read(octuneQueueControllerProvider.notifier).previous();
  handler.onSeekCommand =
      (position) =>
          ref.read(octuneQueueControllerProvider.notifier).seek(position);
  handler.onSkipToQueueItemCommand =
      (index) =>
          ref.read(octuneQueueControllerProvider.notifier).skipToIndex(index);
  return handler;
}

@Riverpod(keepAlive: true)
Future<AudioQueueManager> audioQueueManager(Ref ref) async {
  return AudioQueueManager(ref.watch(octuneQueueControllerProvider.notifier));
}
