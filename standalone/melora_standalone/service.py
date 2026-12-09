"""Background state & pipeline coordinator for Melora Standalone."""

from dataclasses import dataclass, field
import threading
import time
from typing import Callable

from . import companion, cover_hq, provider_local, provider_lrclib, translate
from .config import Config
from .lrc import LyricLine
from .player import TrackInfo
from . import player as mpris

LYRICS_DEBOUNCE_SEC = 0.4


@dataclass
class LyricsState:
    sig: str = "none"
    status: str = "none"  # "none" | "loading" | "found" | "notfound" | "error"
    source: str = ""
    synced: bool = False
    instrumental: bool = False
    lines: list[LyricLine] = field(default_factory=list)
    romaji: list[str] = field(default_factory=list)
    romaji_source: str | None = None
    translations: dict[str, list[str]] = field(default_factory=dict)


class MeloraService:
    def __init__(self, cfg: Config, player_filter: str | None = None) -> None:
        self.cfg = cfg
        self.player_filter = player_filter
        self._lock = threading.Lock()
        self.track = TrackInfo()
        self.cover_path: str | None = None
        self.lyrics = LyricsState()
        self._last_sig: str | None = None
        self._pending_track: TrackInfo | None = None
        self._pending_since: float = 0.0
        self._listeners: list[Callable[[], None]] = []

    def add_listener(self, cb: Callable[[], None]) -> None:
        self._listeners.append(cb)

    def _notify(self) -> None:
        for cb in self._listeners:
            cb()

    def reload_config(self, cfg: Config) -> None:
        source_changed = cfg.lyric_source != self.cfg.lyric_source
        self.cfg = cfg
        if source_changed:
            with self._lock:
                self._last_sig = None

    def tick(self) -> None:
        snap = mpris.snapshot(self.player_filter)
        if not snap.active:
            changed = False
            with self._lock:
                if self._last_sig is not None or self.track.active:
                    self._last_sig = None
                    self._pending_track = None
                    self.track = TrackInfo()
                    self.cover_path = None
                    self.lyrics = LyricsState()
                    changed = True
            if changed:
                self._notify()
            return

        sig = snap.signature()
        now = time.monotonic()
        start_cover = False

        with self._lock:
            self.track = snap
            if sig != self._last_sig:
                self._last_sig = sig
                self.cover_path = None
                self.lyrics = LyricsState(sig=sig, status="loading")
                self._pending_track = snap
                self._pending_since = now
                start_cover = True

        if start_cover:
            threading.Thread(
                target=self._fetch_cover, args=(snap, sig), daemon=True
            ).start()

        pending_ready: TrackInfo | None = None
        with self._lock:
            if (
                self._pending_track is not None
                and self._last_sig == sig
                and (now - self._pending_since) >= LYRICS_DEBOUNCE_SEC
            ):
                pending_ready = self._pending_track
                self._pending_track = None

        if pending_ready is not None:
            threading.Thread(
                target=self._fetch_lyrics, args=(pending_ready, sig), daemon=True
            ).start()

        self._notify()

    def _is_stale(self, sig: str) -> bool:
        with self._lock:
            return self._last_sig != sig

    def _fetch_cover(self, track: TrackInfo, sig: str) -> None:
        path = cover_hq.resolve(track.art_url, track.artist, track.title)
        if self._is_stale(sig):
            return
        with self._lock:
            if self._last_sig == sig:
                self.cover_path = path
        self._notify()

    def _fetch_lyrics(self, track: TrackInfo, sig: str) -> None:
        source_mode = self.cfg.lyric_source
        res = None
        if source_mode in ("local_then_lrclib", "local_only"):
            res = provider_local.fetch(track.url)
        if (res is None or res.status != "found") and source_mode in ("local_then_lrclib", "lrclib_only"):
            res = provider_lrclib.fetch(track.artist, track.title, track.album, track.length_ms)

        if self._is_stale(sig):
            return

        if res is None or res.status != "found":
            status = res.status if res is not None else "notfound"
            with self._lock:
                if self._last_sig == sig:
                    self.lyrics = LyricsState(sig=sig, status=status)
            self._notify()
            return

        extras = (
            companion.load(track.url, res.lines)
            if res.synced and not res.instrumental
            else companion.CompanionExtras()
        )

        state = LyricsState(
            sig=sig,
            status="found",
            source=res.source,
            synced=res.synced,
            instrumental=res.instrumental,
            lines=res.lines,
            romaji=extras.romaji,
            romaji_source=extras.romaji_source,
            translations=dict(extras.translations),
        )
        with self._lock:
            if self._last_sig == sig:
                self.lyrics = state
        self._notify()

        if not res.instrumental and res.lines:
            primary = self.cfg.preferred_language or "id"
            secondary = "en" if primary == "id" else "id"
            for lang in (primary, secondary):
                if self._is_stale(sig):
                    return
                if lang in state.translations:
                    continue
                mapped = translate.fetch(sig, res.lines, lang, lambda: self._is_stale(sig))
                if mapped is not None and not self._is_stale(sig):
                    with self._lock:
                        if self._last_sig == sig and self.lyrics.sig == sig:
                            self.lyrics.translations[lang] = mapped
                    self._notify()
