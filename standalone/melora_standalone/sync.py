"""Maps a playback position to the active lyric line."""

from .lrc import LyricLine

LAST_LINE_MS = 4000


def index_at(lines: list[LyricLine], position_ms: int | float) -> int:
    """Return 0-based index of active line, or -1 before the first line."""
    lo = 0
    hi = len(lines) - 1
    result = -1
    while lo <= hi:
        mid = (lo + hi) // 2
        t = lines[mid].t
        if t is not None and t <= position_ms:
            result = mid
            lo = mid + 1
        else:
            hi = mid - 1
    return result


def progress(
    lines: list[LyricLine],
    index: int,
    position_ms: int | float,
    length_ms: int | float | None = None,
) -> float:
    if index < 0 or index >= len(lines):
        return 0.0
    start = lines[index].t or 0
    if index + 1 < len(lines):
        finish = lines[index + 1].t or (start + LAST_LINE_MS)
    elif length_ms is not None and length_ms > start:
        finish = length_ms
    else:
        finish = start + LAST_LINE_MS

    if finish <= start:
        return 1.0
    p = (position_ms - start) / (finish - start)
    return min(1.0, max(0.0, p))


def at(
    lines: list[LyricLine],
    position_ms: int | float,
    user_offset_ms: int = 0,
    length_ms: int | float | None = None,
) -> tuple[int, float]:
    pos = position_ms + (user_offset_ms or 0)
    idx = index_at(lines, pos)
    return idx, progress(lines, idx, pos, length_ms)
