"""stream_service.py – extracts playable audio URLs via yt-dlp with in-memory TTL cache."""

from __future__ import annotations

import asyncio
import logging
import time
from dataclasses import dataclass
from typing import AsyncIterator

import httpx
import yt_dlp

from config import STREAM_CACHE_TTL, YTDL_OPTIONS

logger = logging.getLogger(__name__)


# ── Cache entry ───────────────────────────────────────────────────────

@dataclass(slots=True)
class _CacheEntry:
    url: str
    expires_at: float


# ── Service ───────────────────────────────────────────────────────────

class StreamService:
    """Thread-safe, async-friendly stream URL extractor with brief caching."""

    def __init__(self, ttl: int = STREAM_CACHE_TTL) -> None:
        self._ttl = ttl
        self._cache: dict[str, _CacheEntry] = {}

    # ── public ────────────────────────────────────────────────────────

    async def get_stream_url(self, video_id: str) -> str:
        """Return a direct audio stream URL, using cache when valid."""
        cached = self._cache.get(video_id)
        if cached and cached.expires_at > time.monotonic():
            logger.debug("Cache HIT for %s", video_id)
            return cached.url

        logger.debug("Cache MISS for %s – extracting…", video_id)
        url = await self._extract(video_id)

        self._cache[video_id] = _CacheEntry(
            url=url,
            expires_at=time.monotonic() + self._ttl,
        )

        # Lazy prune expired entries (keep dict small)
        self._prune()

        return url

    async def open_stream(
        self,
        video_id: str,
        range_header: str | None = None,
    ) -> tuple[httpx.Response, AsyncIterator[bytes]]:
        """Open the resolved stream URL, preserving browser range requests."""
        stream_url = await self.get_stream_url(video_id)
        headers = {
            "User-Agent": YTDL_OPTIONS.get(
                "user_agent",
                "Mozilla/5.0",
            ),
        }
        if range_header:
            headers["Range"] = range_header

        client = httpx.AsyncClient(timeout=None, follow_redirects=True)
        request = client.build_request("GET", stream_url, headers=headers)
        response = await client.send(request, stream=True)
        response.extensions["octune_client"] = client

        async def body() -> AsyncIterator[bytes]:
            try:
                async for chunk in response.aiter_bytes():
                    yield chunk
            finally:
                await self.close_open_stream(response)

        return response, body()

    async def close_open_stream(self, response: httpx.Response) -> None:
        """Close an opened upstream response and its owning client."""
        await response.aclose()
        client = response.extensions.get("octune_client")
        if isinstance(client, httpx.AsyncClient):
            await client.aclose()

    # ── private ───────────────────────────────────────────────────────

    async def _extract(self, video_id: str) -> str:
        """Run yt-dlp in a threadpool so we never block the event loop."""
        loop = asyncio.get_running_loop()
        return await loop.run_in_executor(None, self._extract_sync, video_id)

    @staticmethod
    def _extract_sync(video_id: str) -> str:
        """Synchronous yt-dlp extraction – called inside executor."""
        yt_url = f"https://music.youtube.com/watch?v={video_id}"

        with yt_dlp.YoutubeDL(YTDL_OPTIONS) as ydl:
            info = ydl.extract_info(yt_url, download=False)

        if not info:
            raise RuntimeError(f"yt-dlp returned no info for {video_id}")

        # Direct URL on the top-level info dict
        url = info.get("url")
        if url:
            return url

        # Sometimes the best format is nested under "requested_formats"
        formats = info.get("requested_formats") or []
        for fmt in formats:
            if fmt.get("url"):
                return fmt["url"]

        # Fallback: pick highest-quality audio-only format manually
        all_formats = info.get("formats") or []
        audio_fmts = [f for f in all_formats if f.get("acodec") != "none" and f.get("vcodec") in (None, "none")]
        if audio_fmts:
            best = max(audio_fmts, key=lambda f: f.get("abr") or 0)
            if best.get("url"):
                return best["url"]

        raise RuntimeError(f"Could not resolve a stream URL for {video_id}")

    def _prune(self) -> None:
        """Remove expired entries to prevent unbounded growth."""
        now = time.monotonic()
        expired = [k for k, v in self._cache.items() if v.expires_at <= now]
        for k in expired:
            del self._cache[k]


# Module-level singleton so all requests share the same cache.
stream_service = StreamService()
