// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'song_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(songRepository)
final songRepositoryProvider = SongRepositoryProvider._();

final class SongRepositoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<SongRepository>,
          SongRepository,
          FutureOr<SongRepository>
        >
    with $FutureModifier<SongRepository>, $FutureProvider<SongRepository> {
  SongRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'songRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$songRepositoryHash();

  @$internal
  @override
  $FutureProviderElement<SongRepository> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SongRepository> create(Ref ref) {
    return songRepository(ref);
  }
}

String _$songRepositoryHash() => r'd7025ac21e4f87141c5efbb6f621415bc2a14ca8';
