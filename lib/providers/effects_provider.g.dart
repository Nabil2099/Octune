// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'effects_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(audioEffects)
final audioEffectsProvider = AudioEffectsProvider._();

final class AudioEffectsProvider
    extends $FunctionalProvider<AudioEffects, AudioEffects, AudioEffects>
    with $Provider<AudioEffects> {
  AudioEffectsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioEffectsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioEffectsHash();

  @$internal
  @override
  $ProviderElement<AudioEffects> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AudioEffects create(Ref ref) {
    return audioEffects(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AudioEffects value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AudioEffects>(value),
    );
  }
}

String _$audioEffectsHash() => r'f3b5a33f289e42b7bb9688b115f242180204cefc';
