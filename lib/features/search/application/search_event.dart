import 'search_state.dart';

sealed class SearchEvent {
  const SearchEvent();
}

final class SearchRequested extends SearchEvent {
  const SearchRequested(this.scope, this.query);
  final SearchScope scope;
  final String query;
}
