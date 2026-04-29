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
    "noplaylist": True,
    "socket_timeout": 10,
    "retries": 2,
    "fragment_retries": 2,
    "extractor_retries": 2,
}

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
