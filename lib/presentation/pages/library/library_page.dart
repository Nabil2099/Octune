import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../features/discovery/application/discovery_bloc.dart';
import '../../../features/discovery/application/discovery_event.dart';
import '../../../features/playlists/application/playlists_bloc.dart';
import '../../../features/playlists/application/playlists_event.dart';
import '../../widgets/playlist_dialogs.dart';
import 'widgets/favorites_tab.dart';
import 'widgets/mixtape_tab.dart';
import 'widgets/playlists_tab.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _createPlaylist(BuildContext context) async {
    final name = await showPlaylistNameDialog(
      context,
      title: 'Create Playlist',
      confirmLabel: 'Create',
    );
    final playlistName = (name ?? '').trim();
    if (playlistName.isEmpty || !context.mounted) return;
    await context.read<PlaylistsBloc>().dispatch(PlaylistCreated(playlistName));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          ListenableBuilder(
            listenable: _tabController,
            builder: (context, _) {
              if (_tabController.index != 2) return const SizedBox.shrink();
              return IconButton.filled(
                onPressed: () {
                  context.read<DiscoveryBloc>().add(DiscoveryRefreshed());
                },
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Refresh Discovery',
              );
            },
          ),
          IconButton.filledTonal(
            onPressed: () => _createPlaylist(context),
            icon: const Icon(Icons.playlist_add_rounded),
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Favorites'),
            Tab(text: 'Playlists'),
            Tab(text: 'Mixtape'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [FavoritesTab(), PlaylistsTab(), MixtapeTab()],
      ),
    );
  }
}
