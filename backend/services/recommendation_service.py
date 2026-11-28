"""ML-powered music recommendations using a pretrained embedding model."""

from __future__ import annotations

import logging
import math
import time
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass
from hashlib import sha1
from threading import Lock
from typing import TYPE_CHECKING

import numpy as np

if TYPE_CHECKING:
    from fastembed import TextEmbedding

from config import FASTEMBED_CACHE_DIR
from models.schemas import (
    DiscoveryContext,
    DiscoveryFilters,
    DiscoveryItem,
    DiscoveryRequest,
    DiscoveryResponse,
    DiscoverySection,
    MixtapeRequest,
    RecommendationFeedback,
    RecommendationItem,
    RecommendationRequest,
    RecommendationResponse,
    RecommendationSong,
)
from services.music_service import get_related_tracks

logger = logging.getLogger("octune.recommendations")

MODEL_NAME = "BAAI/bge-small-en-v1.5"
_embedding_model: TextEmbedding | None = None
_model_lock = Lock()
_MIXTAPE_CACHE_TTL_SECONDS = 10 * 60
_MIXTAPE_CACHE_MAX = 64
_MIXTAPE_CACHE: OrderedDict[str, tuple[float, RecommendationResponse]] = OrderedDict()
_DISCOVERY_CACHE: OrderedDict[str, tuple[float, DiscoveryResponse]] = OrderedDict()

DISCOVERY_MODES = {"mixtape", "fresh_finds", "deep_cuts", "same_vibe", "track_radio"}


@dataclass(slots=True)
class _DiscoveredCandidate:
    song: RecommendationSong
    source_seed_id: str
    depth: int = 1


@dataclass(slots=True)
class _DiscoveryFilterConfig:
    mood: str | None = None
    energy: str | None = None
    novelty: float = 0.5
    vocal_bias: float = 0.0
    avoid_artists: frozenset[str] = frozenset()
    max_artist_repeats: int | None = None


def _model() -> TextEmbedding:
    """Initialize the model on the first embedding request in each process."""
    global _embedding_model
    with _model_lock:
        if _embedding_model is None:
            from fastembed import TextEmbedding

            logger.info("Loading recommendation model: %s", MODEL_NAME)
            _embedding_model = TextEmbedding(
                model_name=MODEL_NAME, cache_dir=FASTEMBED_CACHE_DIR, threads=2
            )
        return _embedding_model


def recommend_music(request: RecommendationRequest) -> RecommendationResponse:
    """Rank candidate songs by semantic similarity to the user's taste profile."""
    candidates = _dedupe(request.candidates)
    if not candidates:
        return RecommendationResponse(model=MODEL_NAME, recommendations=[])

    limit = max(1, min(request.limit, 50))
    recent_ids = {song.id for song in request.recently_played}
    profile_songs = _profile_songs(candidates, request.recently_played)

    candidate_vectors = _encode([_song_text(song) for song in candidates])
    profile_vectors = _encode([_song_text(song) for song in profile_songs])
    profile_weights = np.array(
        [_profile_weight(song, index) for index, song in enumerate(profile_songs)],
        dtype=np.float32,
    )

    if len(profile_vectors) == 0 or float(profile_weights.sum()) == 0:
        profile_vector = candidate_vectors.mean(axis=0)
    else:
        profile_vector = np.average(
            profile_vectors,
            axis=0,
            weights=profile_weights,
        )

    scored = []
    for index, song in enumerate(candidates):
        if song.id in recent_ids and len(candidates) > limit:
            continue

        semantic_score = _cosine(profile_vector, candidate_vectors[index])
        behavior_score = _behavior_score(song)
        score = semantic_score + behavior_score
        scored.append(
            RecommendationItem(
                song=song,
                score=round(float(score), 4),
                reason=_reason(song, semantic_score, behavior_score),
            )
        )

    scored.sort(key=lambda item: item.score, reverse=True)
    return RecommendationResponse(model=MODEL_NAME, recommendations=scored[:limit])


