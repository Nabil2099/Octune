"""Lyrics lookup and normalization for Octune.

LRCLIB is intentionally the only v1 provider: it is keyless and can return
both synced LRC and plain lyrics. The service stays conservative to avoid
showing the wrong words for weak metadata matches.
"""

from __future__ import annotations

import logging
import re
import time
import unicodedata
from collections import OrderedDict
from collections.abc import Hashable
from dataclasses import dataclass
from typing import Any, Generic, TypeVar

import httpx

from models.schemas import LyricLine, LyricsResponse

logger = logging.getLogger(__name__)
T = TypeVar("T")

LRCLIB_BASE_URL = "https://lrclib.net/api"
_TIMESTAMP_RE = re.compile(r"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]")
_FEAT_RE = re.compile(
    r"(\(|\[)?\b(feat|featuring|ft)\.?\s+[^)\]]+(\)|\])?",
    flags=re.IGNORECASE,
)
_BRACKET_NOISE_RE = re.compile(
    r"[\[(](official|audio|video|lyrics?|lyric video|remaster(?:ed)?|live)[^\])]*[\])]",
    flags=re.IGNORECASE,
)
_PUNCT_RE = re.compile(r"[^\w\s\u0600-\u06ff]+", flags=re.UNICODE)


@dataclass(slots=True)
class _CacheEntry(Generic[T]):
    value: T
    expires_at: float


class _TTLCache(Generic[T]):
    def __init__(self, ttl: int, max_size: int) -> None:
        self._ttl = ttl
        self._max_size = max_size
        self._items: OrderedDict[Hashable, _CacheEntry[T]] = OrderedDict()

    def get(self, key: Hashable) -> T | None:
        now = time.monotonic()
        entry = self._items.get(key)
        if entry is None:
            return None
        if entry.expires_at <= now:
            self._items.pop(key, None)
            return None
        self._items.move_to_end(key)
        return entry.value

    def put(self, key: Hashable, value: T) -> None:
        self._items[key] = _CacheEntry(
            value=value,
            expires_at=time.monotonic() + self._ttl,
        )
        self._items.move_to_end(key)
        while len(self._items) > self._max_size:
            self._items.popitem(last=False)


_lyrics_cache: _TTLCache[LyricsResponse] = _TTLCache(ttl=60 * 30, max_size=256)


class LyricsProviderError(RuntimeError):
    """Raised when the upstream lyrics provider is unavailable."""


def normalize_text(value: str | None) -> str:
    if not value:
        return ""
    text = unicodedata.normalize("NFKC", value).lower()
    text = _FEAT_RE.sub(" ", text)
    text = _BRACKET_NOISE_RE.sub(" ", text)
    text = _PUNCT_RE.sub(" ", text)
    return " ".join(text.split())


def parse_lrc(synced_lyrics: str | None) -> list[LyricLine]:
    if not synced_lyrics:
        return []

    lines: list[LyricLine] = []
    for raw_line in synced_lyrics.splitlines():
        matches = list(_TIMESTAMP_RE.finditer(raw_line))
        if not matches:
            continue

        text = _TIMESTAMP_RE.sub("", raw_line).strip()
        if not text:
            continue

        for match in matches:
            minutes = int(match.group(1))
            seconds = int(match.group(2))
            fraction = match.group(3) or "0"
            if seconds >= 60:
                continue

            if len(fraction) == 1:
                millis = int(fraction) * 100
            elif len(fraction) == 2:
                millis = int(fraction) * 10
            else:
                millis = int(fraction[:3].ljust(3, "0"))

            lines.append(
                LyricLine(
                    start_ms=(minutes * 60 + seconds) * 1000 + millis,
                    text=text,
                )
            )

    lines.sort(key=lambda line: line.start_ms)
    normalized: list[LyricLine] = []
    for index, line in enumerate(lines):
        next_start = lines[index + 1].start_ms if index + 1 < len(lines) else None
        normalized.append(
            LyricLine(
                start_ms=line.start_ms,
                end_ms=next_start if next_start and next_start > line.start_ms else None,
                text=line.text,
            )
        )
    return normalized


def _plain_from_synced(lines: list[LyricLine]) -> str | None:
    text = "\n".join(line.text for line in lines if line.text.strip()).strip()
    return text or None


def _duration_close(candidate: dict[str, Any], duration: int | None) -> bool:
    if duration is None:
        return True
    raw = candidate.get("duration")
    if raw is None:
        return True
    try:
        return abs(int(raw) - duration) <= 4
    except (TypeError, ValueError):
        return True


