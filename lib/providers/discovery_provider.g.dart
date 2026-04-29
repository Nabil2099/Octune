// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'discovery_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(DiscoveryModeSelection)
final discoveryModeSelectionProvider = DiscoveryModeSelectionProvider._();

final class DiscoveryModeSelectionProvider
    extends $NotifierProvider<DiscoveryModeSelection, DiscoveryMode> {
  DiscoveryModeSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoveryModeSelectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoveryModeSelectionHash();

  @$internal
  @override
  DiscoveryModeSelection create() => DiscoveryModeSelection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DiscoveryMode value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DiscoveryMode>(value),
    );
  }
}

String _$discoveryModeSelectionHash() =>
    r'403eb797283840c31e8004c76053009150d7063a';

abstract class _$DiscoveryModeSelection extends $Notifier<DiscoveryMode> {
  DiscoveryMode build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<DiscoveryMode, DiscoveryMode>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DiscoveryMode, DiscoveryMode>,
              DiscoveryMode,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(DiscoveryDashboard)
final discoveryDashboardProvider = DiscoveryDashboardProvider._();

final class DiscoveryDashboardProvider
    extends $AsyncNotifierProvider<DiscoveryDashboard, DiscoveryResponse> {
  DiscoveryDashboardProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'discoveryDashboardProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$discoveryDashboardHash();

  @$internal
  @override
  DiscoveryDashboard create() => DiscoveryDashboard();
}

String _$discoveryDashboardHash() =>
    r'3b487c273cd025cc9935540f3bb08a6bfce1058f';

abstract class _$DiscoveryDashboard extends $AsyncNotifier<DiscoveryResponse> {
  FutureOr<DiscoveryResponse> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<DiscoveryResponse>, DiscoveryResponse>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<DiscoveryResponse>, DiscoveryResponse>,
              AsyncValue<DiscoveryResponse>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(trackRadio)
final trackRadioProvider = TrackRadioFamily._();

final class TrackRadioProvider
    extends
        $FunctionalProvider<
          AsyncValue<DiscoveryResponse>,
          DiscoveryResponse,
          FutureOr<DiscoveryResponse>
        >
    with
        $FutureModifier<DiscoveryResponse>,
        $FutureProvider<DiscoveryResponse> {
  TrackRadioProvider._({
    required TrackRadioFamily super.from,
    required Song super.argument,
  }) : super(
         retry: null,
         name: r'trackRadioProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$trackRadioHash();

  @override
  String toString() {
    return r'trackRadioProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<DiscoveryResponse> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DiscoveryResponse> create(Ref ref) {
    final argument = this.argument as Song;
    return trackRadio(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TrackRadioProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$trackRadioHash() => r'98bd6377413288daaf9e3b96f1c5aa9efcad5e92';

final class TrackRadioFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<DiscoveryResponse>, Song> {
  TrackRadioFamily._()
    : super(
        retry: null,
        name: r'trackRadioProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  TrackRadioProvider call(Song song) =>
      TrackRadioProvider._(argument: song, from: this);

  @override
  String toString() => r'trackRadioProvider';
}