def create_mixtape(request: MixtapeRequest) -> RecommendationResponse:
    """Discover and rank YouTube tracks matching the latest YouTube listening vibe."""
    seeds = [
        song
        for song in _dedupe(request.seeds)
        if song.source == "youtube" and (song.youtube_id or song.id)
    ][:5]
    if not seeds:
        return RecommendationResponse(model=MODEL_NAME, recommendations=[])

    feedback_by_id = {
        feedback.youtube_id: feedback for feedback in request.feedback
        if feedback.youtube_id
    }
    cache_key = _mixtape_cache_key(seeds, request.feedback, request.limit)
    cached = _mixtape_cache_get(cache_key)
    if cached is not None:
        return cached

    seed_ids = {song.youtube_id or song.id for song in seeds}
    candidates: list[RecommendationSong] = []
    seen = set(seed_ids)

    with ThreadPoolExecutor(max_workers=min(5, len(seeds))) as executor:
        futures = {
            executor.submit(get_related_tracks, seed.youtube_id or seed.id, 25): seed
            for seed in seeds
        }
        for future in as_completed(futures):
            seed = futures[future]
            video_id = seed.youtube_id or seed.id
            try:
                related_tracks = future.result()
            except Exception:
                logger.warning("Could not discover Mixtape tracks for seed %s", video_id)
                continue

            for related in related_tracks:
                if related.id in seen:
                    continue
                seen.add(related.id)
                candidates.append(
                    RecommendationSong(
                        id=related.id,
                        title=related.title,
                        artist=related.artist,
                        album="YouTube",
                        duration_ms=_duration_to_ms(related.duration),
                        source="youtube",
                        youtube_id=related.id,
                        thumbnail_url=related.thumbnail,
                    )
                )

    if not candidates:
        return RecommendationResponse(model=MODEL_NAME, recommendations=[])

    response = _rank_mixtape_candidates(
        candidates=candidates,
        seeds=seeds,
        feedback_by_id=feedback_by_id,
        limit=request.limit,
    )
    _mixtape_cache_put(cache_key, response)
    return response


def create_discovery(request: DiscoveryRequest) -> DiscoveryResponse:
    """Create structured YouTube discovery sections from recent seeds or a track."""
    mode = request.mode if request.mode in DISCOVERY_MODES else "mixtape"
    seeds = [
        song
        for song in _dedupe(request.seeds)
        if song.source == "youtube" and (song.youtube_id or song.id)
    ][: 1 if mode == "track_radio" else 5]
    if not seeds:
        return DiscoveryResponse(model=MODEL_NAME, mode=mode, sections=[])

    feedback_by_id = {
        feedback.youtube_id: feedback
        for feedback in request.feedback
        if feedback.youtube_id
    }
    filters = _discovery_filters(request.filters)
    exclude_ids = set(request.exclude_ids)
    exclude_ids.update(song.youtube_id or song.id for song in seeds)

    cache_key = _discovery_cache_key(request, seeds, mode)
    cached = _discovery_cache_get(cache_key)
    if cached is not None:
        return cached

    candidates = _discover_candidates(
        seeds=seeds,
        mode=mode,
        exclude_ids=exclude_ids,
        feedback_by_id=feedback_by_id,
    )
    if not candidates:
        response = DiscoveryResponse(model=MODEL_NAME, mode=mode, sections=[])
        _discovery_cache_put(cache_key, response)
        return response

    scored = _score_discovery_candidates(
        candidates=candidates,
        seeds=seeds,
        feedback_by_id=feedback_by_id,
        context=request.context,
        mode=mode,
        filters=filters,
        limit=max(6, min(request.limit, 36)),
    )
    sections = _discovery_sections(scored, mode, request.limit)
    response = DiscoveryResponse(model=MODEL_NAME, mode=mode, sections=sections)
    _discovery_cache_put(cache_key, response)
    return response


