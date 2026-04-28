// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mixtape_feedback_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(mixtapeFeedbackRepository)
final mixtapeFeedbackRepositoryProvider = MixtapeFeedbackRepositoryProvider._();

final class MixtapeFeedbackRepositoryProvider
    extends
        $FunctionalProvider<
          MixtapeFeedbackRepository,
          MixtapeFeedbackRepository,
          MixtapeFeedbackRepository
        >
    with $Provider<MixtapeFeedbackRepository> {
  MixtapeFeedbackRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mixtapeFeedbackRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mixtapeFeedbackRepositoryHash();

  @$internal
  @override
  $ProviderElement<MixtapeFeedbackRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  MixtapeFeedbackRepository create(Ref ref) {
    return mixtapeFeedbackRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MixtapeFeedbackRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MixtapeFeedbackRepository>(value),
    );
  }
}

String _$mixtapeFeedbackRepositoryHash() =>
    r'c54b02e7965ffcc7b09c8d892382d70e388728e6';

@ProviderFor(mixtapeFeedback)
final mixtapeFeedbackProvider = MixtapeFeedbackProvider._();

final class MixtapeFeedbackProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MixtapeFeedbackEntity>>,
          List<MixtapeFeedbackEntity>,
          Stream<List<MixtapeFeedbackEntity>>
        >
    with
        $FutureModifier<List<MixtapeFeedbackEntity>>,
        $StreamProvider<List<MixtapeFeedbackEntity>> {
  MixtapeFeedbackProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mixtapeFeedbackProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mixtapeFeedbackHash();

  @$internal
  @override
  $StreamProviderElement<List<MixtapeFeedbackEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<MixtapeFeedbackEntity>> create(Ref ref) {
    return mixtapeFeedback(ref);
  }
}

String _$mixtapeFeedbackHash() => r'4dcfbe432102525793ffde67173937a6bde0d217';
