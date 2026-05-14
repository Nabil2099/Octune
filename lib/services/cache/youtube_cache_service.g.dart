// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'youtube_cache_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(youtubeCacheService)
final youtubeCacheServiceProvider = YoutubeCacheServiceProvider._();

final class YoutubeCacheServiceProvider
    extends
        $FunctionalProvider<
          AsyncValue<YoutubeCacheService>,
          YoutubeCacheService,
          FutureOr<YoutubeCacheService>
        >
    with
        $FutureModifier<YoutubeCacheService>,
        $FutureProvider<YoutubeCacheService> {
  YoutubeCacheServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'youtubeCacheServiceProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$youtubeCacheServiceHash();

  @$internal
  @override
  $FutureProviderElement<YoutubeCacheService> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<YoutubeCacheService> create(Ref ref) {
    return youtubeCacheService(ref);
  }
}

String _$youtubeCacheServiceHash() =>
    r'f62c116d125c40bbdeee8199b7149960e0c68f4c';

@ProviderFor(youtubeCacheStats)
final youtubeCacheStatsProvider = YoutubeCacheStatsProvider._();

final class YoutubeCacheStatsProvider
    extends
        $FunctionalProvider<
          AsyncValue<YoutubeCacheStats>,
          YoutubeCacheStats,
          Stream<YoutubeCacheStats>
        >
    with
        $FutureModifier<YoutubeCacheStats>,
        $StreamProvider<YoutubeCacheStats> {
  YoutubeCacheStatsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'youtubeCacheStatsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$youtubeCacheStatsHash();

  @$internal
  @override
  $StreamProviderElement<YoutubeCacheStats> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<YoutubeCacheStats> create(Ref ref) {
    return youtubeCacheStats(ref);
  }
}

String _$youtubeCacheStatsHash() => r'69fe13404912aef4ae1a08dea75faf976e7a26e0';

@ProviderFor(youtubeDownloadState)
final youtubeDownloadStateProvider = YoutubeDownloadStateProvider._();

final class YoutubeDownloadStateProvider
    extends
        $FunctionalProvider<
          AsyncValue<YoutubeDownloadState>,
          YoutubeDownloadState,
          Stream<YoutubeDownloadState>
        >
    with
        $FutureModifier<YoutubeDownloadState>,
        $StreamProvider<YoutubeDownloadState> {
  YoutubeDownloadStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'youtubeDownloadStateProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$youtubeDownloadStateHash();

  @$internal
  @override
  $StreamProviderElement<YoutubeDownloadState> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<YoutubeDownloadState> create(Ref ref) {
    return youtubeDownloadState(ref);
  }
}

String _$youtubeDownloadStateHash() =>
    r'ea1b7533a39d2f21c78d3fedfffcc8eafbbc155c';
