"""Chinese localization for the Prism edition.

The app is Chinese-first, so every English story gets a Chinese headline,
a plain-language summary and up to three short key points. The pipeline is
still dependency-free and never needs a paid API:

1. Prefer the human-reviewed seed in ``pipeline/translations_zh.json``
   (matched by normalized English title).
2. Fall back to a persistent string cache in the same file.
3. For brand-new stories try free public translation endpoints (Google
   translate gtx, then MyMemory), with a short timeout and a circuit breaker
   so a blocked network can never stall the daily run.
"""

from __future__ import annotations

import json
import re
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

from .text import normalize_title, sentence_split

_CJK_RE = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff]")
_SPACE_RE = re.compile(r"\s+")
_CAPTION_HINT_RE = re.compile(
    r"^(image|photo|credit|illustration|graphic|collage|banner|learn more|read more)",
    re.I,
)
_USER_AGENT = "Mozilla/5.0 (Linux; Android 14) PrismAINewsBot/1.0"


def has_cjk(text: str) -> bool:
    return bool(_CJK_RE.search(text or ""))


def _clean(text: str) -> str:
    return _SPACE_RE.sub(" ", (text or "").replace("\u00a0", " ")).strip()


def _sentences_for_points(content: str, summary: str, limit: int = 3) -> list[str]:
    """Pick up to `limit` complete sentences worth showing as key points."""
    source = content or summary
    picked: list[str] = []
    seen: set[str] = set()
    for sentence in sentence_split(source):
        s = _clean(sentence).strip(" -–—|•·")
        if len(s) < 16 or len(s) > 260 or _CAPTION_HINT_RE.search(s):
            continue
        key = normalize_title(s)
        if key in seen:
            continue
        seen.add(key)
        picked.append(s)
        if len(picked) >= limit:
            break
    if not picked and summary:
        s = _clean(summary)
        if s:
            picked.append(s)
    return picked


def _split_translated(summary_zh: str, limit: int = 3) -> list[str]:
    parts = [p.strip(" -–—|•·") for p in sentence_split(summary_zh)]
    parts = [p for p in parts if len(p) >= 8]
    return parts[:limit]


