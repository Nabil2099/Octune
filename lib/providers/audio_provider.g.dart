// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(androidEqualizer)
final androidEqualizerProvider = AndroidEqualizerProvider._();

final class AndroidEqualizerProvider
    extends
        $FunctionalProvider<
          AndroidEqualizer,
          AndroidEqualizer,
          AndroidEqualizer
        >
    with $Provider<AndroidEqualizer> {
  AndroidEqualizerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'androidEqualizerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$androidEqualizerHash();

  @$internal
  @override
  $ProviderElement<AndroidEqualizer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AndroidEqualizer create(Ref ref) {
    return androidEqualizer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AndroidEqualizer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AndroidEqualizer>(value),
    );
  }
}

String _$androidEqualizerHash() => r'db10a4d14e6e40017f59a6a7d62fe2ea90a9075b';

@ProviderFor(audioPlayer)
final audioPlayerProvider = AudioPlayerProvider._();

final class AudioPlayerProvider
    extends $FunctionalProvider<AudioPlayer, AudioPlayer, AudioPlayer>
    with $Provider<AudioPlayer> {
  AudioPlayerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioPlayerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioPlayerHash();

  @$internal
  @override
  $ProviderElement<AudioPlayer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AudioPlayer create(Ref ref) {
    return audioPlayer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AudioPlayer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AudioPlayer>(value),
    );
  }
}

String _$audioPlayerHash() => r'50cf4ccf7fdb0b9bbdd2df0eb185836ed28ac0c0';

@ProviderFor(audioHandler)
final audioHandlerProvider = AudioHandlerProvider._();

final class AudioHandlerProvider
    extends
        $FunctionalProvider<
          AsyncValue<AudioHandler>,
          AudioHandler,
          FutureOr<AudioHandler>
        >
    with $FutureModifier<AudioHandler>, $FutureProvider<AudioHandler> {
  AudioHandlerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioHandlerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioHandlerHash();

  @$internal
  @override
  $FutureProviderElement<AudioHandler> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AudioHandler> create(Ref ref) {
    return audioHandler(ref);
  }
}

String _$audioHandlerHash() => r'5a30128f7825000c870aeade92680bb2d7019db3';

@ProviderFor(audioQueueManager)
final audioQueueManagerProvider = AudioQueueManagerProvider._();

final class AudioQueueManagerProvider
    extends
        $FunctionalProvider<
          AsyncValue<AudioQueueManager>,
          AudioQueueManager,
          FutureOr<AudioQueueManager>
        >
    with
        $FutureModifier<AudioQueueManager>,
        $FutureProvider<AudioQueueManager> {
  AudioQueueManagerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioQueueManagerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioQueueManagerHash();

  @$internal
  @override
  $FutureProviderElement<AudioQueueManager> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AudioQueueManager> create(Ref ref) {
    return audioQueueManager(ref);
  }
}

String _$audioQueueManagerHash() => r'a13baecebb9ed389a7b88518a773540312dbe633';
