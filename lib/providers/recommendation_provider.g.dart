// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recommendation_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(MusicRecommendations)
final musicRecommendationsProvider = MusicRecommendationsProvider._();

final class MusicRecommendationsProvider
    extends $AsyncNotifierProvider<MusicRecommendations, List<Recommendation>> {
  MusicRecommendationsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'musicRecommendationsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$musicRecommendationsHash();

  @$internal
  @override
  MusicRecommendations create() => MusicRecommendations();
}

String _$musicRecommendationsHash() =>
    r'cfbb5287cc08eaafc1b82298d576bbbd3dd6cf80';

abstract class _$MusicRecommendations
    extends $AsyncNotifier<List<Recommendation>> {
  FutureOr<List<Recommendation>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<Recommendation>>, List<Recommendation>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<Recommendation>>,
                List<Recommendation>
              >,
              AsyncValue<List<Recommendation>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
