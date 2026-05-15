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
          List<OctuneTrack>,
          List<OctuneTrack>,
          List<OctuneTrack>
        >
    with $Provider<List<OctuneTrack>> {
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
  $ProviderElement<List<OctuneTrack>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<OctuneTrack> create(Ref ref) {
    return queueItems(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<OctuneTrack> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<OctuneTrack>>(value),
    );
  }
}

String _$queueItemsHash() => r'f7bf171668330545d6132bd0849f3b9aaf671515';

@ProviderFor(currentQueueIndex)
final currentQueueIndexProvider = CurrentQueueIndexProvider._();

final class CurrentQueueIndexProvider
    extends $FunctionalProvider<int?, int?, int?>
    with $Provider<int?> {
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
  $ProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int? create(Ref ref) {
    return currentQueueIndex(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }
}

String _$currentQueueIndexHash() => r'1d6da483f3fdeb30f7ccb504c80b6a6ed2ca0c1f';
