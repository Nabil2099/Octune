// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'youtube_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ytStreamRepo)
final ytStreamRepoProvider = YtStreamRepoProvider._();

final class YtStreamRepoProvider
    extends $FunctionalProvider<YtStreamRepo, YtStreamRepo, YtStreamRepo>
    with $Provider<YtStreamRepo> {
  YtStreamRepoProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ytStreamRepoProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ytStreamRepoHash();

  @$internal
  @override
  $ProviderElement<YtStreamRepo> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  YtStreamRepo create(Ref ref) {
    return ytStreamRepo(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(YtStreamRepo value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<YtStreamRepo>(value),
    );
  }
}

String _$ytStreamRepoHash() => r'2646d3c281cacbb990327779e33580bf9942740d';

@ProviderFor(ytSearchRepo)
final ytSearchRepoProvider = YtSearchRepoProvider._();

final class YtSearchRepoProvider
    extends $FunctionalProvider<YtSearchRepo, YtSearchRepo, YtSearchRepo>
    with $Provider<YtSearchRepo> {
  YtSearchRepoProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ytSearchRepoProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ytSearchRepoHash();

  @$internal
  @override
  $ProviderElement<YtSearchRepo> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  YtSearchRepo create(Ref ref) {
    return ytSearchRepo(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(YtSearchRepo value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<YtSearchRepo>(value),
    );
  }
}

String _$ytSearchRepoHash() => r'c9e581bea27b309da0317bc263d5616bc3430d53';
