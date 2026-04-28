"""Octune Backend – configuration constants."""

# Cache TTL for stream URLs (seconds). YouTube stream URLs typically
# expire after ~6 hours, but we keep a conservative 5-minute window
# so Flutter always gets a fresh, working URL.
STREAM_CACHE_TTL: int = 300  # 5 minutes

# yt-dlp extraction options
YTDL_OPTIONS: dict = {
    "format": "bestaudio/best",
    "quiet": True,
    "no_warnings": True,
    "nocheckcertificate": True,
    "extract_flat": False,
}

# ytmusicapi search defaults
DEFAULT_SEARCH_LIMIT: int = 20
