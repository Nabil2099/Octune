// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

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

String _$audioHandlerHash() => r'f87342442573fb17601c50c68082a20586e7dcd4';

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

String _$audioQueueManagerHash() => r'dd42c8a9ccd42f41316690bb61e81bec3a440373';
