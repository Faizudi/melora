"""Configuration and view-state persistence for Melora Standalone."""

from dataclasses import asdict, dataclass
import json
import os
from pathlib import Path


def config_dir() -> Path:
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    path = Path(base) / "melora"
    path.mkdir(parents=True, exist_ok=True)
    return path


def cache_dir() -> Path:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    path = Path(base) / "melora"
    path.mkdir(parents=True, exist_ok=True)
    return path


@dataclass
class Config:
    lyric_offset_ms: int = 0
    lyric_font_size: int = 20
    preferred_language: str = "id"
    show_cover: bool = True
    lyric_source: str = "local_then_lrclib"

    @classmethod
    def load(cls) -> "Config":
        path = config_dir() / "config.json"
        if not path.exists():
            return cls()
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return cls()
        if not isinstance(data, dict):
            return cls()
        return cls(
            lyric_offset_ms=int(data.get("lyric_offset_ms", 0)),
            lyric_font_size=max(14, min(36, int(data.get("lyric_font_size", 20)))),
            preferred_language=data.get("preferred_language", "id")
            if data.get("preferred_language") in ("id", "en")
            else "id",
            show_cover=bool(data.get("show_cover", True)),
            lyric_source=data.get("lyric_source", "local_then_lrclib")
            if data.get("lyric_source") in ("local_then_lrclib", "lrclib_only", "local_only")
            else "local_then_lrclib",
        )

    def save(self) -> None:
        path = config_dir() / "config.json"
        path.write_text(json.dumps(asdict(self), indent=2), encoding="utf-8")


@dataclass
class ViewState:
    active_tab: str = "player"
    show_original: bool = True
    show_romaji: bool = True
    show_translation: bool = True

    @classmethod
    def load(cls) -> "ViewState":
        path = config_dir() / "state.json"
        if not path.exists():
            return cls()
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return cls()
        if not isinstance(data, dict):
            return cls()
        tab = data.get("active_tab", "player")
        return cls(
            active_tab=tab if tab in ("player", "lyrics", "settings") else "player",
            show_original=bool(data.get("show_original", True)),
            show_romaji=bool(data.get("show_romaji", True)),
            show_translation=bool(data.get("show_translation", True)),
        )

    def save(self) -> None:
        path = config_dir() / "state.json"
        path.write_text(json.dumps(asdict(self), indent=2), encoding="utf-8")
