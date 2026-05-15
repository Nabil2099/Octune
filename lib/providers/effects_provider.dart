import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/audio/audio_effects.dart';
import '../features/audio/application/octune_queue_controller.dart';

part 'effects_provider.g.dart';

@Riverpod(keepAlive: true)
AudioEffects audioEffects(Ref ref) {
  return AudioEffects(ref.watch(octuneQueueControllerProvider.notifier));
}
