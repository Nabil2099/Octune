// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(playlists)
final playlistsProvider = PlaylistsProvider._();

final class PlaylistsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Playlist>>,
          List<Playlist>,
          Stream<List<Playlist>>
        >
    with $FutureModifier<List<Playlist>>, $StreamProvider<List<Playlist>> {
  PlaylistsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playlistsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playlistsHash();

  @$internal
  @override
  $StreamProviderElement<List<Playlist>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Playlist>> create(Ref ref) {
    return playlists(ref);
  }
}

String _$playlistsHash() => r'687a65470aaf7caae33a7bb4c531dcedb936b173';

@ProviderFor(playlistById)
final playlistByIdProvider = PlaylistByIdFamily._();

final class PlaylistByIdProvider
    extends
        $FunctionalProvider<
          AsyncValue<PlaylistScreenState?>,
          PlaylistScreenState?,
          FutureOr<PlaylistScreenState?>
        >
    with
        $FutureModifier<PlaylistScreenState?>,
        $FutureProvider<PlaylistScreenState?> {
  PlaylistByIdProvider._({
    required PlaylistByIdFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'playlistByIdProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$playlistByIdHash();

  @override
  String toString() {
    return r'playlistByIdProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<PlaylistScreenState?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<PlaylistScreenState?> create(Ref ref) {
    final argument = this.argument as int;
    return playlistById(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PlaylistByIdProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$playlistByIdHash() => r'9ff64636ddfd3f58025e5dd6416d33bed3843fe0';

final class PlaylistByIdFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<PlaylistScreenState?>, int> {
  PlaylistByIdFamily._()
    : super(
        retry: null,
        name: r'playlistByIdProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PlaylistByIdProvider call(int id) =>
      PlaylistByIdProvider._(argument: id, from: this);

  @override
  String toString() => r'playlistByIdProvider';
}

@ProviderFor(PlaylistMutations)
final playlistMutationsProvider = PlaylistMutationsProvider._();

final class PlaylistMutationsProvider
    extends $NotifierProvider<PlaylistMutations, AsyncValue<void>> {
  PlaylistMutationsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playlistMutationsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playlistMutationsHash();

  @$internal
  @override
  PlaylistMutations create() => PlaylistMutations();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<void> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<void>>(value),
    );
  }
}

String _$playlistMutationsHash() => r'11534f8ae9532e47ac2c8c14f69c78cfdc9b21da';

abstract class _$PlaylistMutations extends $Notifier<AsyncValue<void>> {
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