def _discover_candidates(
    *,
    seeds: list[RecommendationSong],
    mode: str,
    exclude_ids: set[str],
    feedback_by_id: dict[str, RecommendationFeedback],
) -> list[_DiscoveredCandidate]:
    candidate_limit = 35 if mode in {"fresh_finds", "deep_cuts"} else 25
    second_hop = mode in {"fresh_finds", "deep_cuts"}
    seen = set(exclude_ids)
    skipped_ids = {
        item.youtube_id
        for item in feedback_by_id.values()
        if item.skipped_count >= 3 and not item.liked
    }
    discovered: list[_DiscoveredCandidate] = []

    with ThreadPoolExecutor(max_workers=min(5, len(seeds))) as executor:
        futures = {
            executor.submit(get_related_tracks, seed.youtube_id or seed.id, candidate_limit): seed
            for seed in seeds
        }
        for future in as_completed(futures):
            seed = futures[future]
            seed_id = seed.youtube_id or seed.id
            try:
                related_tracks = future.result()
            except Exception:
                logger.warning("Could not discover tracks for seed %s", seed_id)
                continue

            for related in related_tracks:
                if related.id in seen or related.id in skipped_ids:
                    continue
                seen.add(related.id)
                discovered.append(
                    _DiscoveredCandidate(
                        song=_track_to_recommendation(related),
                        source_seed_id=seed_id,
                        depth=1,
                    )
                )

    if second_hop and discovered:
        hop_seeds = discovered[: min(8, len(discovered))]
        with ThreadPoolExecutor(max_workers=min(4, len(hop_seeds))) as executor:
            futures = {
                executor.submit(get_related_tracks, item.song.youtube_id or item.song.id, 12): item
                for item in hop_seeds
            }
            for future in as_completed(futures):
                parent = futures[future]
                try:
                    related_tracks = future.result()
                except Exception:
                    continue
                for related in related_tracks:
                    if related.id in seen or related.id in skipped_ids:
                        continue
                    seen.add(related.id)
                    discovered.append(
                        _DiscoveredCandidate(
                            song=_track_to_recommendation(related),
                            source_seed_id=parent.source_seed_id,
                            depth=2,
                        )
                    )

    return discovered


def _track_to_recommendation(track) -> RecommendationSong:
    return RecommendationSong(
        id=track.id,
        title=track.title,
        artist=track.artist,
        album="YouTube",
        duration_ms=_duration_to_ms(track.duration),
        source="youtube",
        youtube_id=track.id,
        thumbnail_url=track.thumbnail,
    )


def _score_discovery_candidates(
    *,
    candidates: list[_DiscoveredCandidate],
    seeds: list[RecommendationSong],
    feedback_by_id: dict[str, RecommendationFeedback],
    context: DiscoveryContext | None,
    mode: str,
    filters: _DiscoveryFilterConfig,
    limit: int,
) -> list[DiscoveryItem]:
    candidate_songs = [candidate.song for candidate in candidates]
    candidate_vectors = _encode([_song_text(song) for song in candidate_songs])
    weighted_profile = _discovery_profile(seeds, context)
    profile_vectors = _encode([_song_text(song) for song, _ in weighted_profile])
    profile_weights = np.array([weight for _, weight in weighted_profile], dtype=np.float32)
    profile_vector = (
        candidate_vectors.mean(axis=0)
        if len(profile_vectors) == 0 or float(profile_weights.sum()) == 0
        else np.average(profile_vectors, axis=0, weights=profile_weights)
    )

    seed_artists = {_norm(song.artist) for song in seeds if _norm(song.artist)}
    scored: list[DiscoveryItem] = []
    for index, candidate in enumerate(candidates):
        song = candidate.song
        if _norm(song.artist) in filters.avoid_artists:
            continue
        semantic_score = _cosine(profile_vector, candidate_vectors[index])
        feedback_score = _feedback_score(song, feedback_by_id)
        context_score = _context_score(song, context)
        novelty_score = _novelty_score(song, seed_artists, candidate.depth, mode)
        mode_score = _mode_score(song, semantic_score, candidate.depth, mode)
        filter_score = _filter_score(song, candidate.depth, filters)
        total = (
            semantic_score
            + feedback_score
            + context_score
            + novelty_score
            + mode_score
            + filter_score
        )
        badges = _discovery_badges(
            song=song,
            semantic_score=semantic_score,
            feedback_score=feedback_score,
            context_score=context_score,
            novelty_score=novelty_score + filter_score,
            depth=candidate.depth,
            mode=mode,
        )
        scored.append(
            DiscoveryItem(
                song=song,
                score=round(float(total), 4),
                reason=_discovery_reason(
                    mode,
                    semantic_score,
                    feedback_score,
                    context_score,
                    candidate.depth,
                ),
                source_seed_id=candidate.source_seed_id,
                badges=badges,
                explanation={
                    "semantic": round(float(semantic_score), 4),
                    "feedback": round(float(feedback_score), 4),
                    "context": round(float(context_score), 4),
                    "novelty": round(float(novelty_score), 4),
                    "filter": round(float(filter_score), 4),
                    "depth": float(candidate.depth),
                },
            )
        )

    scored.sort(key=lambda item: item.score, reverse=True)
    return _diversify_discovery(
        scored,
        limit,
        max_artist_repeats=filters.max_artist_repeats,
    )


