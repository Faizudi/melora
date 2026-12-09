"""Local .lrc sidecar lyrics provider."""

from dataclasses import dataclass, field
from pathlib import Path
from urllib.parse import unquote, urlparse

from . import lrc
from .lrc import LyricLine


@dataclass
class LyricsResult:
    status: str  # "found" | "notfound" | "error"
    source: str = ""
    synced: bool = False
    instrumental: bool = False
    lines: list[LyricLine] = field(default_factory=list)
    meta: dict[str, str] = field(default_factory=dict)
    message: str = ""


def fetch(track_url: str | None) -> LyricsResult:
    if not track_url or not track_url.startswith("file://"):
        return LyricsResult(status="notfound")

    file_path = Path(unquote(urlparse(track_url).path))
    lrc_path = file_path.with_suffix(".lrc")
    if not lrc_path.is_file():
        return LyricsResult(status="notfound")

    try:
        text = lrc_path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return LyricsResult(status="notfound")

    parsed = lrc.parse(text)
    if not parsed.lines:
        return LyricsResult(status="notfound")

    return LyricsResult(
        status="found",
        source="local",
        synced=parsed.synced,
        instrumental=False,
        lines=parsed.lines,
        meta=parsed.meta,
    )
