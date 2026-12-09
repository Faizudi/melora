"""Matches companion lines (romaji, translation) to original lines by timestamp."""

from .lrc import LyricLine


def align(
    original: list[LyricLine],
    other: list[LyricLine],
    tolerance_ms: int = 1500,
) -> list[str]:
    result: list[str] = []
    if not other:
        return ["" for _ in original]

    j = 0
    last_used = -1
    for line in original:
        t = line.t or 0
        while j + 1 < len(other) and abs((other[j + 1].t or 0) - t) <= abs((other[j].t or 0) - t):
            j += 1
        candidate = other[j]
        if j > last_used and abs((candidate.t or 0) - t) <= tolerance_ms:
            result.append(candidate.text)
            last_used = j
        else:
            result.append("")
    return result
