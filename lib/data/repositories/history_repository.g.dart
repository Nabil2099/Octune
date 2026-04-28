// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'history_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(historyRepository)
final historyRepositoryProvider = HistoryRepositoryProvider._();

final class HistoryRepositoryProvider
    extends
        $FunctionalProvider<
          HistoryRepository,
          HistoryRepository,
          HistoryRepository
        >
    with $Provider<HistoryRepository> {
  HistoryRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'historyRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$historyRepositoryHash();

  @$internal
  @override
  $ProviderElement<HistoryRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HistoryRepository create(Ref ref) {
    return historyRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HistoryRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HistoryRepository>(value),
    );
  }
}

String _$historyRepositoryHash() => r'7446382c942e76e3857d68aebdc8b180325f4384';

@ProviderFor(continueListening)
final continueListeningProvider = ContinueListeningProvider._();

final class ContinueListeningProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ContinueListeningItem>>,
          List<ContinueListeningItem>,
          Stream<List<ContinueListeningItem>>
        >
    with
        $FutureModifier<List<ContinueListeningItem>>,
        $StreamProvider<List<ContinueListeningItem>> {
  ContinueListeningProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'continueListeningProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$continueListeningHash();

  @$internal
  @override
  $StreamProviderElement<List<ContinueListeningItem>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<ContinueListeningItem>> create(Ref ref) {
    return continueListening(ref);
  }
}

String _$continueListeningHash() => r'c0ed73a96ae7649d030ff1fadf2cc1e0b7e3357b';
