"""LRC parser supporting synced timestamps, offsets, and plain-text fallback."""

from dataclasses import dataclass, field
import re


@dataclass
class LyricLine:
    text: str
    t: int | None = None


@dataclass
class LrcParseResult:
    synced: bool = False
    meta: dict[str, str] = field(default_factory=dict)
    lines: list[LyricLine] = field(default_factory=list)


_TAG_RE = re.compile(r"^\s*\[([^\]]*)\]")
_TS_FRAC_RE = re.compile(r"^(\d+):(\d+)[.:](\d+)$")
_TS_PLAIN_RE = re.compile(r"^(\d+):(\d+)$")
_META_RE = re.compile(r"^([A-Za-z]+)\s*:\s*(.*)$")
_WORD_TAG_RE = re.compile(r"<\d+:\d+[.:]?\d*>")


def _parse_timestamp(tag: str) -> int | None:
    m = _TS_FRAC_RE.match(tag)
    if m:
        minutes, seconds, frac = int(m.group(1)), int(m.group(2)), m.group(3)
        frac_ms = int((frac + "00")[:3])
        return (minutes * 60 + seconds) * 1000 + frac_ms
    m = _TS_PLAIN_RE.match(tag)
    if m:
        minutes, seconds = int(m.group(1)), int(m.group(2))
        return (minutes * 60 + seconds) * 1000
    return None


def parse(text: str | None) -> LrcParseResult:
    result = LrcParseResult()
    if not isinstance(text, str) or not text:
        return result

    if text.startswith("\ufeff"):
        text = text[1:]

    offset_ms = 0
    timed: list[LyricLine] = []
    plain: list[LyricLine] = []

    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    for raw in normalized.split("\n"):
        rest = raw
        stamps: list[int] = []
        meta_key: str | None = None
        meta_val: str | None = None

        while True:
            tag_match = _TAG_RE.match(rest)
            if not tag_match:
                break
            tag = tag_match.group(1)
            ms = _parse_timestamp(tag)
            if ms is not None:
                stamps.append(ms)
            elif not stamps:
                m_meta = _META_RE.match(tag)
                if m_meta:
                    meta_key = m_meta.group(1).lower()
                    meta_val = m_meta.group(2).strip()
            rest = rest[tag_match.end() :]

        if meta_key is not None and not stamps:
            result.meta[meta_key] = meta_val or ""
            if meta_key == "offset":
                try:
                    offset_ms = int(meta_val or "0")
                except ValueError:
                    pass
            continue

        cleaned = _WORD_TAG_RE.sub("", rest).strip()
        if stamps:
            for ms in stamps:
                timed.append(LyricLine(t=max(0, ms - offset_ms), text=cleaned))
        elif cleaned:
            plain.append(LyricLine(text=cleaned))

    if timed:
        timed.sort(key=lambda item: item.t or 0)
        result.synced = True
        result.lines = timed
    else:
        result.synced = False
        result.lines = plain

    return result