def _discovery_filters(filters: DiscoveryFilters | None) -> _DiscoveryFilterConfig:
    if filters is None:
        return _DiscoveryFilterConfig()

    novelty = filters.novelty if filters.novelty is not None else 0.5
    novelty = max(0.0, min(float(novelty), 1.0))
    vocal_bias = filters.vocal_bias if filters.vocal_bias is not None else 0.0
    vocal_bias = max(-1.0, min(float(vocal_bias), 1.0))
    max_artist_repeats = filters.max_artist_repeats
    if max_artist_repeats is not None:
        max_artist_repeats = max(1, min(int(max_artist_repeats), 5))

    return _DiscoveryFilterConfig(
        mood=_norm(filters.mood),
        energy=_norm(filters.energy),
        novelty=novelty,
        vocal_bias=vocal_bias,
        avoid_artists=frozenset(
            _norm(artist) for artist in filters.avoid_artists if _norm(artist)
        ),
        max_artist_repeats=max_artist_repeats,
    )


def _filter_score(
    song: RecommendationSong,
    depth: int,
    filters: _DiscoveryFilterConfig,
) -> float:
    score = 0.0
    if filters.novelty >= 0.65:
        score += 0.10 if depth > 1 else -0.03
    elif filters.novelty <= 0.25:
        score += 0.06 if depth == 1 else -0.04

    text = _song_text(song).lower()
    if filters.mood and filters.mood in text:
        score += 0.06
    if filters.energy == "high" and (song.duration_ms == 0 or song.duration_ms >= 150_000):
        score += 0.04
    if filters.energy == "low" and 0 < song.duration_ms <= 240_000:
        score += 0.03
    if filters.vocal_bias != 0:
        text = _song_text(song).lower()
        vocal_markers = {"vocal", "voice", "singer", "lyrics", "feat", "ft."}
        instrumental_markers = {"instrumental", "karaoke", "lofi", "ambient"}
        has_vocal_hint = any(marker in text for marker in vocal_markers)
        has_instrumental_hint = any(marker in text for marker in instrumental_markers)
        if filters.vocal_bias > 0:
            score += 0.06 * filters.vocal_bias if has_vocal_hint else 0.0
            score -= 0.04 * filters.vocal_bias if has_instrumental_hint else 0.0
        else:
            strength = abs(filters.vocal_bias)
            score += 0.06 * strength if has_instrumental_hint else 0.0
            score -= 0.03 * strength if has_vocal_hint else 0.0
    return score


def _discovery_profile(
    seeds: list[RecommendationSong],
    context: DiscoveryContext | None,
) -> list[tuple[RecommendationSong, float]]:
    profile: list[tuple[RecommendationSong, float]] = []
    seen: set[str] = set()

    def add(song: RecommendationSong, weight: float) -> None:
        song_id = song.youtube_id or song.id
        if not song_id or song_id in seen:
            return
        if song.source != "youtube":
            return
        seen.add(song_id)
        profile.append((song, weight))

    for index, song in enumerate(seeds[:5]):
        add(song, max(2.2, 3.0 - index * 0.15))

    if context is None:
        return profile

    for index, song in enumerate(context.current_queue[:24]):
        add(song, max(1.35, 2.2 - index * 0.03))
    for index, song in enumerate(context.favorites[:24]):
        add(song, max(1.25, 1.9 - index * 0.02))
    for playlist in context.playlists[:6]:
        for song in playlist.songs[:12]:
            add(song, 1.35)
    for index, song in enumerate(context.recently_played[:20]):
        add(song, max(1.0, 1.45 - index * 0.025))

    return profile