class Translator:
    """Caches translations and degrades gracefully when the network is blocked."""

    def __init__(self, path: Path, *, allow_network: bool = False) -> None:
        self.path = path
        self.allow_network = allow_network
        self.data: dict[str, Any] = {"version": 1, "articles": {}, "sources": {}, "terms": {}, "strings": {}}
        if path.exists():
            try:
                loaded = json.loads(path.read_text("utf-8"))
                if isinstance(loaded, dict):
                    self.data.update(loaded)
            except (OSError, ValueError):
                pass
        self.articles: dict[str, dict[str, Any]] = dict(self.data.get("articles") or {})
        self.sources: dict[str, str] = dict(self.data.get("sources") or {})
        self.terms: dict[str, str] = dict(self.data.get("terms") or {})
        self.strings: dict[str, str] = dict(self.data.get("strings") or {})
        self._dirty = False
        self._failures = 0
        self._disabled = not allow_network
        self._google_disabled = False

    # -- lookups ---------------------------------------------------------
    def article_seed(self, title: str) -> dict[str, Any] | None:
        return self.articles.get(normalize_title(title))

    def source_name(self, name: str) -> str:
        return self.sources.get(name, name)

    def term(self, value: str) -> str:
        return self.terms.get(value, value)

    # -- network providers ----------------------------------------------
    def _google(self, text: str) -> str:
        query = urllib.parse.urlencode({
            "client": "gtx",
            "sl": "en",
            "tl": "zh-CN",
            "dt": "t",
            "q": text,
        })
        url = f"https://translate.googleapis.com/translate_a/single?{query}"
        req = urllib.request.Request(url, headers={"User-Agent": _USER_AGENT, "Accept": "*/*"})
        with urllib.request.urlopen(req, timeout=6) as resp:
            payload = json.loads(resp.read().decode("utf-8", "replace"))
        chunks = []
        for part in payload[0] if isinstance(payload, list) and payload else []:
            if isinstance(part, list) and part and isinstance(part[0], str):
                chunks.append(part[0])
        return _clean("".join(chunks))

    def _mymemory(self, text: str) -> str:
        query = urllib.parse.urlencode({
            "q": text,
            "langpair": "en|zh-CN",
            "de": "prism-news-bot@users.noreply.github.com",
        })
        url = f"https://api.mymemory.translated.net/get?{query}"
        req = urllib.request.Request(url, headers={"User-Agent": _USER_AGENT, "Accept": "application/json"})
        with urllib.request.urlopen(req, timeout=6) as resp:
            payload = json.loads(resp.read().decode("utf-8", "replace"))
        if payload.get("responseStatus") not in (200, "200"):
            raise ValueError(f"mymemory_status={payload.get('responseStatus')}")
        return _clean(str((payload.get("responseData") or {}).get("translatedText") or ""))

    def translate(self, text: str) -> str:
        original = _clean(text)
        if not original or has_cjk(original):
            return original
        cached = self.strings.get(original)
        if cached:
            return cached
        if self._disabled:
            return original

        translated = ""
        providers = []
        if not self._google_disabled:
            providers.append(("google", self._google))
        providers.append(("mymemory", self._mymemory))
        for name, provider in providers:
            try:
                translated = provider(original)
                if translated and has_cjk(translated):
                    break
                translated = ""
            except Exception:  # noqa: BLE001 - best effort only
                # Google's free gtx endpoint answers 429 to GitHub-hosted
                # runners; remember that and go straight to MyMemory.
                if name == "google":
                    self._google_disabled = True
                translated = ""
        if translated:
            self.strings[original] = translated
            self._dirty = True
            self._failures = 0
            return translated

        self._failures += 1
        # Two failed providers in a row means the runner is offline/blocked.
        # Stop trying for the rest of this run instead of waiting per sentence.
        if self._failures >= 2:
            self._disabled = True
        return original

    # -- article localization -------------------------------------------
    def localize_article(self, article: dict[str, Any]) -> None:
        title = str(article.get("title") or "")
        summary = str(article.get("summary") or "")
        content = str(article.get("content") or "")
        existing_title_zh = str(article.get("title_zh") or "")
        existing_summary_zh = str(article.get("summary_zh") or "")

        if has_cjk(title) or has_cjk(summary):
            title_zh = existing_title_zh or title
            summary_zh = existing_summary_zh or summary
            points = _sentences_for_points(content, summary)
        else:
            seed = self.article_seed(title)
            if has_cjk(existing_title_zh) and has_cjk(existing_summary_zh):
                title_zh, summary_zh = existing_title_zh, existing_summary_zh
                points = list(article.get("key_points_zh") or [])
            elif seed:
                title_zh = str(seed.get("title_zh") or title)
                summary_zh = str(seed.get("summary_zh") or (self.translate(summary) if summary else ""))
                points = [str(p) for p in (seed.get("key_points_zh") or []) if str(p).strip()]
            else:
                # Keep the free-translation budget to two short requests per
                # story (title + summary). Bullets are split from the Chinese
                # summary locally, so a busy news day cannot exhaust the
                # public translation quota and stall the edition.
                title_zh = self.translate(title)
                summary_zh = self.translate(summary) if summary else ""
                points = _split_translated(summary_zh) if has_cjk(summary_zh) else []

        if not title_zh:
            title_zh = title
        if has_cjk(summary_zh) and not points:
            points = _split_translated(summary_zh)
        # Keep bullets short and deduplicated; never repeat the summary verbatim.
        clean_points: list[str] = []
        norm_summary = normalize_title(summary_zh)
        for point in points:
            p = _clean(point)
            if not p or len(p) < 6:
                continue
            if normalize_title(p) == norm_summary:
                continue
            if p not in clean_points:
                clean_points.append(p)
            if len(clean_points) >= 3:
                break

        article["title_zh"] = title_zh
        article["summary_zh"] = summary_zh
        article["key_points_zh"] = clean_points
        article["source_name_zh"] = self.source_name(str(article.get("source_name") or ""))
        for rel in article.get("also_covered_by") or []:
            if isinstance(rel, dict):
                rel["source_name_zh"] = self.source_name(str(rel.get("source_name") or ""))

    def save_if_dirty(self) -> None:
        if not self._dirty:
            return
        self.data["version"] = 1
        self.data["articles"] = self.articles
        self.data["sources"] = self.sources
        self.data["terms"] = self.terms
        self.data["strings"] = self.strings
        text = json.dumps(self.data, ensure_ascii=False, indent=2) + "\n"
        try:
            self.path.write_text(text, encoding="utf-8")
        except OSError:
            pass
        self._dirty = False


def localize_payload(
    payload: dict[str, Any],
    translations_path: Path,
    *,
    allow_network: bool = False,
) -> Translator:
    """Attach Chinese fields to every article/source and persist new translations."""
    translator = Translator(translations_path, allow_network=allow_network)
    for article in payload.get("articles", []):
        translator.localize_article(article)
        # Raw body is only used to craft Chinese key points; never ship it.
        article.pop("content", None)
        article.pop("raw_body", None)
    for source in payload.get("sources", []):
        if isinstance(source, dict) and source.get("name"):
            source["name_zh"] = translator.source_name(str(source["name"]))
    translated = sum(1 for a in payload.get("articles", []) if has_cjk(str(a.get("title_zh") or "")))
    payload.setdefault("stats", {})["translated_articles"] = translated
    translator.save_if_dirty()
    return translator