def _candidate_score(
    candidate: dict[str, Any],
    *,
    title: str,
    artist: str,
    duration: int | None,
) -> float:
    wanted_title = normalize_text(title)
    wanted_artist = normalize_text(artist)
    candidate_title = normalize_text(
        candidate.get("trackName") or candidate.get("name") or candidate.get("title")
    )
    candidate_artist = normalize_text(candidate.get("artistName") or candidate.get("artist"))

    if not wanted_title or not candidate_title:
        return 0.0

    score = 0.0
    if candidate_title == wanted_title:
        score += 0.6
    elif wanted_title in candidate_title or candidate_title in wanted_title:
        score += 0.42

    if wanted_artist and candidate_artist:
        wanted_tokens = set(wanted_artist.split())
        candidate_tokens = set(candidate_artist.split())
        overlap = wanted_tokens & candidate_tokens
        if wanted_artist == candidate_artist:
            score += 0.35
        elif overlap:
            score += min(0.28, len(overlap) / max(len(wanted_tokens), 1) * 0.28)

    if _duration_close(candidate, duration):
        score += 0.12
    return min(score, 1.0)


def _normalize_payload(payload: dict[str, Any]) -> LyricsResponse:
    synced_lines = parse_lrc(payload.get("syncedLyrics"))
    plain_text = (payload.get("plainLyrics") or "").strip() or _plain_from_synced(synced_lines)
    status = "synced" if synced_lines else "plain" if plain_text else "not_found"

    return LyricsResponse(
        status=status,
        plain_text=plain_text,
        synced_lines=synced_lines,
        provider="lrclib" if status != "not_found" else None,
        language=payload.get("language"),
    )


def _not_found() -> LyricsResponse:
    return LyricsResponse(status="not_found", synced_lines=[])


def _request_json(path: str, params: dict[str, Any]) -> Any | None:
    timeout = httpx.Timeout(connect=4.0, read=7.0, write=4.0, pool=4.0)
    headers = {"User-Agent": "Octune/1.0 (https://github.com/octune)"}

    for attempt in range(2):
        try:
            response = httpx.get(
                f"{LRCLIB_BASE_URL}{path}",
                params={k: v for k, v in params.items() if v not in (None, "")},
                headers=headers,
                timeout=timeout,
            )
            if response.status_code == 404:
                return None
            response.raise_for_status()
            return response.json()
        except (httpx.TimeoutException, httpx.HTTPStatusError, httpx.RequestError) as exc:
            if attempt == 0:
                time.sleep(0.25)
                continue
            logger.warning("LRCLIB request failed for %s: %s", path, exc)
            raise LyricsProviderError("Lyrics provider unavailable") from exc
        except ValueError as exc:
            logger.warning("LRCLIB returned invalid JSON for %s: %s", path, exc)
            raise LyricsProviderError("Lyrics provider returned invalid data") from exc
    return None


def _search_lrclib(
    *,
    title: str,
    artist: str,
    duration: int | None,
) -> dict[str, Any] | None:
    raw = _request_json("/search", {"q": f"{title} {artist}".strip()})
    if not isinstance(raw, list):
        return None

    scored = sorted(
        (
            (_candidate_score(candidate, title=title, artist=artist, duration=duration), candidate)
            for candidate in raw
            if isinstance(candidate, dict)
        ),
        key=lambda item: item[0],
        reverse=True,
    )
    if not scored or scored[0][0] < 0.72:
        return None
    return scored[0][1]


def get_lyrics(
    song_id: str,
    title: str,
    artist: str,
    album: str | None = None,
    duration: int | None = None,
) -> LyricsResponse:
    cache_key = (
        song_id.strip(),
        normalize_text(title),
        normalize_text(artist),
        normalize_text(album),
        duration,
    )
    cached = _lyrics_cache.get(cache_key)
    if cached is not None:
        return cached

    exact_failed = False
    try:
        payload = _request_json(
            "/get",
            {
                "track_name": title,
                "artist_name": artist,
                "album_name": album,
                "duration": duration,
            },
        )
    except LyricsProviderError:
        exact_failed = True
        payload = None

    if not isinstance(payload, dict):
        try:
            payload = _search_lrclib(title=title, artist=artist, duration=duration)
        except LyricsProviderError:
            if exact_failed:
                raise
            raise

    response = _normalize_payload(payload) if isinstance(payload, dict) else _not_found()
    _lyrics_cache.put(cache_key, response)
    return response
