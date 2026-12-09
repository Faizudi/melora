"""High-quality cover art resolver with local disk cache."""

from hashlib import md5
import json
from pathlib import Path
import re
from urllib.error import URLError
from urllib.parse import unquote, urlencode, urlparse
from urllib.request import Request, urlopen

from . import titleclean
from .config import cache_dir

USER_AGENT = "Melora/0.2.0"


def _cover_dir() -> Path:
    sub = cache_dir() / "covers"
    sub.mkdir(parents=True, exist_ok=True)
    return sub


def upgrade_url(url: str | None) -> str | None:
    if not isinstance(url, str) or not url:
        return url
    if "googleusercontent.com" in url or "ggpht.com" in url:
        upgraded = re.sub(r"=w\d+-h\d+[^&]*", "=w600-h600-l90-rj", url)
        if upgraded != url:
            return upgraded
        return re.sub(r"=s\d+[^&]*", "=s600", url)
    if "i.ytimg.com" in url:
        return url.replace("/default.jpg", "/hqdefault.jpg").replace("/mqdefault.jpg", "/hqdefault.jpg")
    return url


def _download(url: str, dest: Path) -> str | None:
    if dest.is_file():
        return str(dest)
    req = Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urlopen(req, timeout=8.0) as resp:
            if resp.status == 200:
                dest.write_bytes(resp.read())
                return str(dest)
    except (URLError, OSError):
        pass
    return None


def _fetch_itunes_cover(artist: str, title: str) -> str | None:
    c_artist = titleclean.clean_artist(artist)
    c_title = titleclean.clean_title(title)
    if not c_title:
        return None
    query = f"{c_artist} {c_title}".strip()
    digest = md5(query.lower().encode("utf-8")).hexdigest()[:12]
    dest = _cover_dir() / f"hq_{digest}.jpg"
    if dest.is_file():
        return str(dest)

    url = "https://itunes.apple.com/search?" + urlencode({"term": query, "entity": "song", "limit": 1})
    req = Request(url, headers={"Accept": "application/json", "User-Agent": USER_AGENT})
    try:
        with urlopen(req, timeout=8.0) as resp:
            if resp.status != 200:
                return None
            data = json.loads(resp.read().decode("utf-8", errors="replace"))
    except (URLError, OSError, json.JSONDecodeError):
        return None

    results = data.get("results") if isinstance(data, dict) else None
    if not isinstance(results, list) or not results:
        return None
    art = results[0].get("artworkUrl100")
    if not isinstance(art, str) or not art:
        return None
    hq_url = art.replace("100x100bb", "600x600bb")
    return _download(hq_url, dest)


def resolve(art_url: str | None, artist: str, title: str) -> str | None:
    if art_url and art_url.startswith("file://"):
        local_path = Path(unquote(urlparse(art_url).path))
        if local_path.is_file() and not str(local_path).startswith("/tmp/"):
            return str(local_path)

    if art_url and (art_url.startswith("http://") or art_url.startswith("https://")):
        upgraded = upgrade_url(art_url) or art_url
        digest = md5(upgraded.encode("utf-8")).hexdigest()[:12]
        dest = _cover_dir() / f"url_{digest}.img"
        downloaded = _download(upgraded, dest)
        if downloaded:
            return downloaded

    hq = _fetch_itunes_cover(artist, title)
    if hq:
        return hq

    if art_url and art_url.startswith("file://"):
        local_path = Path(unquote(urlparse(art_url).path))
        if local_path.is_file():
            return str(local_path)
    return None
