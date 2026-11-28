"""Octune API – FastAPI backend for the Octune YouTube Music client.

Run with:
    uvicorn main:app --reload
"""

from __future__ import annotations

import asyncio
import logging
import time
from collections.abc import Callable
from typing import TypeVar
from urllib.parse import urlparse

import httpx
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response

from models.schemas import (
    DiscoveryRequest,
    DiscoveryResponse,
    ErrorResponse,
    HealthComponent,
    HealthResponse,
    LyricsResponse,
    MixtapeRequest,
    PlaylistDetail,
    RecommendationRequest,
    RecommendationResponse,
    SearchResponse,
    TrackDetail,
)
from services.lyrics_service import get_lyrics
from services.music_service import get_playlist, get_track, search_songs
from services.recommendation_service import MODEL_NAME
from services.recommendation_service import create_discovery, create_mixtape, recommend_music
from config import (
    DISCOVERY_TIMEOUT_SECONDS,
    MIXTAPE_TIMEOUT_SECONDS,
    LYRICS_TIMEOUT_SECONDS,
    PLAYLIST_TIMEOUT_SECONDS,
    RECOMMENDATION_TIMEOUT_SECONDS,
    SEARCH_TIMEOUT_SECONDS,
    TRACK_TIMEOUT_SECONDS,
)

# ── Logging ───────────────────────────────────────────────────────────

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s  %(levelname)-8s  %(name)s  %(message)s",
)
logger = logging.getLogger("octune")
T = TypeVar("T")

ALLOWED_THUMBNAIL_HOSTS = {
    "lh3.googleusercontent.com",
    "yt3.googleusercontent.com",
    "yt3.ggpht.com",
    "i.ytimg.com",
}

# ── App ───────────────────────────────────────────────────────────────

app = FastAPI(
    title="Octune API",
    description="Backend API for the Octune music player — YouTube Music metadata, lyrics, and recommendations.",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["GET", "HEAD", "POST"],
    allow_headers=["*"],
)


# ── Health ────────────────────────────────────────────────────────────

async def _run_blocking(
    func: Callable[..., T],
    *args,
    timeout: int,
) -> T:
    loop = asyncio.get_running_loop()
    try:
        return await asyncio.wait_for(
            loop.run_in_executor(None, func, *args),
            timeout=timeout,
        )
    except TimeoutError as exc:
        raise HTTPException(
            status_code=504,
            detail="Backend upstream request timed out. Try again.",
        ) from exc


@app.get("/", tags=["health"])
async def index():
    return {"status": "ok", "service": "octune-api"}


@app.get("/health", tags=["health"])
async def health():
    return {"status": "ok"}


@app.get("/health/details", response_model=HealthResponse, tags=["health"])
async def health_detail():
    started = time.perf_counter()
    upstream = await _check_upstream()
    streaming = HealthComponent(status="ok", detail="Resolved on the client")
    discovery = _check_discovery()
    status = "ok"
    if any(component.status == "error" for component in (upstream, discovery)):
        status = "degraded"
    return HealthResponse(
        status=status,
        version=app.version,
        upstream=upstream,
        streaming=streaming,
        discovery=discovery,
        latency_ms=int((time.perf_counter() - started) * 1000),
    )


async def _check_upstream() -> HealthComponent:
    started = time.perf_counter()
    try:
        await _run_blocking(
            search_songs,
            "octune",
            1,
            timeout=min(SEARCH_TIMEOUT_SECONDS, 5),
        )
        return HealthComponent(
            status="ok",
            detail="YouTube Music search reachable",
            latency_ms=int((time.perf_counter() - started) * 1000),
        )
    except Exception as exc:
        return HealthComponent(
            status="error",
            detail=str(exc)[:180],
            latency_ms=int((time.perf_counter() - started) * 1000),
        )


def _check_discovery() -> HealthComponent:
    return HealthComponent(status="ok", detail=MODEL_NAME)


# ── Thumbnails ────────────────────────────────────────────────────────

@app.api_route(
    "/thumbnail",
    methods=["GET", "HEAD"],
    responses={400: {"model": ErrorResponse}, 502: {"model": ErrorResponse}},
    tags=["music"],
    summary="Proxy a YouTube thumbnail for Flutter web",
)
async def thumbnail(
    url: str = Query(..., min_length=1, description="Remote thumbnail URL"),
):
    """Fetches approved remote artwork so web clients can avoid CORS failures."""
    parsed = urlparse(url)
    if parsed.scheme not in {"http", "https"}:
        raise HTTPException(status_code=400, detail="Unsupported thumbnail URL scheme")
    if parsed.hostname not in ALLOWED_THUMBNAIL_HOSTS:
        raise HTTPException(status_code=400, detail="Thumbnail host is not allowed")

    try:
        async with httpx.AsyncClient(timeout=8.0, follow_redirects=True) as client:
            upstream = await client.get(url)
            upstream.raise_for_status()
    except httpx.HTTPError as exc:
        logger.warning("Thumbnail proxy failed for %r: %s", url, exc)
        raise HTTPException(status_code=502, detail="Could not fetch thumbnail") from exc

    content_type = upstream.headers.get("content-type", "image/jpeg")
    if not content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="URL did not return an image")

    return Response(
        content=upstream.content,
        media_type=content_type,
        headers={"Cache-Control": "public, max-age=86400"},
    )


# ── Search ────────────────────────────────────────────────────────────

