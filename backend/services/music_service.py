"""music_service.py – wraps ytmusicapi for search, track, and playlist metadata."""

from __future__ import annotations

import logging
from functools import lru_cache

from ytmusicapi import YTMusic

from config import DEFAULT_SEARCH_LIMIT
from models.schemas import (
    PlaylistDetail,
    PlaylistTrack,
    SearchTrack,
    TrackDetail,
)

logger = logging.getLogger(__name__)


@lru_cache(maxsize=1)
def _get_ytmusic() -> YTMusic:
    """Singleton YTMusic client (unauthenticated / public)."""
    return YTMusic()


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
    return tracks


def get_track(video_id: str) -> TrackDetail:
    """Fetch detailed metadata for a single track, plus related tracks."""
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
        watch = yt.get_watch_playlist(video_id, limit=10)
        for t in watch.get("tracks", [])[:10]:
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
    except Exception:
        logger.warning("Could not fetch related tracks for %s", video_id)

    return TrackDetail(
        id=video_id,
        title=title,
        artist=artist,
        album=album,
        duration=_format_duration(duration_sec),
        thumbnail=thumbnail,
        related=related,
    )


def get_related_tracks(video_id: str, limit: int = 25) -> list[SearchTrack]:
    """Fetch watch-next tracks for a seed without loading full song metadata."""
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
    return related


def get_playlist(playlist_id: str) -> PlaylistDetail:
    """Return playlist metadata + its track listing."""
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

    return PlaylistDetail(
        id=playlist_id,
        title=raw.get("title", ""),
        author=raw.get("author", {}).get("name") if isinstance(raw.get("author"), dict) else raw.get("author"),
        description=raw.get("description"),
        thumbnail=_best_thumbnail(raw.get("thumbnails")),
        track_count=len(tracks),
        tracks=tracks,
    )
