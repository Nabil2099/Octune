// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'smart_downloads_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SmartDownloads)
final smartDownloadsProvider = SmartDownloadsProvider._();

final class SmartDownloadsProvider
    extends $AsyncNotifierProvider<SmartDownloads, SmartDownloadsState> {
  SmartDownloadsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'smartDownloadsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$smartDownloadsHash();

  @$internal
  @override
  SmartDownloads create() => SmartDownloads();
}

String _$smartDownloadsHash() => r'c08527fc4eaff7d595236d11a230704ff8f71c85';

abstract class _$SmartDownloads extends $AsyncNotifier<SmartDownloadsState> {
  FutureOr<SmartDownloadsState> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<SmartDownloadsState>, SmartDownloadsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<SmartDownloadsState>, SmartDownloadsState>,
              AsyncValue<SmartDownloadsState>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
