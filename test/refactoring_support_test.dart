import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octune/core/state/load_state.dart';
import 'package:octune/core/utils/byte_formatter.dart';
import 'package:octune/data/local/database/song_entity.dart';
import 'package:octune/data/models/playlist.dart';
import 'package:octune/data/models/song.dart';
import 'package:octune/data/repositories/playlist_repository.dart';
import 'package:octune/features/playlists/application/playlists_state.dart';
import 'package:octune/presentation/widgets/playlist_dialogs.dart';

void main() {
  group('formatBytes', () {
    test('formats kilobytes, megabytes, and gigabytes accurately', () {
      expect(formatBytes(0), '0.0 KB');
      expect(formatBytes(512), '0.5 KB');
      expect(formatBytes(1024), '1.0 KB');
      expect(formatBytes(5 * 1024 * 1024), '5.0 MB');
      expect(formatBytes(2 * 1024 * 1024 * 1024), '2.0 GB');
    });
  });

  group('PlaylistsState helpers', () {
    test('userPlaylists filters out system playlists', () {
      final state = PlaylistsState(
        items: Loaded([
          Playlist(
            id: 1,
            name: 'System Favorites',
            dateCreated: DateTime(2026),
            systemType: 'favorites',
          ),
          Playlist(
            id: 2,
            name: 'Deep Dive',
            dateCreated: DateTime(2026),
          ),
          Playlist(
            id: 3,
            name: 'Night Drive',
            dateCreated: DateTime(2026),
            systemType: '',
          ),
        ]),
      );

      expect(
        state.userPlaylists.map((playlist) => playlist.id),
        orderedEquals([2, 3]),
      );
    });

    test('containsSong matches by youtubeId and local path', () {
      final playlist = Playlist(
        id: 7,
        name: 'Custom Mix',
        dateCreated: DateTime(2026),
        songIds: const [1, 2],
      );
      final ytEntity = SongEntity(
        id: 1,
        title: 'Ocean Signal',
        artist: 'Artist',
        album: 'Album',
        path: '',
        duration: 180,
        dateAdded: 100,
        youtubeId: 'yt-123',
      );
      final localEntity = SongEntity(
        id: 2,
        title: 'Harbor Echo',
        artist: 'Artist',
        album: 'Album',
        path: '/music/harbor.mp3',
        duration: 210,
        dateAdded: 100,
      );

      final state = PlaylistsState(
        details: {
          7: Loaded(
            PlaylistWithSongs(
              playlist: playlist,
              songs: [ytEntity, localEntity],
            ),
          ),
        },
      );

      const ytCandidate = Song(
        id: '999',
        title: 'Ocean Signal',
        artist: 'Artist',
        album: 'Album',
        duration: Duration(seconds: 180),
        source: SongSource.youtube,
        youtubeId: 'yt-123',
      );
      const localCandidate = Song(
        id: '888',
        title: 'Harbor Echo',
        artist: 'Artist',
        album: 'Album',
        duration: Duration(seconds: 210),
        source: SongSource.local,
        localPath: '/music/harbor.mp3',
      );
      const missingCandidate = Song(
        id: '777',
        title: 'Unlisted Track',
        artist: 'Artist',
        album: 'Album',
        duration: Duration(seconds: 120),
        source: SongSource.youtube,
        youtubeId: 'yt-999',
      );

      expect(state.containsSong(7, ytCandidate), isTrue);
      expect(state.containsSong(7, localCandidate), isTrue);
      expect(state.containsSong(7, missingCandidate), isFalse);
      expect(state.containsSong(99, ytCandidate), isFalse);
    });
  });

  group('showPlaylistNameDialog', () {
    testWidgets('returns trimmed name on confirm and null on cancel', (
      tester,
    ) async {
      String? result = 'unset';

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () async {
                      result = await showPlaylistNameDialog(
                        context,
                        title: 'Create Playlist',
                        confirmLabel: 'Create',
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
          ),
        ),
      );

      // Confirm flow
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  Coral Reef  ');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(result, 'Coral Reef');

      // Cancel flow
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Should Discard');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });
}
