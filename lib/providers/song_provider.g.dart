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

@ProviderFor(songsByAlbum)
final songsByAlbumProvider = SongsByAlbumFamily._();

final class SongsByAlbumProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Song>>,
          List<Song>,
          FutureOr<List<Song>>
        >
    with $FutureModifier<List<Song>>, $FutureProvider<List<Song>> {
  SongsByAlbumProvider._({
    required SongsByAlbumFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'songsByAlbumProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$songsByAlbumHash();

  @override
  String toString() {
    return r'songsByAlbumProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<Song>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Song>> create(Ref ref) {
    final argument = this.argument as String;
    return songsByAlbum(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SongsByAlbumProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$songsByAlbumHash() => r'433934a79077f3cf4b00c170ce7bdbe666236abb';

final class SongsByAlbumFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<Song>>, String> {
  SongsByAlbumFamily._()
    : super(
        retry: null,
        name: r'songsByAlbumProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  SongsByAlbumProvider call(String album) =>
      SongsByAlbumProvider._(argument: album, from: this);

  @override
  String toString() => r'songsByAlbumProvider';
}

@ProviderFor(songsByArtist)
final songsByArtistProvider = SongsByArtistFamily._();

final class SongsByArtistProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Song>>,
          List<Song>,
          FutureOr<List<Song>>
        >
    with $FutureModifier<List<Song>>, $FutureProvider<List<Song>> {
  SongsByArtistProvider._({
    required SongsByArtistFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'songsByArtistProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$songsByArtistHash();

  @override
  String toString() {
    return r'songsByArtistProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<Song>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Song>> create(Ref ref) {
    final argument = this.argument as String;
    return songsByArtist(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SongsByArtistProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$songsByArtistHash() => r'0ad506ba0534f900d17e1f4d403a39e3e513592f';

final class SongsByArtistFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<Song>>, String> {
  SongsByArtistFamily._()
    : super(
        retry: null,
        name: r'songsByArtistProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  SongsByArtistProvider call(String artist) =>
      SongsByArtistProvider._(argument: artist, from: this);

  @override
  String toString() => r'songsByArtistProvider';
}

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
        isAutoDispose: false,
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

String _$songSyncNotifierHash() => r'24e7d12ee340693f89302c2e79c8c09cae8818ed';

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
