// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'song_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(localSongs)
final localSongsProvider = LocalSongsProvider._();

final class LocalSongsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Song>>,
          List<Song>,
          Stream<List<Song>>
        >
    with $FutureModifier<List<Song>>, $StreamProvider<List<Song>> {
  LocalSongsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localSongsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localSongsHash();

  @$internal
  @override
  $StreamProviderElement<List<Song>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Song>> create(Ref ref) {
    return localSongs(ref);
  }
}

String _$localSongsHash() => r'a6756d2444492dab2ff205ed830beb24570c9dd8';

@ProviderFor(favoriteSongs)
final favoriteSongsProvider = FavoriteSongsProvider._();

final class FavoriteSongsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Song>>,
          List<Song>,
          Stream<List<Song>>
        >
    with $FutureModifier<List<Song>>, $StreamProvider<List<Song>> {
  FavoriteSongsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favoriteSongsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favoriteSongsHash();

  @$internal
  @override
  $StreamProviderElement<List<Song>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Song>> create(Ref ref) {
    return favoriteSongs(ref);
  }
}

String _$favoriteSongsHash() => r'52829ef5ca7db9ae4e2b2726d3e039e8a01de53b';

@ProviderFor(SongSyncNotifier)
final songSyncProvider = SongSyncNotifierProvider._();

final class SongSyncNotifierProvider
    extends $NotifierProvider<SongSyncNotifier, AsyncValue<void>> {
  SongSyncNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'songSyncProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$songSyncNotifierHash();

  @$internal
  @override
  SongSyncNotifier create() => SongSyncNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<void> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<void>>(value),
    );
  }
}

String _$songSyncNotifierHash() => r'3217edc5feb6ce3d9c860c12c5f0584c9166dd98';

abstract class _$SongSyncNotifier extends $Notifier<AsyncValue<void>> {
  AsyncValue<void> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<void>, AsyncValue<void>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<void>, AsyncValue<void>>,
              AsyncValue<void>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
