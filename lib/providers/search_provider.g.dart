// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(runSearch)
final runSearchProvider = RunSearchFamily._();

final class RunSearchProvider
    extends
        $FunctionalProvider<
          AsyncValue<SearchResults>,
          SearchResults,
          FutureOr<SearchResults>
        >
    with $FutureModifier<SearchResults>, $FutureProvider<SearchResults> {
  RunSearchProvider._({
    required RunSearchFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'runSearchProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$runSearchHash();

  @override
  String toString() {
    return r'runSearchProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<SearchResults> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SearchResults> create(Ref ref) {
    final argument = this.argument as String;
    return runSearch(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is RunSearchProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$runSearchHash() => r'ec1efdb05e8a635f48652fdd0216bcb0e852d9dd';

final class RunSearchFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<SearchResults>, String> {
  RunSearchFamily._()
    : super(
        retry: null,
        name: r'runSearchProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  RunSearchProvider call(String query) =>
      RunSearchProvider._(argument: query, from: this);

  @override
  String toString() => r'runSearchProvider';
}

@ProviderFor(SearchNotifier)
final searchProvider = SearchNotifierFamily._();

final class SearchNotifierProvider
    extends $NotifierProvider<SearchNotifier, AsyncValue<SearchResults>> {
  SearchNotifierProvider._({
    required SearchNotifierFamily super.from,
    required SearchScope super.argument,
  }) : super(
         retry: null,
         name: r'searchProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$searchNotifierHash();

  @override
  String toString() {
    return r'searchProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  SearchNotifier create() => SearchNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<SearchResults> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<SearchResults>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SearchNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$searchNotifierHash() => r'793df91fa674ede8c3487d0abe8056245c10c69f';

final class SearchNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          SearchNotifier,
          AsyncValue<SearchResults>,
          AsyncValue<SearchResults>,
          AsyncValue<SearchResults>,
          SearchScope
        > {
  SearchNotifierFamily._()
    : super(
        retry: null,
        name: r'searchProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  SearchNotifierProvider call(SearchScope scope) =>
      SearchNotifierProvider._(argument: scope, from: this);

  @override
  String toString() => r'searchProvider';
}

abstract class _$SearchNotifier extends $Notifier<AsyncValue<SearchResults>> {
  late final _$args = ref.$arg as SearchScope;
  SearchScope get scope => _$args;

  AsyncValue<SearchResults> build(SearchScope scope);
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<SearchResults>, AsyncValue<SearchResults>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<SearchResults>, AsyncValue<SearchResults>>,
              AsyncValue<SearchResults>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, () => build(_$args));
  }
}
