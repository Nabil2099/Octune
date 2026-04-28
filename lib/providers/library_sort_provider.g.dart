// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_sort_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(LibrarySortNotifier)
final librarySortProvider = LibrarySortNotifierProvider._();

final class LibrarySortNotifierProvider
    extends $NotifierProvider<LibrarySortNotifier, LibrarySortOption> {
  LibrarySortNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'librarySortProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$librarySortNotifierHash();

  @$internal
  @override
  LibrarySortNotifier create() => LibrarySortNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LibrarySortOption value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LibrarySortOption>(value),
    );
  }
}

String _$librarySortNotifierHash() =>
    r'cce3e6aca48bdfe696c9713bb24795eac1f047a7';

abstract class _$LibrarySortNotifier extends $Notifier<LibrarySortOption> {
  LibrarySortOption build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<LibrarySortOption, LibrarySortOption>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LibrarySortOption, LibrarySortOption>,
              LibrarySortOption,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
