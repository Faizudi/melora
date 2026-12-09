"""Online lyric translation (Google Translate gtx endpoint) with local disk cache."""

from hashlib import md5
import json
from pathlib import Path
from typing import Any, Callable
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from .config import cache_dir
from .lrc import LyricLine

MAX_CHUNK_CHARS = 1400
USER_AGENT = "Melora/0.2.0"


def _cache_path(sig: str, lang: str) -> Path:
    sub = cache_dir() / "translations"
    sub.mkdir(parents=True, exist_ok=True)
    digest = md5(sig.encode("utf-8")).hexdigest()[:12]
    return sub / f"{digest}_{lang}.json"


def build_chunks(lines: list[LyricLine], max_chars: int = MAX_CHUNK_CHARS) -> list[tuple[list[int], list[str]]]:
    chunks: list[tuple[list[int], list[str]]] = []
    cur_indices: list[int] = []
    cur_texts: list[str] = []
    cur_len = 0

    for idx, line in enumerate(lines):
        text = line.text or ""
        if not text:
            continue
        add_len = len(text) + 1
        if cur_texts and cur_len + add_len > max_chars:
            chunks.append((cur_indices, cur_texts))
            cur_indices = []
            cur_texts = []
            cur_len = 0
        cur_indices.append(idx)
        cur_texts.append(text)
        cur_len += add_len

    if cur_texts:
        chunks.append((cur_indices, cur_texts))
    return chunks


def parse_response(decoded: Any, expected_count: int) -> list[str] | None:
    if not isinstance(decoded, list) or not decoded or not isinstance(decoded[0], list):
        return None
    parts = [seg[0] for seg in decoded[0] if isinstance(seg, list) and isinstance(seg[0], str)]
    full = "".join(parts)
    if not full:
        return None
    result = full.split("\n")
    while len(result) > expected_count and result[-1] == "":
        result.pop()
    return result


def fetch(
    sig: str,
    lines: list[LyricLine],
    lang: str,
    is_stale: Callable[[], bool] | None = None,
) -> list[str] | None:
    if not lines or lang not in ("id", "en"):
        return None

    cpath = _cache_path(sig, lang)
    if cpath.is_file():
        try:
            cached = json.loads(cpath.read_text(encoding="utf-8"))
            if isinstance(cached, list) and len(cached) == len(lines):
                return [str(x) for x in cached]
        except (OSError, json.JSONDecodeError):
            pass

    chunks = build_chunks(lines)
    if not chunks:
        return None

    mapped = [""] * len(lines)
    for indices, texts in chunks:
        if is_stale and is_stale():
            return None
        query = urlencode({"client": "gtx", "sl": "auto", "tl": lang, "dt": "t", "q": "\n".join(texts)})
        url = f"https://translate.googleapis.com/translate_a/single?{query}"
        req = Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urlopen(req, timeout=8.0) as resp:
                if resp.status != 200:
                    return None
                decoded = json.loads(resp.read().decode("utf-8", errors="replace"))
        except (URLError, OSError, json.JSONDecodeError):
            return None

        parsed = parse_response(decoded, len(texts))
        if parsed is None:
            return None
        for idx, line_idx in enumerate(indices):
            if idx < len(parsed):
                mapped[line_idx] = parsed[idx]

    try:
        cpath.write_text(json.dumps(mapped, ensure_ascii=False), encoding="utf-8")
    except OSError:
        pass
    return mapped
