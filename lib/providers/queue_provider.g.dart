// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'queue_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(queueItems)
final queueItemsProvider = QueueItemsProvider._();

final class QueueItemsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaItem>>,
          List<MediaItem>,
          Stream<List<MediaItem>>
        >
    with $FutureModifier<List<MediaItem>>, $StreamProvider<List<MediaItem>> {
  QueueItemsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'queueItemsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$queueItemsHash();

  @$internal
  @override
  $StreamProviderElement<List<MediaItem>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<MediaItem>> create(Ref ref) {
    return queueItems(ref);
  }
}

String _$queueItemsHash() => r'84a30ba9110fc46aada8fcccbb0ccca56ffbaa0c';

@ProviderFor(currentQueueIndex)
final currentQueueIndexProvider = CurrentQueueIndexProvider._();

final class CurrentQueueIndexProvider
    extends $FunctionalProvider<AsyncValue<int?>, int?, Stream<int?>>
    with $FutureModifier<int?>, $StreamProvider<int?> {
  CurrentQueueIndexProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentQueueIndexProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentQueueIndexHash();

  @$internal
  @override
  $StreamProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<int?> create(Ref ref) {
    return currentQueueIndex(ref);
  }
}

String _$currentQueueIndexHash() => r'15744f80e168e76031b6e99fb83783dfb7e8d535';
