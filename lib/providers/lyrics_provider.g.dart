// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lyrics_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(lyrics)
final lyricsProvider = LyricsFamily._();

final class LyricsProvider
    extends
        $FunctionalProvider<
          AsyncValue<LyricsEntry>,
          LyricsEntry,
          FutureOr<LyricsEntry>
        >
    with $FutureModifier<LyricsEntry>, $FutureProvider<LyricsEntry> {
  LyricsProvider._({
    required LyricsFamily super.from,
    required LyricsRequest super.argument,
  }) : super(
         retry: null,
         name: r'lyricsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$lyricsHash();

  @override
  String toString() {
    return r'lyricsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<LyricsEntry> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<LyricsEntry> create(Ref ref) {
    final argument = this.argument as LyricsRequest;
    return lyrics(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LyricsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$lyricsHash() => r'3e5140f8b0066f39f60ba6409d333c236860515e';

final class LyricsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<LyricsEntry>, LyricsRequest> {
  LyricsFamily._()
    : super(
        retry: null,
        name: r'lyricsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LyricsProvider call(LyricsRequest request) =>
      LyricsProvider._(argument: request, from: this);

  @override
  String toString() => r'lyricsProvider';
}

@ProviderFor(currentLyricLineIndex)
final currentLyricLineIndexProvider = CurrentLyricLineIndexFamily._();

final class CurrentLyricLineIndexProvider
    extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  CurrentLyricLineIndexProvider._({
    required CurrentLyricLineIndexFamily super.from,
    required (List<SyncedLyricLine>, Duration) super.argument,
  }) : super(
         retry: null,
         name: r'currentLyricLineIndexProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$currentLyricLineIndexHash();

  @override
  String toString() {
    return r'currentLyricLineIndexProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    final argument = this.argument as (List<SyncedLyricLine>, Duration);
    return currentLyricLineIndex(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CurrentLyricLineIndexProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$currentLyricLineIndexHash() =>
    r'0d55d1023e9696450cd6095100334ccb10e43448';

final class CurrentLyricLineIndexFamily extends $Family
    with $FunctionalFamilyOverride<int, (List<SyncedLyricLine>, Duration)> {
  CurrentLyricLineIndexFamily._()
    : super(
        retry: null,
        name: r'currentLyricLineIndexProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  CurrentLyricLineIndexProvider call(
    List<SyncedLyricLine> lines,
    Duration position,
  ) => CurrentLyricLineIndexProvider._(argument: (lines, position), from: this);

  @override
  String toString() => r'currentLyricLineIndexProvider';
}
