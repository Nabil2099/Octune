"""stream_service.py – extracts playable audio URLs via yt-dlp with in-memory TTL cache."""

from __future__ import annotations

import asyncio
import logging
import time
from dataclasses import dataclass
from typing import AsyncIterator

import httpx
import yt_dlp
from yt_dlp.utils import DownloadError

from config import STREAM_CACHE_TTL, get_ytdl_options

logger = logging.getLogger(__name__)


class YouTubeAuthRequiredError(RuntimeError):
    """Raised when YouTube requires cookies/sign-in for extraction."""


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
        self._locks: dict[str, asyncio.Lock] = {}
        self._max_cache_entries = 256

    # ── public ────────────────────────────────────────────────────────

    async def get_stream_url(self, video_id: str) -> str:
        """Return a direct audio stream URL, using cache when valid."""
        cached = self._cache.get(video_id)
        if cached and cached.expires_at > time.monotonic():
            logger.info("stream cache hit id=%s", video_id)
            return cached.url

        lock = self._locks.setdefault(video_id, asyncio.Lock())
        async with lock:
            cached = self._cache.get(video_id)
            if cached and cached.expires_at > time.monotonic():
                logger.info("stream cache hit_after_wait id=%s", video_id)
                return cached.url

            logger.info("stream cache miss id=%s", video_id)
            started = time.perf_counter()
            try:
                url = await asyncio.wait_for(self._extract(video_id), timeout=24)
            except TimeoutError as exc:
                raise RuntimeError(f"Timed out resolving stream URL for {video_id}") from exc
            logger.info(
                "stream extracted id=%s duration_ms=%d",
                video_id,
                int((time.perf_counter() - started) * 1000),
            )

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
        ytdl_options = get_ytdl_options()
        headers = {
            "User-Agent": ytdl_options.get(
                "user_agent",
                "Mozilla/5.0",
            ),
        }
        if range_header:
            headers["Range"] = range_header

        response = await self._open_upstream(video_id, headers)
        if response.status_code in {403, 404, 410}:
            await self.close_open_stream(response)
            self._cache.pop(video_id, None)
            logger.info("stream upstream expired id=%s status=%s", video_id, response.status_code)
            response = await self._open_upstream(video_id, headers)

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

    async def _open_upstream(
        self,
        video_id: str,
        headers: dict[str, str],
    ) -> httpx.Response:
        started = time.perf_counter()
        stream_url = await self.get_stream_url(video_id)
        timeout = httpx.Timeout(connect=8.0, read=20.0, write=8.0, pool=8.0)
        client = httpx.AsyncClient(timeout=timeout, follow_redirects=True)
        try:
            request = client.build_request("GET", stream_url, headers=headers)
            response = await client.send(request, stream=True)
            logger.info(
                "stream upstream opened id=%s status=%s duration_ms=%d",
                video_id,
                response.status_code,
                int((time.perf_counter() - started) * 1000),
            )
        except Exception:
            await client.aclose()
            raise
        response.extensions["octune_client"] = client
        return response

    @staticmethod
    def _extract_sync(video_id: str) -> str:
        """Synchronous yt-dlp extraction – called inside executor."""
        yt_url = f"https://music.youtube.com/watch?v={video_id}"

        try:
            with yt_dlp.YoutubeDL(get_ytdl_options()) as ydl:
                info = ydl.extract_info(yt_url, download=False)
        except DownloadError as exc:
            message = str(exc)
            if _requires_youtube_auth(message):
                raise YouTubeAuthRequiredError(
                    "YouTube is requiring sign-in/cookies for this video on "
                    "the deployed server. Configure YTDLP_COOKIES_B64 or "
                    "YTDLP_COOKIE_FILE for yt-dlp."
                ) from exc
            raise RuntimeError(_safe_yt_dlp_error(message)) from exc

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
        if len(self._cache) > self._max_cache_entries:
            oldest = sorted(self._cache.items(), key=lambda item: item[1].expires_at)
            for key, _ in oldest[: len(self._cache) - self._max_cache_entries]:
                self._cache.pop(key, None)
        for key in list(self._locks):
            if key not in self._cache and not self._locks[key].locked():
                self._locks.pop(key, None)


# Module-level singleton so all requests share the same cache.
stream_service = StreamService()


def _requires_youtube_auth(message: str) -> bool:
    normalized = message.lower()
    return "sign in to confirm" in normalized or "not a bot" in normalized


def _safe_yt_dlp_error(message: str) -> str:
    first_line = message.splitlines()[0] if message else "yt-dlp extraction failed"
    return first_line[:240]
