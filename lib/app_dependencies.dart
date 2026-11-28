import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sembast/sembast.dart';

import 'core/diagnostics/crash_reporter.dart';
import 'data/local/media_store/media_store_repo.dart';
import 'data/repositories/backend_health_repository.dart';
import 'data/repositories/discovery_repository.dart';
import 'data/repositories/history_repository.dart';
import 'data/repositories/lyrics_repository.dart';
import 'data/repositories/mixtape_feedback_repository.dart';
import 'data/repositories/playlist_playback_state_repository.dart';
import 'data/repositories/playlist_repository.dart';
import 'data/repositories/recent_search_repository.dart';
import 'data/repositories/recommendation_repository.dart';
import 'data/repositories/song_repository.dart';
import 'data/youtube/api_client.dart';
import 'data/youtube/yt_search_repo.dart';
import 'features/audio/application/octune_queue_controller.dart';
import 'features/audio/application/player_bloc.dart';
import 'features/audio/infrastructure/just_audio_engine.dart';
import 'features/audio/infrastructure/youtube_stream_resolver.dart';
import 'features/diagnostics/application/diagnostics_bloc.dart';
import 'features/diagnostics/application/diagnostics_event.dart';
import 'features/discovery/application/discovery_bloc.dart';
import 'features/discovery/application/discovery_event.dart';
import 'features/downloads/application/smart_downloads_bloc.dart';
import 'features/downloads/application/smart_downloads_event.dart';
import 'features/history/application/history_bloc.dart';
import 'features/history/application/history_event.dart';
import 'features/library/application/library_bloc.dart';
import 'features/library/application/library_event.dart';
import 'features/lyrics/application/lyrics_bloc.dart';
import 'features/playlists/application/playlists_bloc.dart';
import 'features/playlists/application/playlists_event.dart';
import 'features/search/application/search_bloc.dart';
import 'features/settings/application/settings_bloc.dart';
import 'features/settings/application/settings_event.dart';
import 'features/settings/application/sleep_timer_bloc.dart';
import 'services/cache/youtube_cache_service.dart';

class AppDependencies extends StatelessWidget {
  const AppDependencies({
    super.key,
    required this.database,
    required this.crashReporter,
    required this.child,
  });

  final Database database;
  final CrashReporter crashReporter;
  final Widget child;

  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(
    providers: [
      RepositoryProvider<Database>.value(value: database),
      RepositoryProvider<CrashReporter>.value(value: crashReporter),
      RepositoryProvider(
        create: (_) => ApiClient(),
        dispose: (client) => client.dispose(),
      ),
      RepositoryProvider(
        create: (_) => YoutubeStreamResolver(),
        dispose: (resolver) => resolver.dispose(),
      ),
      RepositoryProvider(create: (_) => MediaStoreRepo()),
      RepositoryProvider(
        create: (context) => HistoryRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => RecentSearchRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => MixtapeFeedbackRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => PlaylistRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => PlaylistPlaybackStateRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => SongRepository(context.read(), context.read()),
      ),
      RepositoryProvider(create: (context) => YtSearchRepo(context.read())),
      RepositoryProvider(
        create: (context) => LyricsRepository(context.read(), context.read()),
      ),
      RepositoryProvider(
        create: (context) => DiscoveryRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => RecommendationRepository(context.read()),
      ),
      RepositoryProvider(
        create: (context) => BackendHealthRepository(context.read()),
      ),
      RepositoryProvider(
        create:
            (context) => YoutubeCacheService(
              context.read(),
              context.read(),
              context.read(),
            ),
        dispose: (cache) => cache.dispose(),
      ),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider(
          create:
              (context) =>
                  SettingsBloc(context.read())..add(const SettingsStarted()),
        ),
        BlocProvider(
          create:
              (context) => SmartDownloadsBloc(
                context.read(),
                context.read(),
                context.read(),
                context.read(),
              )..add(const SmartDownloadsStarted()),
        ),
        BlocProvider(
          create: (context) {
            final settings = context.read<SettingsBloc>();
            final queue = OctuneQueueController(
              JustAudioEngine(),
              context.read(),
              context.read(),
              () => settings.state.tidalShiftSeconds,
            );
            return PlayerBloc(
              queue,
              context.read(),
              context.read(),
              context.read(),
              context.read(),
            );
          },
        ),
        BlocProvider(
          create:
              (context) => LibraryBloc(
                context.read(),
                context.read(),
                context.read(),
                context.read(),
              )..add(const LibraryStarted()),
        ),
        BlocProvider(
          create:
              (context) =>
                  PlaylistsBloc(context.read())..add(const PlaylistsStarted()),
        ),
        BlocProvider(
          create:
              (context) =>
                  SearchBloc(context.read(), context.read(), context.read()),
        ),
        BlocProvider(
          create:
              (context) =>
                  HistoryBloc(context.read(), context.read())
                    ..add(const HistoryStarted()),
        ),
        BlocProvider(
          create: (context) {
            final player = context.read<PlayerBloc>();
            return DiscoveryBloc(
              context.read(),
              context.read(),
              context.read(),
              context.read(),
              context.read(),
              context.read(),
              context.read(),
              () => player.state.queue.playQueue,
            )..add(const DiscoveryStarted());
          },
        ),
        BlocProvider(create: (context) => LyricsBloc(context.read())),
        BlocProvider(create: (context) => SleepTimerBloc(context.read())),
        BlocProvider(
          create:
              (context) =>
                  DiagnosticsBloc(context.read(), context.read())
                    ..add(const BackendHealthRequested())
                    ..add(const LibraryPermissionChecked()),
        ),
      ],
      child: child,
    ),
  );
}
