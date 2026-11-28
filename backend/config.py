"""Octune Backend – configuration constants."""

from __future__ import annotations

import os
from pathlib import Path
from tempfile import gettempdir

if os.environ.get("VERCEL") == "1":
    FASTEMBED_CACHE_DIR = "/tmp/fastembed"
    os.environ.setdefault("HF_HOME", "/tmp/fastembed/huggingface")
else:
    FASTEMBED_CACHE_DIR = os.environ.get(
        "FASTEMBED_CACHE_DIR", str(Path(gettempdir()) / "fastembed")
    )

# ytmusicapi search defaults
DEFAULT_SEARCH_LIMIT: int = 20

# Backend endpoint guards. These keep the Flutter app from hanging forever when
# upstream services are slow.
SEARCH_TIMEOUT_SECONDS: int = 10
TRACK_TIMEOUT_SECONDS: int = 12
PLAYLIST_TIMEOUT_SECONDS: int = 18
RECOMMENDATION_TIMEOUT_SECONDS: int = 45
MIXTAPE_TIMEOUT_SECONDS: int = 55
LYRICS_TIMEOUT_SECONDS: int = 12
DISCOVERY_TIMEOUT_SECONDS: int = 65
