"""Companion sidecar (.romaji.lrc, .id.lrc, .en.lrc) & kana-to-romaji loader."""

from dataclasses import dataclass, field
from pathlib import Path
from urllib.parse import unquote, urlparse

from . import align, kana, lrc
from .lrc import LyricLine

LANGUAGES = ("id", "en")


@dataclass
class CompanionExtras:
    romaji: list[str] = field(default_factory=list)
    romaji_source: str | None = None
    translations: dict[str, list[str]] = field(default_factory=dict)


def _sidecar_stem(track_url: str | None) -> Path | None:
    if not track_url or not track_url.startswith("file://"):
        return None
    parsed = urlparse(track_url)
    file_path = Path(unquote(parsed.path))
    return file_path.with_suffix("")


def _load_sidecar_lines(path: Path) -> list[LyricLine] | None:
    if not path.is_file():
        return None
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None
    parsed = lrc.parse(text)
    if parsed.synced and parsed.lines:
        return parsed.lines
    return None


def load(track_url: str | None, base_lines: list[LyricLine]) -> CompanionExtras:
    extras = CompanionExtras()
    if not base_lines:
        return extras

    stem = _sidecar_stem(track_url)
    if stem is not None:
        romaji_lines = _load_sidecar_lines(Path(f"{stem}.romaji.lrc"))
        if romaji_lines:
            extras.romaji = align.align(base_lines, romaji_lines)
            extras.romaji_source = "sidecar"

        for lang in LANGUAGES:
            tr_lines = _load_sidecar_lines(Path(f"{stem}.{lang}.lrc"))
            if tr_lines:
                extras.translations[lang] = align.align(base_lines, tr_lines)

    if not extras.romaji:
        has_any_kana = any(kana.has_kana(line.text) for line in base_lines)
        if has_any_kana:
            extras.romaji = [
                kana.to_romaji(line.text) if kana.has_kana(line.text) else ""
                for line in base_lines
            ]
            extras.romaji_source = "kana"

    return extras
