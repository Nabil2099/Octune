// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'now_playing_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(NowPlayingNotifier)
final nowPlayingProvider = NowPlayingNotifierProvider._();

final class NowPlayingNotifierProvider
    extends $NotifierProvider<NowPlayingNotifier, NowPlayingState> {
  NowPlayingNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nowPlayingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nowPlayingNotifierHash();

  @$internal
  @override
  NowPlayingNotifier create() => NowPlayingNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NowPlayingState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NowPlayingState>(value),
    );
  }
}

String _$nowPlayingNotifierHash() =>
    r'3250fba204299049a8ff722b7d84807740536a00';

abstract class _$NowPlayingNotifier extends $Notifier<NowPlayingState> {
  NowPlayingState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<NowPlayingState, NowPlayingState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<NowPlayingState, NowPlayingState>,
              NowPlayingState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