def _context_score(
    song: RecommendationSong,
    context: DiscoveryContext | None,
) -> float:
    if context is None:
        return 0.0

    song_id = song.youtube_id or song.id
    artist = _norm(song.artist)
    album = _norm(song.album)
    score = 0.0

    favorite_ids = {item.youtube_id or item.id for item in context.favorites}
    if song_id in favorite_ids:
        score += 0.35

    favorite_artists = {_norm(item.artist) for item in context.favorites if _norm(item.artist)}
    if artist and artist in favorite_artists:
        score += 0.16

    queue_artists = {_norm(item.artist) for item in context.current_queue if _norm(item.artist)}
    if artist and artist in queue_artists:
        score += 0.14

    recent_artists = {_norm(item.artist) for item in context.recently_played if _norm(item.artist)}
    if artist and artist in recent_artists:
        score += 0.10

    playlist_artist_hits = 0
    playlist_album_hits = 0
    for playlist in context.playlists[:6]:
        playlist_artists = {_norm(item.artist) for item in playlist.songs if _norm(item.artist)}
        playlist_albums = {_norm(item.album) for item in playlist.songs if _norm(item.album)}
        if artist and artist in playlist_artists:
            playlist_artist_hits += 1
        if album and album in playlist_albums:
            playlist_album_hits += 1

    score += min(0.18, playlist_artist_hits * 0.06)
    score += min(0.10, playlist_album_hits * 0.035)
    return score


def _novelty_score(
    song: RecommendationSong,
    seed_artists: set[str],
    depth: int,
    mode: str,
) -> float:
    artist = _norm(song.artist)
    score = 0.0
    if artist and artist not in seed_artists:
        score += 0.12
    if depth > 1:
        score += 0.12 if mode in {"fresh_finds", "deep_cuts"} else 0.04
    return score


def _mode_score(
    song: RecommendationSong,
    semantic_score: float,
    depth: int,
    mode: str,
) -> float:
    if mode == "same_vibe":
        return semantic_score * 0.28
    if mode == "fresh_finds":
        return 0.10 if depth > 1 else 0.04
    if mode == "deep_cuts":
        duration_bonus = 0.03 if song.duration_ms == 0 or song.duration_ms > 150_000 else 0.0
        return (0.14 if depth > 1 else 0.02) + duration_bonus
    if mode == "track_radio":
        return semantic_score * 0.18
    return 0.04


def _discovery_badges(
    *,
    song: RecommendationSong,
    semantic_score: float,
    feedback_score: float,
    context_score: float,
    novelty_score: float,
    depth: int,
    mode: str,
) -> list[str]:
    badges: list[str] = []
    if mode == "fresh_finds" or novelty_score >= 0.18:
        badges.append("fresh")
    if semantic_score >= 0.55 or mode in {"same_vibe", "track_radio"}:
        badges.append("same vibe")
    if depth > 1:
        badges.append("deep cut")
    if feedback_score >= 0.12:
        badges.append("liked signal")
    if context_score >= 0.14:
        badges.append("library signal")
    if song.artist:
        badges.append("artist trail")
    return badges[:3]


def _discovery_reason(
    mode: str,
    semantic_score: float,
    feedback_score: float,
    context_score: float,
    depth: int,
) -> str:
    if feedback_score >= 0.12:
        return "boosted by your Mixtape likes"
    if feedback_score <= -0.12:
        return "steering away from skipped tracks"
    if context_score >= 0.18:
        return "shaped by your favorites and playlists"
    if mode == "fresh_finds":
        return "new branch from your recent YouTube vibe"
    if mode == "deep_cuts" and depth > 1:
        return "deeper YouTube trail from your seeds"
    if mode == "track_radio":
        return "radio match for the current song"
    if semantic_score >= 0.55:
        return "strong same-vibe match"
    return "discovered from your listening trail"


def _diversify_discovery(
    scored: list[DiscoveryItem],
    limit: int,
    max_artist_repeats: int | None = None,
) -> list[DiscoveryItem]:
    remaining = scored[:]
    selected: list[DiscoveryItem] = []
    artist_counts: dict[str, int] = {}
    seed_counts: dict[str, int] = {}

    while remaining and len(selected) < limit:
        best_index = 0
        best_adjusted = -999.0
        for index, item in enumerate(remaining):
            artist = _norm(item.song.artist)
            seed = item.source_seed_id or ""
            artist_count = artist_counts.get(artist, 0) if artist else 0
            if (
                max_artist_repeats is not None
                and artist
                and artist_count >= max_artist_repeats
            ):
                continue
            seed_count = seed_counts.get(seed, 0) if seed else 0
            early_penalty = 0.10 if artist_count and len(selected) < 8 else 0.0
            adjusted = item.score - artist_count * 0.18 - seed_count * 0.05 - early_penalty
            if adjusted > best_adjusted:
                best_adjusted = adjusted
                best_index = index

        if best_adjusted == -999.0:
            break

        item = remaining.pop(best_index)
        item.score = round(float(best_adjusted), 4)
        selected.append(item)
        artist = _norm(item.song.artist)
        seed = item.source_seed_id or ""
        if artist:
            artist_counts[artist] = artist_counts.get(artist, 0) + 1
        if seed:
            seed_counts[seed] = seed_counts.get(seed, 0) + 1

    return selected