@app.get(
    "/search",
    response_model=SearchResponse,
    responses={400: {"model": ErrorResponse}},
    tags=["music"],
    summary="Search YouTube Music for songs",
)
async def search(
    q: str = Query(..., min_length=1, description="Search query"),
    limit: int = Query(20, ge=1, le=50, description="Max results"),
):
    """Uses ytmusicapi to search for songs matching the query."""
    started = time.perf_counter()
    try:
        results = await _run_blocking(
            search_songs,
            q,
            limit,
            timeout=SEARCH_TIMEOUT_SECONDS,
        )
        logger.info(
            "/search q=%r results=%d duration_ms=%d",
            q,
            len(results),
            int((time.perf_counter() - started) * 1000),
        )
        return SearchResponse(results=results)
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Search failed for q=%r", q)
        raise HTTPException(status_code=500, detail=str(exc)) from exc


# ── Track detail ──────────────────────────────────────────────────────

@app.get(
    "/track",
    response_model=TrackDetail,
    responses={404: {"model": ErrorResponse}},
    tags=["music"],
    summary="Get detailed metadata for a track",
)
async def track(
    id: str = Query(..., min_length=1, description="YouTube video ID"),
):
    """Returns full track metadata plus related / similar tracks."""
    try:
        detail = await _run_blocking(get_track, id, timeout=TRACK_TIMEOUT_SECONDS)
        return detail
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Track lookup failed for id=%r", id)
        raise HTTPException(status_code=404, detail=str(exc)) from exc


# ── Playlist ──────────────────────────────────────────────────────────

@app.get(
    "/playlist",
    response_model=PlaylistDetail,
    responses={404: {"model": ErrorResponse}},
    tags=["music"],
    summary="Get playlist info and tracks",
)
async def playlist(
    id: str = Query(..., min_length=1, description="YouTube Music playlist ID"),
):
    """Returns playlist metadata and its full track listing."""
    try:
        detail = await _run_blocking(
            get_playlist,
            id,
            timeout=PLAYLIST_TIMEOUT_SECONDS,
        )
        return detail
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Playlist lookup failed for id=%r", id)
        raise HTTPException(status_code=404, detail=str(exc)) from exc


# ── Lyrics ────────────────────────────────────────────────────────────

@app.get(
    "/lyrics",
    response_model=LyricsResponse,
    responses={500: {"model": ErrorResponse}},
    tags=["music"],
    summary="Get synced or plain lyrics for a track",
)
async def lyrics(
    id: str = Query(..., min_length=1, description="Stable song ID or YouTube video ID"),
    title: str = Query(..., min_length=1, description="Track title"),
    artist: str = Query(..., min_length=1, description="Track artist"),
    album: str | None = Query(None, description="Album name, if known"),
    duration: int | None = Query(None, ge=1, description="Track duration in seconds"),
):
    """Looks up lyrics through LRCLIB and returns a normalized payload."""
    try:
        return await _run_blocking(
            get_lyrics,
            id,
            title,
            artist,
            album,
            duration,
            timeout=LYRICS_TIMEOUT_SECONDS,
        )
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Lyrics lookup failed for id=%r title=%r", id, title)
        raise HTTPException(status_code=500, detail="Lyrics lookup failed") from exc


# ── Recommendations ──────────────────────────────────────────────────

@app.post(
    "/recommendations",
    response_model=RecommendationResponse,
    responses={500: {"model": ErrorResponse}},
    tags=["music"],
    summary="Recommend music using a pretrained ML embedding model",
)
async def recommendations(payload: RecommendationRequest):
    """Ranks candidate songs using text embeddings."""
    started = time.perf_counter()
    try:
        response = await _run_blocking(
            recommend_music,
            payload,
            timeout=RECOMMENDATION_TIMEOUT_SECONDS,
        )
        logger.info(
            "/recommendations candidates=%d results=%d duration_ms=%d",
            len(payload.candidates),
            len(response.recommendations),
            int((time.perf_counter() - started) * 1000),
        )
        return response
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Recommendation generation failed")
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post(
    "/mixtape",
    response_model=RecommendationResponse,
    responses={500: {"model": ErrorResponse}},
    tags=["music"],
    summary="Create a YouTube Mixtape from recent listening history",
)
async def mixtape(payload: MixtapeRequest):
    """Discovers related YouTube Music tracks and ranks them against recent YouTube seeds."""
    started = time.perf_counter()
    try:
        response = await _run_blocking(
            create_mixtape,
            payload,
            timeout=MIXTAPE_TIMEOUT_SECONDS,
        )
        logger.info(
            "/mixtape seeds=%d results=%d duration_ms=%d",
            len(payload.seeds),
            len(response.recommendations),
            int((time.perf_counter() - started) * 1000),
        )
        return response
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Mixtape generation failed")
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post(
    "/discovery",
    response_model=DiscoveryResponse,
    responses={500: {"model": ErrorResponse}},
    tags=["music"],
    summary="Create structured YouTube discovery sections",
)
async def discovery(payload: DiscoveryRequest):
    """Discovers deeper YouTube recommendations for dashboards and track radio."""
    started = time.perf_counter()
    try:
        response = await _run_blocking(
            create_discovery,
            payload,
            timeout=DISCOVERY_TIMEOUT_SECONDS,
        )
        item_count = sum(len(section.items) for section in response.sections)
        logger.info(
            "/discovery mode=%s seeds=%d sections=%d items=%d duration_ms=%d",
            payload.mode,
            len(payload.seeds),
            len(response.sections),
            item_count,
            int((time.perf_counter() - started) * 1000),
        )
        return response
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Discovery generation failed")
        raise HTTPException(status_code=500, detail=str(exc)) from exc
