// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lyrics_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(lyricsRepository)
final lyricsRepositoryProvider = LyricsRepositoryProvider._();

final class LyricsRepositoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<LyricsRepository>,
          LyricsRepository,
          FutureOr<LyricsRepository>
        >
    with $FutureModifier<LyricsRepository>, $FutureProvider<LyricsRepository> {
  LyricsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lyricsRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lyricsRepositoryHash();

  @$internal
  @override
  $FutureProviderElement<LyricsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<LyricsRepository> create(Ref ref) {
    return lyricsRepository(ref);
  }
}

String _$lyricsRepositoryHash() => r'3770e8e51ad1743738c37f13799b42ec49290bcb';

@ProviderFor(lyricsCacheStats)
final lyricsCacheStatsProvider = LyricsCacheStatsProvider._();

final class LyricsCacheStatsProvider
    extends
        $FunctionalProvider<
          AsyncValue<LyricsCacheStats>,
          LyricsCacheStats,
          FutureOr<LyricsCacheStats>
        >
    with $FutureModifier<LyricsCacheStats>, $FutureProvider<LyricsCacheStats> {
  LyricsCacheStatsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lyricsCacheStatsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lyricsCacheStatsHash();

  @$internal
  @override
  $FutureProviderElement<LyricsCacheStats> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<LyricsCacheStats> create(Ref ref) {
    return lyricsCacheStats(ref);
  }
}

String _$lyricsCacheStatsHash() => r'0a01939bd38979582cba82d54b7c45768d5e1c17';