def _discovery_sections(
    items: list[DiscoveryItem],
    mode: str,
    limit: int,
) -> list[DiscoverySection]:
    if not items:
        return []
    section_limit = max(1, min(limit, 24))
    titles = {
        "mixtape": ("For Your Current Vibe", "A balanced mix from your latest YouTube plays."),
        "fresh_finds": ("Fresh Finds", "New branches beyond the obvious related tracks."),
        "deep_cuts": ("Deep Cuts", "Second-hop discoveries with room to surprise you."),
        "same_vibe": ("Same Vibe", "Closest matches to your recent sound."),
        "track_radio": ("More Like This", "A radio trail from the song playing now."),
    }
    title, subtitle = titles.get(mode, titles["mixtape"])
    sections = [
        DiscoverySection(
            id=mode,
            title=title,
            subtitle=subtitle,
            items=items[:section_limit],
        )
    ]

    if mode == "mixtape":
        fresh = [item for item in items if "fresh" in item.badges][: min(8, section_limit)]
        same = [item for item in items if "same vibe" in item.badges][: min(8, section_limit)]
        if fresh:
            sections.append(
                DiscoverySection(
                    id="fresh_finds",
                    title="Fresh Finds",
                    subtitle="Artists and trails just outside the center.",
                    items=fresh,
                )
            )
        if same:
            sections.append(
                DiscoverySection(
                    id="same_vibe",
                    title="Same Vibe",
                    subtitle="Closest matches from the same listening pocket.",
                    items=same,
                )
            )
    return sections


def _rank_mixtape_candidates(
    candidates: list[RecommendationSong],
    seeds: list[RecommendationSong],
    feedback_by_id: dict[str, RecommendationFeedback],
    limit: int,
) -> RecommendationResponse:
    limit = max(1, min(limit, 50))
    seed_ids = {song.youtube_id or song.id for song in seeds}

    candidate_vectors = _encode([_song_text(song) for song in candidates])
    profile_vectors = _encode([_song_text(song) for song in seeds])
    profile_weights = np.array(
        [_profile_weight(song, index) for index, song in enumerate(seeds)],
        dtype=np.float32,
    )

    if len(profile_vectors) == 0 or float(profile_weights.sum()) == 0:
        profile_vector = candidate_vectors.mean(axis=0)
    else:
        profile_vector = np.average(
            profile_vectors,
            axis=0,
            weights=profile_weights,
        )

    scored = []
    for index, song in enumerate(candidates):
        song_id = song.youtube_id or song.id
        if song_id in seed_ids:
            continue

        semantic_score = _cosine(profile_vector, candidate_vectors[index])
        behavior_score = _behavior_score(song)
        feedback_score = _feedback_score(song, feedback_by_id)
        score = semantic_score + behavior_score + feedback_score
        scored.append(
            RecommendationItem(
                song=song,
                score=round(float(score), 4),
                reason=_mixtape_reason(song, semantic_score, feedback_score),
            )
        )

    scored.sort(key=lambda item: item.score, reverse=True)
    diversified = _diversify_mixtape(scored, limit)
    return RecommendationResponse(model=MODEL_NAME, recommendations=diversified)


def _feedback_score(
    song: RecommendationSong,
    feedback_by_id: dict[str, RecommendationFeedback],
) -> float:
    song_id = song.youtube_id or song.id
    score = 0.0
    direct = feedback_by_id.get(song_id)
    if direct is not None:
        if direct.liked:
            score += 0.28
        score -= min(0.50, max(0, direct.skipped_count) * 0.12)

    artist = _norm(song.artist)
    album = _norm(song.album)
    for feedback in feedback_by_id.values():
        liked = feedback.liked
        skipped = max(0, feedback.skipped_count)
        if not liked and skipped == 0:
            continue

        same_artist = artist and artist == _norm(feedback.artist)
        same_album = album and album == _norm(feedback.album)
        if liked and same_artist:
            score += 0.08
        if liked and same_album:
            score += 0.04
        if skipped >= 2 and same_artist:
            score -= min(0.18, skipped * 0.035)
        if skipped >= 2 and same_album:
            score -= min(0.10, skipped * 0.02)

    return score


