"""LRCLIB lyrics provider (https://lrclib.net)."""

import json
from typing import Any
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from . import lrc, titleclean
from .provider_local import LyricsResult

BASE_URL = "https://lrclib.net/api"
USER_AGENT = "Melora/0.2.0 (https://github.com/faizudi/melora)"
TOLERANCE_SEC = 3


def pick_best(
    records: list[dict[str, Any]],
    duration_sec: int,
    tolerance_sec: int = TOLERANCE_SEC,
) -> dict[str, Any] | None:
    best: dict[str, Any] | None = None
    best_score: float | None = None

    for rec in records:
        if not isinstance(rec, dict):
            continue
        has_synced = isinstance(rec.get("syncedLyrics"), str) and rec["syncedLyrics"] != ""
        has_plain = isinstance(rec.get("plainLyrics"), str) and rec["plainLyrics"] != ""
        is_inst = rec.get("instrumental") is True
        if not (has_synced or has_plain or is_inst):
            continue

        diff = 0.0
        if duration_sec > 0:
            rec_dur = rec.get("duration")
            if isinstance(rec_dur, (int, float)):
                diff = abs(rec_dur - duration_sec)
            else:
                diff = float(tolerance_sec)

        if diff <= tolerance_sec:
            rank = 0 if has_synced else (1 if has_plain else 2)
            score = rank * 1000.0 + diff
            if best_score is None or score < best_score:
                best = rec
                best_score = score

    return best


def _to_lyrics(rec: dict[str, Any]) -> LyricsResult | None:
    if rec.get("instrumental") is True:
        return LyricsResult(status="found", source="lrclib", instrumental=True, synced=False)

    synced_raw = rec.get("syncedLyrics")
    if isinstance(synced_raw, str) and synced_raw:
        parsed = lrc.parse(synced_raw)
        if parsed.synced and parsed.lines:
            return LyricsResult(
                status="found",
                source="lrclib",
                synced=True,
                lines=parsed.lines,
                meta=parsed.meta,
            )

    plain_raw = rec.get("plainLyrics")
    if isinstance(plain_raw, str) and plain_raw:
        parsed = lrc.parse(plain_raw)
        if parsed.lines:
            return LyricsResult(
                status="found",
                source="lrclib",
                synced=False,
                lines=parsed.lines,
                meta=parsed.meta,
            )

    return None


def _get_json(path: str, timeout: float = 8.0) -> tuple[int, Any]:
    req = Request(
        BASE_URL + path,
        headers={"Accept": "application/json", "User-Agent": USER_AGENT},
    )
    try:
        with urlopen(req, timeout=timeout) as resp:
            body = resp.read().decode("utf-8", errors="replace")
            return resp.status, json.loads(body)
    except URLError as exc:
        code = getattr(exc, "code", 0)
        return int(code or 0), None
    except (OSError, json.JSONDecodeError):
        return 0, None


def fetch(
    artist: str,
    title: str,
    album: str = "",
    length_ms: int = 0,
) -> LyricsResult:
    cleaned_artist = titleclean.clean_artist(artist)
    cleaned_title = titleclean.clean_title(title)
    cleaned_album = titleclean.clean_title(album)
    duration_sec = round((length_ms or 0) / 1000)

    if not cleaned_artist or not cleaned_title:
        return LyricsResult(status="notfound")

    # 1. Exact lookup via /api/get when duration is known
    if duration_sec > 0:
        params: dict[str, str | int] = {
            "artist_name": cleaned_artist,
            "track_name": cleaned_title,
            "duration": duration_sec,
        }
        if cleaned_album:
            params["album_name"] = cleaned_album
        status, data = _get_json("/get?" + urlencode(params))
        if status == 200 and isinstance(data, dict):
            res = _to_lyrics(data)
            if res is not None:
                return res

    # 2. Fallback to /api/search
    q = f"{cleaned_artist} {cleaned_title}"
    status, data = _get_json("/search?" + urlencode({"q": q}))
    if status != 200 or not isinstance(data, list):
        return LyricsResult(status="notfound" if status == 404 else "error", message=f"HTTP {status}")

    best = pick_best(data, duration_sec, TOLERANCE_SEC)
    if best is not None:
        res = _to_lyrics(best)
        if res is not None:
            return res

    return LyricsResult(status="notfound")
