"""Pydantic response schemas – kept thin for minimal JSON payloads."""

from __future__ import annotations

from pydantic import BaseModel, Field


# ── Search ────────────────────────────────────────────────────────────

class SearchTrack(BaseModel):
    """Minimal track object returned by /search."""

    id: str
    title: str
    artist: str
    thumbnail: str | None = None
    duration: str | None = None  # "mm:ss"


class SearchResponse(BaseModel):
    results: list[SearchTrack]


# ── Track detail ──────────────────────────────────────────────────────

class TrackDetail(BaseModel):
    """Full metadata returned by /track."""

    id: str
    title: str
    artist: str
    album: str | None = None
    duration: str | None = None
    thumbnail: str | None = None
    related: list[SearchTrack] = []


# ── Playlist ──────────────────────────────────────────────────────────

class PlaylistTrack(BaseModel):
    id: str
    title: str
    artist: str
    thumbnail: str | None = None
    duration: str | None = None


class PlaylistDetail(BaseModel):
    id: str
    title: str
    author: str | None = None
    description: str | None = None
    thumbnail: str | None = None
    track_count: int = 0
    tracks: list[PlaylistTrack] = []


# ── Stream ────────────────────────────────────────────────────────────

class StreamResponse(BaseModel):
    url: str


class PrefetchStreamsRequest(BaseModel):
    ids: list[str]


class PrefetchStreamFailure(BaseModel):
    id: str
    error: str


class PrefetchStreamsResponse(BaseModel):
    prefetched: list[str]
    failed: list[PrefetchStreamFailure] = []


# ── Lyrics ────────────────────────────────────────────────────────────

class LyricLine(BaseModel):
    start_ms: int
    end_ms: int | None = None
    text: str


class LyricsResponse(BaseModel):
    status: str
    plain_text: str | None = None
    synced_lines: list[LyricLine] = []
    provider: str | None = None
    language: str | None = None


# ── Recommendations ──────────────────────────────────────────────────

class RecommendationSong(BaseModel):
    id: str
    title: str
    artist: str
    album: str | None = None
    duration_ms: int = 0
    source: str = "local"
    local_path: str | None = None
    youtube_id: str | None = None
    thumbnail_url: str | None = None
    artwork_path: str | None = None
    is_favorite: bool = False
    play_count: int = 0


class RecommendationRequest(BaseModel):
    candidates: list[RecommendationSong]
    recently_played: list[RecommendationSong] = []
    limit: int = 12


class RecommendationFeedback(BaseModel):
    youtube_id: str
    title: str | None = None
    artist: str | None = None
    album: str | None = None
    liked: bool = False
    skipped_count: int = 0


class DiscoveryPlaylistContext(BaseModel):
    name: str
    songs: list[RecommendationSong] = []


class DiscoveryContext(BaseModel):
    favorites: list[RecommendationSong] = []
    playlists: list[DiscoveryPlaylistContext] = []
    current_queue: list[RecommendationSong] = []
    recently_played: list[RecommendationSong] = []


class MixtapeRequest(BaseModel):
    seeds: list[RecommendationSong]
    feedback: list[RecommendationFeedback] = []
    limit: int = 12


class DiscoveryFilters(BaseModel):
    mood: str | None = None
    energy: str | None = None
    novelty: float | None = None
    vocal_bias: float | None = None
    avoid_artists: list[str] = Field(default_factory=list)
    max_artist_repeats: int | None = None


class DiscoveryRequest(BaseModel):
    mode: str = "mixtape"
    seeds: list[RecommendationSong]
    feedback: list[RecommendationFeedback] = []
    context: DiscoveryContext | None = None
    exclude_ids: list[str] = []
    limit: int = 12
    filters: DiscoveryFilters = Field(default_factory=DiscoveryFilters)


class RecommendationItem(BaseModel):
    song: RecommendationSong
    score: float
    reason: str


class RecommendationResponse(BaseModel):
    model: str
    recommendations: list[RecommendationItem]


class DiscoveryItem(BaseModel):
    song: RecommendationSong
    score: float
    reason: str
    source_seed_id: str | None = None
    badges: list[str] = []
    explanation: dict[str, float | str] = Field(default_factory=dict)


class DiscoverySection(BaseModel):
    id: str
    title: str
    subtitle: str | None = None
    items: list[DiscoveryItem] = []


class DiscoveryResponse(BaseModel):
    model: str
    mode: str
    sections: list[DiscoverySection] = []


# ── Error ─────────────────────────────────────────────────────────────

class ErrorResponse(BaseModel):
    detail: str


class HealthComponent(BaseModel):
    status: str
    detail: str | None = None
    latency_ms: int | None = None


class HealthResponse(BaseModel):
    status: str
    version: str
    upstream: HealthComponent
    streaming: HealthComponent
    discovery: HealthComponent
    latency_ms: int
