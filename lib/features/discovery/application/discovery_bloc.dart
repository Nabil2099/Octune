import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sembast/sembast.dart';

import '../../../core/state/load_state.dart';
import '../../../data/local/database/app_database.dart';
import '../../../data/local/database/mixtape_feedback_entity.dart';
import '../../../data/local/database/song_entity.dart';
import '../../../data/models/discovery.dart';
import '../../../data/models/discovery_context.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/discovery_repository.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../data/repositories/mixtape_feedback_repository.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../data/repositories/recommendation_repository.dart';
import '../../../data/repositories/song_repository.dart';
import '../../../services/ml/recommendation_engine.dart';
import '../../audio/domain/entities/octune_track.dart';
import 'discovery_event.dart';
import 'discovery_state.dart';

class DiscoveryBloc extends Bloc<DiscoveryEvent, DiscoveryState> {
  DiscoveryBloc(
    this._database,
    this._discovery,
    this._recommendations,
    this._history,
    this._feedback,
    this._songs,
    this._playlists,
    this.queue,
  ) : super(const DiscoveryState()) {
    on<DiscoveryStarted>(_onStart);
    on<DiscoveryControlChanged>(
      _onControls,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    on<DiscoveryRefreshed>(_onRefresh);
    on<TrackRadioRequested>(_onRadio);
    on<MixtapeRequested>(_onMixtape);
    on<DiscoveryFeedbackRequested>(
      (event, emit) => event.completeWith(
        () => switch (event.action) {
          DiscoveryFeedbackAction.like => _feedback.markLiked(event.song),
          DiscoveryFeedbackAction.toggleLike => _feedback.toggleLike(
            event.song,
          ),
          DiscoveryFeedbackAction.skip => _feedback.recordSkip(event.song),
          DiscoveryFeedbackAction.notInterested => _feedback.markNotInterested(
            event.song,
          ),
        },
      ),
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final Database _database;
  final DiscoveryRepository _discovery;
  final RecommendationRepository _recommendations;
  final HistoryRepository _history;
  final MixtapeFeedbackRepository _feedback;
  final SongRepository _songs;
  final PlaylistRepository _playlists;
  final List<OctuneTrack> Function() queue;
  final _cache = <String, DiscoveryResponse>{};
  final _mixtapeCache = <String, List<Recommendation>>{};
  final _radioVersions = <String, int>{};
  int _dashboardVersion = 0;
  static const _controlsKey = 'discovery_controls';
  late final _initialControls = _loadControls();

  Future<DiscoveryControlsState> _loadControls() async {
    final raw = await AppDatabase.settingsStore
        .record(_controlsKey)
        .get(_database);
    return raw == null
        ? const DiscoveryControlsState()
        : DiscoveryControlsState.fromMap(raw);
  }

  Future<void> _onStart(
    DiscoveryStarted event,
    Emitter<DiscoveryState> emit,
  ) async {
    final controls = await LoadState.capture(() => _initialControls);
    if (emit.isDone) return;
    if (state.controls.isLoading) emit(state.copyWith(controls: controls));
    await emit.forEach(
      _feedback.watchAll(),
      onData:
          (items) => state.copyWith(feedback: Loaded(List.unmodifiable(items))),
      onError:
          (error, stack) => state.copyWith(feedback: LoadFailed(error, stack)),
    );
  }

  Future<void> _onControls(
    DiscoveryControlChanged event,
    Emitter<DiscoveryState> emit,
  ) async {
    final current = state.controls.value ?? await _initialControls;
    final next = switch (event) {
      DiscoveryNoveltyChanged(:final value) => current.copyWith(novelty: value),
      DiscoveryEnergyChanged(:final value) => current.copyWith(energy: value),
      DiscoveryVocalBiasChanged(:final value) => current.copyWith(
        vocalBias: value,
      ),
      DiscoveryArtistToggled(:final artist) => _toggleArtist(current, artist),
    };
    if (emit.isDone) return;
    emit(state.copyWith(controls: Loaded(next)));
    await AppDatabase.settingsStore
        .record(_controlsKey)
        .put(_database, next.toMap());
  }

  DiscoveryControlsState _toggleArtist(
    DiscoveryControlsState current,
    String artist,
  ) {
    final normalized = artist.trim();
    if (normalized.isEmpty) return current;
    final next = [...current.avoidArtists];
    final index = next.indexWhere(
      (item) => item.toLowerCase() == normalized.toLowerCase(),
    );
    if (index >= 0) {
      next.removeAt(index);
    } else {
      next.add(normalized);
    }
    return current.copyWith(avoidArtists: next.take(12).toList());
  }

  Future<void> _onRefresh(
    DiscoveryRefreshed event,
    Emitter<DiscoveryState> emit,
  ) async {
    final version = ++_dashboardVersion;
    final mode = event.mode ?? state.mode;
    emit(state.copyWith(mode: mode, dashboard: const Loading()));
    final result = await LoadState.capture(() async {
      final recent = await _history.watchRecentlyPlayed(limit: 20).first;
      final seeds = recent.where((song) => song.isYoutube).take(5).toList();
      if (seeds.isEmpty) return const DiscoveryResponse.empty();
      final feedback = await _feedback.getAll();
      final excluded =
          recent
              .where((song) => song.isYoutube)
              .map((song) => song.youtubeId ?? song.id)
              .take(20)
              .toList();
      final context = await _buildDiscoveryContext(recentlyPlayed: recent);
      final filters = _filtersForMode(
        mode,
        state.controls.value ?? await _initialControls,
      );
      final key = _cacheKey(mode, seeds, feedback, excluded, context, filters);
      final cached = _cache[key];
      if (cached != null) return cached;
      final response = await _discovery.discover(
        mode: mode,
        seeds: seeds,
        feedback: feedback,
        context: context,
        excludeIds: excluded,
        filters: filters,
        limit: 18,
      );
      _cache[key] = response;
      if (_cache.length > 12) _cache.remove(_cache.keys.first);
      return response;
    });
    if (!emit.isDone && _dashboardVersion == version) {
      emit(state.copyWith(dashboard: result));
    }
  }

  Future<void> _onRadio(
    TrackRadioRequested event,
    Emitter<DiscoveryState> emit,
  ) async {
    final song = event.song;
    final id = song.youtubeId ?? song.id;
    final version = _radioVersions.update(
      id,
      (previous) => previous + 1,
      ifAbsent: () => 1,
    );
    final result = await LoadState.capture(() async {
      if (!song.isYoutube) return const DiscoveryResponse.empty();
      final feedback = await _feedback.getAll();
      final context = await _buildDiscoveryContext();
      final controls = state.controls.value ?? const DiscoveryControlsState();
      return _discovery.discover(
        mode: DiscoveryMode.trackRadio,
        seeds: [song],
        feedback: feedback,
        context: context,
        excludeIds: [id],
        filters: _filtersForMode(DiscoveryMode.trackRadio, controls),
        limit: 12,
      );
    });
    if (!emit.isDone && _radioVersions[id] == version) {
      final radio = {...state.radio}..remove(id);
      radio[id] = result;
      if (radio.length > 12) radio.remove(radio.keys.first);
      emit(state.copyWith(radio: Map.unmodifiable(radio)));
    }
  }

  Future<void> _onMixtape(
    MixtapeRequested event,
    Emitter<DiscoveryState> emit,
  ) async {
    emit(state.copyWith(mixtape: const Loading()));
    final result = await LoadState.capture(() async {
      final recent = await _history.watchRecentlyPlayed(limit: 20).first;
      final seeds = recent.where((song) => song.isYoutube).take(5).toList();
      if (seeds.isEmpty) return const <Recommendation>[];
      final feedback = await _feedback.getAll();
      final revision = feedback.fold<int>(
        0,
        (previous, item) =>
            item.updatedAt > previous ? item.updatedAt : previous,
      );
      final key =
          '${seeds.map((song) => song.youtubeId ?? song.id).join("|")}::$revision';
      final cached = _mixtapeCache[key];
      if (cached != null) return cached;
      final recommendations = await _recommendations.mixtape(
        seeds: seeds,
        feedback: feedback,
        limit: 18,
      );
      _mixtapeCache[key] = List.unmodifiable(recommendations);
      if (_mixtapeCache.length > 8) {
        _mixtapeCache.remove(_mixtapeCache.keys.first);
      }
      return _mixtapeCache[key]!;
    });
    if (!emit.isDone) emit(state.copyWith(mixtape: result));
  }

  String _cacheKey(
    DiscoveryMode mode,
    List<Song> seeds,
    List<MixtapeFeedbackEntity> feedback,
    List<String> excludeIds,
    DiscoveryContext context,
    Map<String, Object?> filters,
  ) {
    final seedKey = seeds.map((song) => song.youtubeId ?? song.id).join('|');
    final revision = feedback.fold<int>(
      0,
      (previous, item) => item.updatedAt > previous ? item.updatedAt : previous,
    );
    final filterKey = filters.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('|');
    return '${mode.apiValue}::$seedKey::$revision::${excludeIds.join('|')}::$filterKey::${context.cacheKey}';
  }

  Future<DiscoveryContext> _buildDiscoveryContext({
    List<Song>? recentlyPlayed,
  }) async {
    final favorites = (await _songs.getAllSongs()).where(
      (song) => song.isFavorite,
    );

    final playlists = await _playlists.getAll();

    final playlistContexts = <DiscoveryPlaylistContext>[];
    for (final playlist in playlists
        .where((playlist) => !playlist.isSystem)
        .take(6)) {
      final detail = await _playlists.getById(playlist.id);
      final songs =
          detail?.songs
              .map((entity) => entity.toSong())
              .where((song) => song.isYoutube)
              .take(12)
              .toList() ??
          const <Song>[];
      if (songs.isEmpty) continue;
      playlistContexts.add(
        DiscoveryPlaylistContext(name: playlist.name, songs: songs),
      );
    }

    final currentQueue = queue();

    return DiscoveryContext(
      favorites: favorites.where((song) => song.isYoutube).take(24).toList(),
      playlists: playlistContexts,
      currentQueue:
          currentQueue
              .map((track) => track.toSong())
              .where((song) => song.isYoutube)
              .take(24)
              .toList(),
      recentlyPlayed:
          (recentlyPlayed ?? const <Song>[])
              .where((song) => song.isYoutube)
              .take(20)
              .toList(),
    );
  }
}

Map<String, Object?> _filtersForMode(
  DiscoveryMode mode,
  DiscoveryControlsState controls,
) {
  final modeDefaults = switch (mode) {
    DiscoveryMode.freshFinds => (novelty: 0.8, artistRepeats: 1),
    DiscoveryMode.deepCuts => (novelty: 0.9, artistRepeats: 1),
    DiscoveryMode.sameVibe => (novelty: 0.25, artistRepeats: 2),
    DiscoveryMode.trackRadio => (novelty: 0.45, artistRepeats: 2),
    DiscoveryMode.mixtape => (novelty: 0.55, artistRepeats: 2),
  };
  final novelty = ((modeDefaults.novelty + controls.novelty) / 2).clamp(
    0.0,
    1.0,
  );
  final energy =
      controls.energy > 0.62
          ? 'high'
          : controls.energy < 0.38
          ? 'low'
          : null;
  return {
    'novelty': novelty,
    'max_artist_repeats': modeDefaults.artistRepeats,
    if (energy != null) 'energy': energy,
    if (controls.vocalBias != 0) 'vocal_bias': controls.vocalBias,
    if (controls.avoidArtists.isNotEmpty)
      'avoid_artists': controls.avoidArtists,
  };
}