def _diversify_mixtape(
    scored: list[RecommendationItem],
    limit: int,
) -> list[RecommendationItem]:
    remaining = scored[:]
    selected: list[RecommendationItem] = []
    artist_counts: dict[str, int] = {}
    album_counts: dict[str, int] = {}

    while remaining and len(selected) < limit:
        best_index = 0
        best_adjusted = -999.0
        for index, item in enumerate(remaining):
            artist = _norm(item.song.artist)
            album = _norm(item.song.album)
            artist_count = artist_counts.get(artist, 0) if artist else 0
            album_count = album_counts.get(album, 0) if album else 0
            early_cluster_penalty = 0.08 if artist_count and len(selected) < 6 else 0.0
            adjusted = (
                item.score
                - artist_count * 0.16
                - album_count * 0.08
                - early_cluster_penalty
            )
            if adjusted > best_adjusted:
                best_adjusted = adjusted
                best_index = index

        item = remaining.pop(best_index)
        item.score = round(float(best_adjusted), 4)
        selected.append(item)
        artist = _norm(item.song.artist)
        album = _norm(item.song.album)
        if artist:
            artist_counts[artist] = artist_counts.get(artist, 0) + 1
        if album:
            album_counts[album] = album_counts.get(album, 0) + 1

    return selected


def _mixtape_reason(
    song: RecommendationSong,
    semantic_score: float,
    feedback_score: float,
) -> str:
    if feedback_score >= 0.12:
        return "liked Mixtape signal + ML similarity"
    if feedback_score <= -0.12:
        return "exploring away from skipped tracks"
    if semantic_score >= 0.55:
        return "same recent YouTube vibe"
    return "YouTube discovery match"


def _mixtape_cache_key(
    seeds: list[RecommendationSong],
    feedback: list[RecommendationFeedback],
    limit: int,
) -> str:
    seed_key = "|".join(song.youtube_id or song.id for song in seeds)
    feedback_key = "|".join(
        f"{item.youtube_id}:{int(item.liked)}:{item.skipped_count}"
        for item in sorted(feedback, key=lambda entry: entry.youtube_id)
    )
    digest = sha1(feedback_key.encode("utf-8")).hexdigest()
    return f"{seed_key}:{limit}:{digest}"


def _mixtape_cache_get(key: str) -> RecommendationResponse | None:
    cached = _MIXTAPE_CACHE.get(key)
    if cached is None:
        return None

    created_at, response = cached
    if time.monotonic() - created_at > _MIXTAPE_CACHE_TTL_SECONDS:
        _MIXTAPE_CACHE.pop(key, None)
        return None

    _MIXTAPE_CACHE.move_to_end(key)
    return response


def _mixtape_cache_put(key: str, response: RecommendationResponse) -> None:
    _MIXTAPE_CACHE[key] = (time.monotonic(), response)
    _MIXTAPE_CACHE.move_to_end(key)
    while len(_MIXTAPE_CACHE) > _MIXTAPE_CACHE_MAX:
        _MIXTAPE_CACHE.popitem(last=False)


def _discovery_cache_key(
    request: DiscoveryRequest,
    seeds: list[RecommendationSong],
    mode: str,
) -> str:
    seed_key = "|".join(song.youtube_id or song.id for song in seeds)
    feedback_key = "|".join(
        f"{item.youtube_id}:{int(item.liked)}:{item.skipped_count}"
        for item in sorted(request.feedback, key=lambda entry: entry.youtube_id)
    )
    exclude_key = "|".join(sorted(request.exclude_ids))
    filters_key = _discovery_filters_cache_key(request.filters)
    context_key = _discovery_context_cache_key(request.context)
    digest = sha1(f"{feedback_key}:{exclude_key}:{filters_key}:{context_key}".encode("utf-8")).hexdigest()
    return f"{mode}:{seed_key}:{request.limit}:{digest}"


def _discovery_filters_cache_key(filters: DiscoveryFilters | None) -> str:
    normalized = _discovery_filters(filters)
    avoid = ",".join(sorted(normalized.avoid_artists))
    return (
        f"mood={normalized.mood or ''}|energy={normalized.energy or ''}|"
        f"novelty={normalized.novelty:.2f}|vocal_bias={normalized.vocal_bias:.2f}|avoid={avoid}|"
        f"max_artist_repeats={normalized.max_artist_repeats or ''}"
    )


