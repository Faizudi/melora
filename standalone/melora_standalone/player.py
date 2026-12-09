"""MPRIS backend via playerctl for Melora Standalone."""

from dataclasses import dataclass
import subprocess

from . import format_util

DELIMITER = "\x1f"
METADATA_FORMAT = (
    "{{playerName}}"
    + DELIMITER + "{{status}}"
    + DELIMITER + "{{title}}"
    + DELIMITER + "{{artist}}"
    + DELIMITER + "{{album}}"
    + DELIMITER + "{{mpris:artUrl}}"
    + DELIMITER + "{{xesam:url}}"
    + DELIMITER + "{{mpris:length}}"
    + DELIMITER + "{{position}}"
)


@dataclass
class TrackInfo:
    active: bool = False
    player_name: str = ""
    status: str = "Stopped"
    title: str = ""
    artist: str = ""
    album: str = ""
    art_url: str = ""
    url: str = ""
    length_ms: int = 0
    position_ms: int = 0

    def signature(self) -> str:
        return f"{self.artist}|{self.title}|{self.album}|{self.length_ms}"


def _run_playerctl(args: list[str], player: str | None = None) -> tuple[int, str]:
    cmd = ["playerctl"]
    if player:
        cmd.extend(["-p", player])
    cmd.extend(args)
    try:
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=2.0,
            check=False,
        )
        return proc.returncode, proc.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""


def snapshot(player: str | None = None) -> TrackInfo:
    rc, out = _run_playerctl(["metadata", "--format", METADATA_FORMAT], player=player)
    if rc != 0 or not out:
        return TrackInfo()

    parts = out.split(DELIMITER)
    if len(parts) < 9:
        return TrackInfo()

    p_name, status, title, artist, album, art_url, url, length_us_s, pos_us_s = parts[:9]
    if not title and url:
        title = format_util.title_from_url(url) or "Unknown title"

    try:
        length_ms = max(0, int(length_us_s) // 1000) if length_us_s else 0
    except ValueError:
        length_ms = 0

    try:
        position_ms = max(0, int(pos_us_s) // 1000) if pos_us_s else 0
    except ValueError:
        position_ms = 0

    return TrackInfo(
        active=bool(title or status in ("Playing", "Paused")),
        player_name=p_name or "Player",
        status=status or "Stopped",
        title=title or "Unknown title",
        artist=artist or "",
        album=album or "",
        art_url=art_url or "",
        url=url or "",
        length_ms=length_ms,
        position_ms=position_ms,
    )


def play_pause(player: str | None = None) -> None:
    _run_playerctl(["play-pause"], player=player)


def next_track(player: str | None = None) -> None:
    _run_playerctl(["next"], player=player)


def previous_track(player: str | None = None) -> None:
    _run_playerctl(["previous"], player=player)


def seek_seconds(seconds: float, player: str | None = None) -> None:
    _run_playerctl(["position", f"{max(0.0, seconds):.2f}"], player=player)
