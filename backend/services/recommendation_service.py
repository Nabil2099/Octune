"""ML-powered music recommendations using a pretrained embedding model."""

from __future__ import annotations

import logging
import math
import time
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor, as_completed
from functools import lru_cache
from hashlib import sha1

from fastembed import TextEmbedding
import numpy as np

from models.schemas import (
    MixtapeRequest,
    RecommendationFeedback,
    RecommendationItem,
    RecommendationRequest,
    RecommendationResponse,
    RecommendationSong,
)
from services.music_service import get_related_tracks

logger = logging.getLogger("octune.recommendations")

MODEL_NAME = "sentence-transformers/all-MiniLM-L6-v2"
_MIXTAPE_CACHE_TTL_SECONDS = 10 * 60
_MIXTAPE_CACHE_MAX = 64
_MIXTAPE_CACHE: OrderedDict[str, tuple[float, RecommendationResponse]] = OrderedDict()


@lru_cache(maxsize=1)
def _model() -> TextEmbedding:
    """Load the pretrained model once per backend process."""
    logger.info("Loading recommendation model: %s", MODEL_NAME)
    return TextEmbedding(model_name=MODEL_NAME)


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
