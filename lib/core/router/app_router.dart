import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/smart_playlist.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_state.dart';
import '../../presentation/pages/home/home_page.dart';
import '../../presentation/pages/library/album_detail_page.dart';
import '../../presentation/pages/library/artist_detail_page.dart';
import '../../presentation/pages/library/library_page.dart';
import '../../presentation/pages/library/smart_playlist_detail_page.dart';
import '../../presentation/pages/playlist/playlist_detail_page.dart';
import '../../presentation/pages/search/search_page.dart';
import '../../presentation/pages/settings/backend_health_page.dart';
import '../../presentation/pages/settings/settings_page.dart';
import '../../presentation/pages/splash/splash_page.dart';
import '../../presentation/pages/stats/listening_stats_page.dart';
import '../../presentation/player/mini_player.dart';
import '../../presentation/player/queue_preview_page.dart';
import '../../presentation/widgets/octun_nav_bar.dart';
import '../diagnostics/crash_reporter.dart';

final router = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomePage()),
        GoRoute(path: '/library', builder: (_, _) => const LibraryPage()),
        GoRoute(
          path: '/search',
          builder:
              (_, state) =>
                  SearchPage(initialQuery: state.uri.queryParameters['q']),
        ),
        GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
        GoRoute(path: '/stats', builder: (_, _) => const ListeningStatsPage()),
      ],
    ),
    GoRoute(
      path: '/playlist/:id',
      builder: (_, s) => PlaylistDetailPage(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/album/:id',
      builder: (_, s) => AlbumDetailPage(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/artist/:id',
      builder: (_, s) => ArtistDetailPage(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/smart-playlist/:type',
      builder:
          (_, s) => SmartPlaylistDetailPage(
            type: SmartPlaylistType.fromId(s.pathParameters['type']!),
          ),
    ),
    GoRoute(path: '/queue', builder: (_, _) => const QueuePreviewPage()),
    GoRoute(
      path: '/backend-health',
      builder: (_, _) => const BackendHealthPage(),
    ),
  ],
);

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen:
          (previous, current) =>
              previous.playbackError != current.playbackError,
      listener: (context, player) {
        final next = player.playbackError;
        if (next != null) {
          context.read<CrashReporter>().recordError(
            Exception(next),
            StackTrace.current,
            reason: 'playback_error',
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(next),
              backgroundColor: Theme.of(context).colorScheme.error,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            child,
            const Align(alignment: Alignment.bottomCenter, child: MiniPlayer()),
          ],
        ),
        bottomNavigationBar: const OctunNavBar(),
      ),
    );
  }
}
