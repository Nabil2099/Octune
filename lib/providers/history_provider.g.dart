// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'history_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(recentlyPlayedSongs)
final recentlyPlayedSongsProvider = RecentlyPlayedSongsProvider._();

final class RecentlyPlayedSongsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Song>>,
          List<Song>,
          Stream<List<Song>>
        >
    with $FutureModifier<List<Song>>, $StreamProvider<List<Song>> {
  RecentlyPlayedSongsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentlyPlayedSongsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentlyPlayedSongsHash();

  @$internal
  @override
  $StreamProviderElement<List<Song>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Song>> create(Ref ref) {
    return recentlyPlayedSongs(ref);
  }
}

String _$recentlyPlayedSongsHash() =>
    r'4387ad667789bfde9539c10c76f814cbf907950c';
