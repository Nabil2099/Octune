import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'library_sort_provider.g.dart';

enum LibrarySortOption { title, artist, duration, dateAdded }

@Riverpod(keepAlive: true)
class LibrarySortNotifier extends _$LibrarySortNotifier {
  @override
  LibrarySortOption build() {
    return LibrarySortOption.dateAdded;
  }

  void setSortOption(LibrarySortOption option) {
    state = option;
  }
}
