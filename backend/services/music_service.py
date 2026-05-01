"""music_service.py – wraps ytmusicapi for search, track, and playlist metadata."""

from __future__ import annotations

import logging
import threading
import time
from collections import OrderedDict
from collections.abc import Hashable
from dataclasses import dataclass
from typing import Generic, TypeVar

from ytmusicapi import YTMusic

from config import DEFAULT_SEARCH_LIMIT
from models.schemas import (
    PlaylistDetail,
    PlaylistTrack,
    SearchTrack,
    TrackDetail,
)

logger = logging.getLogger(__name__)
T = TypeVar("T")


@dataclass(slots=True)
class _CacheEntry(Generic[T]):
    value: T
    expires_at: float


class _TTLCache(Generic[T]):
    def __init__(self, ttl: int, max_size: int) -> None:
        self._ttl = ttl
        self._max_size = max_size
        self._items: OrderedDict[Hashable, _CacheEntry[T]] = OrderedDict()
        self._lock = threading.Lock()

    def get(self, key: Hashable) -> T | None:
        now = time.monotonic()
        with self._lock:
            entry = self._items.get(key)
            if entry is None:
                return None
            if entry.expires_at <= now:
                self._items.pop(key, None)
                return None
            self._items.move_to_end(key)
            return entry.value

    def put(self, key: Hashable, value: T) -> None:
        with self._lock:
            self._items[key] = _CacheEntry(
                value=value,
                expires_at=time.monotonic() + self._ttl,
            )
            self._items.move_to_end(key)
            while len(self._items) > self._max_size:
                self._items.popitem(last=False)


_thread_local = threading.local()
_search_cache: _TTLCache[list[SearchTrack]] = _TTLCache(ttl=90, max_size=128)
_track_cache: _TTLCache[TrackDetail] = _TTLCache(ttl=10 * 60, max_size=128)
_related_cache: _TTLCache[list[SearchTrack]] = _TTLCache(ttl=10 * 60, max_size=256)
_playlist_cache: _TTLCache[PlaylistDetail] = _TTLCache(ttl=10 * 60, max_size=32)


def _get_ytmusic() -> YTMusic:
    """Thread-local YTMusic client (unauthenticated / public)."""
    client = getattr(_thread_local, "ytmusic", None)
    if client is None:
        client = YTMusic()
        _thread_local.ytmusic = client
    return client


# ── Helpers ───────────────────────────────────────────────────────────

def _best_thumbnail(thumbs: list[dict] | None) -> str | None:
    """Pick the highest-resolution thumbnail URL from a ytmusicapi list."""
    if not thumbs:
        return None
    return max(thumbs, key=lambda t: t.get("width", 0)).get("url")


def _format_duration(seconds: int | None) -> str | None:
    """Convert total seconds → 'mm:ss' string."""
    if seconds is None:
        return None
    m, s = divmod(seconds, 60)
    return f"{m}:{s:02d}"


def _extract_artist(item: dict) -> str:
    """Safely pull the first artist name from a ytmusicapi result dict."""
    artists = item.get("artists")
    if artists and isinstance(artists, list):
        return artists[0].get("name", "Unknown")
    return item.get("artist", "Unknown")


# ── Public API ────────────────────────────────────────────────────────

