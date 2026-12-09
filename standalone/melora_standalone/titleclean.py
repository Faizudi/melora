"""Cleans track titles and artist names before a lyrics or cover lookup."""

import re

NOISE_WORDS = (
    "remaster",
    "official",
    "video",
    "lyric",
    "audio",
    "visualizer",
    "explicit",
    "feat.",
    "ft.",
    "featuring",
    "mv",
    "hd",
    "hq",
)


def _contains_noise(inner: str) -> bool:
    lowered = inner.lower()
    return any(word in lowered for word in NOISE_WORDS)


def _strip_noise_groups(s: str) -> str:
    def replace_group(match: re.Match[str]) -> str:
        inner = match.group(1)
        return "" if _contains_noise(inner) else match.group(0)

    s = re.sub(r"\(([^()\[\]]*)\)", replace_group, s)
    s = re.sub(r"\[([^()\[\]]*)\]", replace_group, s)
    return s


def _clean_common(s: str | None) -> str:
    if not isinstance(s, str):
        return ""
    s = _strip_noise_groups(s)
    s = re.sub(r"\s+-\s+.*[Rr]emaster.*$", "", s)
    s = re.sub(r"\s+[Ff]eat\.?\s+.*$", "", s)
    s = re.sub(r"\s+[Ff]t\.?\s+.*$", "", s)
    s = re.sub(r"\s+", " ", s)
    return s.strip()


def clean_title(s: str | None) -> str:
    return _clean_common(s)


def clean_artist(s: str | None) -> str:
    s = _clean_common(s)
    s = re.sub(r"\s*-\s*[Tt]opic$", "", s)
    s = re.sub(r"[Vv][Ee][Vv][Oo]$", "", s)
    return s.strip()
