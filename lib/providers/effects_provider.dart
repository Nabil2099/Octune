import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/audio/audio_effects.dart';
import 'audio_provider.dart';

part 'effects_provider.g.dart';

@Riverpod(keepAlive: true)
AudioEffects audioEffects(Ref ref) {
  final player = ref.watch(audioPlayerProvider);
  final equalizer = ref.watch(androidEqualizerProvider);
  return AudioEffects(player, equalizer);
}