def search_songs(query: str, limit: int = DEFAULT_SEARCH_LIMIT) -> list[SearchTrack]:
    """Search YouTube Music for songs matching *query*."""
    started = time.perf_counter()
    normalized = " ".join(query.strip().split()).lower()
    cache_key = (normalized, limit)
    cached = _search_cache.get(cache_key)
    if cached is not None:
        logger.info(
            "ytmusic search cache_hit q=%r limit=%d results=%d duration_ms=%d",
            query,
            limit,
            len(cached),
            int((time.perf_counter() - started) * 1000),
        )
        return list(cached)

    yt = _get_ytmusic()
    raw = yt.search(query, filter="songs", limit=limit)

    tracks: list[SearchTrack] = []
    for item in raw:
        video_id = item.get("videoId")
        if not video_id:
            continue
        tracks.append(
            SearchTrack(
                id=video_id,
                title=item.get("title", ""),
                artist=_extract_artist(item),
                thumbnail=_best_thumbnail(item.get("thumbnails")),
                duration=item.get("duration"),  # ytmusicapi already returns "m:ss"
            )
        )
    _search_cache.put(cache_key, tracks)
    logger.info(
        "ytmusic search q=%r limit=%d results=%d duration_ms=%d",
        query,
        limit,
        len(tracks),
        int((time.perf_counter() - started) * 1000),
    )
    return tracks


def get_track(video_id: str) -> TrackDetail:
    """Fetch detailed metadata for a single track, plus related tracks."""
    cached = _track_cache.get(video_id)
    if cached is not None:
        return cached

    yt = _get_ytmusic()
    info = yt.get_song(video_id)

    vd = info.get("videoDetails", {})
    title = vd.get("title", "")
    artist = vd.get("author", "Unknown")
    duration_sec = int(vd.get("lengthSeconds", 0))
    thumbnail = _best_thumbnail(vd.get("thumbnail", {}).get("thumbnails"))

    # Attempt to grab album from microformat or playability
    mf = info.get("microformat", {}).get("microformatDataRenderer", {})
    album = mf.get("albumName")

    # Related / watch-next tracks
    related: list[SearchTrack] = []
    try:
        related = get_related_tracks(video_id, limit=10)
    except Exception:
        logger.warning("Could not fetch related tracks for %s", video_id)

    detail = TrackDetail(
        id=video_id,
        title=title,
        artist=artist,
        album=album,
        duration=_format_duration(duration_sec),
        thumbnail=thumbnail,
        related=related,
    )
    _track_cache.put(video_id, detail)
    return detail


def get_related_tracks(video_id: str, limit: int = 25) -> list[SearchTrack]:
    """Fetch watch-next tracks for a seed without loading full song metadata."""
    cache_key = (video_id, limit)
    cached = _related_cache.get(cache_key)
    if cached is not None:
        return list(cached)

    yt = _get_ytmusic()
    watch = yt.get_watch_playlist(video_id, limit=limit)

    related: list[SearchTrack] = []
    for t in watch.get("tracks", [])[:limit]:
        tid = t.get("videoId")
        if tid and tid != video_id:
            related.append(
                SearchTrack(
                    id=tid,
                    title=t.get("title", ""),
                    artist=_extract_artist(t),
                    thumbnail=_best_thumbnail(t.get("thumbnail")),
                    duration=t.get("length") or t.get("duration"),
                )
            )
    _related_cache.put(cache_key, related)
    return related


def get_playlist(playlist_id: str) -> PlaylistDetail:
    """Return playlist metadata + its track listing."""
    cached = _playlist_cache.get(playlist_id)
    if cached is not None:
        return cached

    yt = _get_ytmusic()
    raw = yt.get_playlist(playlist_id, limit=200)

    tracks: list[PlaylistTrack] = []
    for t in raw.get("tracks", []):
        vid = t.get("videoId")
        if not vid:
            continue
        tracks.append(
            PlaylistTrack(
                id=vid,
                title=t.get("title", ""),
                artist=_extract_artist(t),
                thumbnail=_best_thumbnail(t.get("thumbnails")),
                duration=t.get("duration"),
            )
        )

    detail = PlaylistDetail(
        id=playlist_id,
        title=raw.get("title", ""),
        author=raw.get("author", {}).get("name") if isinstance(raw.get("author"), dict) else raw.get("author"),
        description=raw.get("description"),
        thumbnail=_best_thumbnail(raw.get("thumbnails")),
        track_count=len(tracks),
        tracks=tracks,
    )
    _playlist_cache.put(playlist_id, detail)
    return detail
