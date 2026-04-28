import 'package:sembast/sembast.dart';

import 'app_database_factory.dart';

class AppDatabase {
  AppDatabase._();

  static Database? _instance;

  static final songsStore = intMapStoreFactory.store('songs');
  static final playlistsStore = intMapStoreFactory.store('playlists');
  static final historyStore = intMapStoreFactory.store('history');
  static final recentSearchesStore = stringMapStoreFactory.store(
    'recent_searches',
  );
  static final settingsStore = stringMapStoreFactory.store('settings');
  static final mixtapeFeedbackStore = stringMapStoreFactory.store(
    'mixtape_feedback',
  );
  static final lyricsStore = stringMapStoreFactory.store('lyrics');

  static Future<Database> getInstance() async {
    if (_instance != null) return _instance!;
    _instance = await openAppDatabase('octune.db');
    return _instance!;
  }
}
