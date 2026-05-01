"""Octune Backend – configuration constants."""

from __future__ import annotations

import base64
import os
from functools import lru_cache
from pathlib import Path

# Cache TTL for stream URLs (seconds). YouTube stream URLs typically
# expire after ~6 hours, but we keep a conservative 5-minute window
# so Flutter always gets a fresh, working URL.
STREAM_CACHE_TTL: int = 1800  # 30 minutes

# yt-dlp extraction options
YTDL_OPTIONS: dict = {
    "format": "bestaudio[ext=m4a]/bestaudio/best",
    "quiet": True,
    "no_warnings": True,
    "nocheckcertificate": True,
    "extract_flat": False,
    "noplaylist": True,
    "socket_timeout": 8,
    "retries": 1,
    "fragment_retries": 1,
    "extractor_retries": 1,
}


@lru_cache(maxsize=1)
def get_ytdl_options() -> dict:
    """Return yt-dlp options, optionally adding a cookie file from env."""
    options = dict(YTDL_OPTIONS)
    cookie_file = _resolve_cookie_file()
    if cookie_file:
        options["cookiefile"] = cookie_file
    return options


def _resolve_cookie_file() -> str | None:
    cookie_file = os.getenv("YTDLP_COOKIE_FILE") or os.getenv("YTDL_COOKIE_FILE")
    if cookie_file:
        if not Path(cookie_file).is_file():
            raise RuntimeError("Configured yt-dlp cookie file does not exist")
        return cookie_file

    cookies_b64 = os.getenv("YTDLP_COOKIES_B64") or os.getenv("YTDL_COOKIES_B64")
    if not cookies_b64:
        return None

    cookie_path = Path("/tmp/octune_youtube_cookies.txt")
    cookie_bytes = base64.b64decode(cookies_b64, validate=True)
    cookie_path.write_bytes(cookie_bytes)
    cookie_path.chmod(0o600)
    return str(cookie_path)

# ytmusicapi search defaults
DEFAULT_SEARCH_LIMIT: int = 20

# Backend endpoint guards. These keep the Flutter app from hanging forever when
# YouTube Music or yt-dlp is having a bad day.
SEARCH_TIMEOUT_SECONDS: int = 10
TRACK_TIMEOUT_SECONDS: int = 12
PLAYLIST_TIMEOUT_SECONDS: int = 18
RECOMMENDATION_TIMEOUT_SECONDS: int = 45
MIXTAPE_TIMEOUT_SECONDS: int = 55
LYRICS_TIMEOUT_SECONDS: int = 12
DISCOVERY_TIMEOUT_SECONDS: int = 65
