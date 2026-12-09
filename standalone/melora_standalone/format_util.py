"""Formatting helpers for Melora Standalone."""

import os
import re
from urllib.parse import unquote, urlparse


def format_ms(ms: int | float | None) -> str:
    if ms is None or ms < 0:
        return "0:00"
    total_sec = int(ms // 1000)
    minutes = total_sec // 60
    seconds = total_sec % 60
    return f"{minutes}:{seconds:02d}"


def truncate(text: str | None, max_chars: int = 40) -> str:
    if not text:
        return ""
    if len(text) <= max_chars:
        return text
    if max_chars <= 3:
        return text[:max_chars]
    return text[: max_chars - 3] + "..."


def title_from_url(url: str | None) -> str | None:
    if not url:
        return None
    parsed = urlparse(url)
    path = unquote(parsed.path or "")
    name = os.path.basename(path)
    if not name:
        return None
    stem, _ = os.path.splitext(name)
    return stem or None


def clean_player_name(name: str | None) -> str:
    if not name:
        return "Player"
    cleaned = re.sub(r"^org\.mpris\.MediaPlayer2\.", "", name)
    if "." in cleaned:
        cleaned = cleaned.rsplit(".", 1)[-1]
    return truncate(cleaned, 24) or "Player"
