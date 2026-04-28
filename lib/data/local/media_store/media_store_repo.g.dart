// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media_store_repo.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(mediaStoreRepo)
final mediaStoreRepoProvider = MediaStoreRepoProvider._();

final class MediaStoreRepoProvider
    extends $FunctionalProvider<MediaStoreRepo, MediaStoreRepo, MediaStoreRepo>
    with $Provider<MediaStoreRepo> {
  MediaStoreRepoProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mediaStoreRepoProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mediaStoreRepoHash();

  @$internal
  @override
  $ProviderElement<MediaStoreRepo> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MediaStoreRepo create(Ref ref) {
    return mediaStoreRepo(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MediaStoreRepo value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MediaStoreRepo>(value),
    );
  }
}

String _$mediaStoreRepoHash() => r'73bdd7f86da77e87235f49176f6b2a854ea83b05';