def _discovery_context_cache_key(context: DiscoveryContext | None) -> str:
    if context is None:
        return ""

    parts: list[str] = []
    parts.append("fav=" + ",".join(song.youtube_id or song.id for song in context.favorites[:24]))
    parts.append("queue=" + ",".join(song.youtube_id or song.id for song in context.current_queue[:24]))
    parts.append(
        "recent=" + ",".join(song.youtube_id or song.id for song in context.recently_played[:20])
    )
    for playlist in context.playlists[:6]:
        song_key = ",".join(song.youtube_id or song.id for song in playlist.songs[:12])
        parts.append(f"playlist={playlist.name}:{song_key}")
    return "|".join(parts)


def _discovery_cache_get(key: str) -> DiscoveryResponse | None:
    cached = _DISCOVERY_CACHE.get(key)
    if cached is None:
        return None

    created_at, response = cached
    if time.monotonic() - created_at > _MIXTAPE_CACHE_TTL_SECONDS:
        _DISCOVERY_CACHE.pop(key, None)
        return None

    _DISCOVERY_CACHE.move_to_end(key)
    return response


def _discovery_cache_put(key: str, response: DiscoveryResponse) -> None:
    _DISCOVERY_CACHE[key] = (time.monotonic(), response)
    _DISCOVERY_CACHE.move_to_end(key)
    while len(_DISCOVERY_CACHE) > _MIXTAPE_CACHE_MAX:
        _DISCOVERY_CACHE.popitem(last=False)


def _dedupe(songs: list[RecommendationSong]) -> list[RecommendationSong]:
    seen = set()
    unique = []
    for song in songs:
        if song.id in seen:
            continue
        seen.add(song.id)
        unique.append(song)
    return unique


def _profile_songs(
    candidates: list[RecommendationSong],
    recently_played: list[RecommendationSong],
) -> list[RecommendationSong]:
    favorites = [song for song in candidates if song.is_favorite]
    frequent = sorted(candidates, key=lambda song: song.play_count, reverse=True)[:24]
    return [*recently_played[:30], *favorites, *frequent]


def _profile_weight(song: RecommendationSong, index: int) -> float:
    recency = max(0.25, 1.0 - index * 0.035)
    favorite = 1.8 if song.is_favorite else 1.0
    play_count = 1.0 + min(2.5, math.log1p(max(0, song.play_count)) * 0.45)
    return recency * favorite * play_count


def _behavior_score(song: RecommendationSong) -> float:
    favorite = 0.20 if song.is_favorite else 0.0
    play_count = min(0.18, math.log1p(max(0, song.play_count)) * 0.035)
    return favorite + play_count


def _reason(song: RecommendationSong, semantic_score: float, behavior_score: float) -> str:
    if song.is_favorite:
        return "favorite + ML similarity"
    if song.play_count > 0:
        return "listening history + ML similarity"
    if semantic_score >= 0.55:
        return "similar metadata embedding"
    if behavior_score > 0:
        return "behavior match"
    return "ML discovery"


def _song_text(song: RecommendationSong) -> str:
    album = song.album or "Unknown album"
    return (
        f"Song title: {song.title}. Artist: {song.artist}. "
        f"Album: {album}. Source: {song.source}."
    )


def _norm(value: str | None) -> str:
    return (value or "").strip().lower()


def _duration_to_ms(duration: str | None) -> int:
    if not duration:
        return 0
    parts = duration.split(":")
    if not all(part.isdigit() for part in parts):
        return 0
    seconds = 0
    for part in parts:
        seconds = seconds * 60 + int(part)
    return seconds * 1000


def _encode(texts: list[str]) -> np.ndarray:
    if not texts:
        return np.empty((0, 384), dtype=np.float32)
    embeddings = np.asarray(list(_model().embed(texts)), dtype=np.float32)
    norms = np.linalg.norm(embeddings, axis=1, keepdims=True)
    return embeddings / np.clip(norms, 1e-9, None)


def _cosine(a: np.ndarray, b: np.ndarray) -> float:
    denominator = np.linalg.norm(a) * np.linalg.norm(b)
    if denominator == 0:
        return 0.0
    return float(np.dot(a, b) / denominator)
