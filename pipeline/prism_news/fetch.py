"""Dependency-free RSS / Atom fetching and parsing."""

from __future__ import annotations

import codecs
import gzip
import html
import re
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime, timedelta, timezone
from email.utils import parsedate_to_datetime
from html.parser import HTMLParser

from .config import (
    HTTP_RETRIES,
    HTTP_TIMEOUT_SECONDS,
    MAX_ITEMS_PER_FEED,
    USER_AGENT,
)
from .models import FeedItem, SourceRecord, SourceResult
from .text import clean_tags, item_quality, make_summary, strip_html

MAX_FEED_BYTES = 4 * 1024 * 1024
_INVALID_XML_RE = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f]")
_IMG_SRC_RE = re.compile(
    r"<img[^>]+(?:src|data-src)=[\"']([^\"']+)[\"']", re.I
)
_BARE_AMP_RE = re.compile(r"&(?!(?:amp|lt|gt|quot|apos|#\d+|#x[0-9a-fA-F]+);)")


def _local(tag: str) -> str:
    return tag.rsplit("}", 1)[-1].lower()


def _request(url: str, timeout: int = HTTP_TIMEOUT_SECONDS) -> tuple[bytes, int, str]:
    headers = {
        "User-Agent": USER_AGENT,
        "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml, text/html;q=0.8, */*;q=0.5",
        "Accept-Language": "en-US,en;q=0.7,zh-CN;q=0.6",
        "Accept-Encoding": "identity",
        "Cache-Control": "no-cache",
    }
    last_error: Exception | None = None
    for attempt in range(HTTP_RETRIES + 1):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                raw = resp.read(MAX_FEED_BYTES + 1)
                if len(raw) > MAX_FEED_BYTES:
                    raise ValueError("response exceeds 4 MB feed limit")
                return raw, getattr(resp, "status", 200), resp.geturl()
        except urllib.error.HTTPError as exc:
            last_error = exc
            # 4xx other than 408/429 will not improve on retry.
            if exc.code not in (408, 425, 429) and exc.code < 500:
                break
        except Exception as exc:  # noqa: BLE001 - network errors vary by platform
            last_error = exc
        if attempt < HTTP_RETRIES:
            time.sleep(0.6 * (2 ** attempt))
    if isinstance(last_error, urllib.error.HTTPError):
        raise last_error
    raise RuntimeError(f"{type(last_error).__name__}: {last_error}")


def _decode(raw: bytes, content_type: str = "") -> str:
    if raw[:2] == b"\x1f\x8b":
        raw = gzip.decompress(raw)
    if raw.startswith(codecs.BOM_UTF8):
        return raw.decode("utf-8-sig", "replace")
    if raw.startswith((codecs.BOM_UTF16_LE, codecs.BOM_UTF16_BE)):
        return raw.decode("utf-16", "replace")
    m = re.search(r"charset=[\"']?([\w-]+)", content_type, re.I)
    candidates: list[str] = []
    if m:
        candidates.append(m.group(1))
    head = raw[:600].decode("ascii", "ignore")
    m = re.search(r"encoding=[\"']([\w-]+)[\"']", head, re.I)
    if m:
        candidates.append(m.group(1))
    candidates.extend(["utf-8", "gb18030"])
    for enc in candidates:
        try:
            return raw.decode(enc)
        except (LookupError, UnicodeDecodeError):
            continue
    return raw.decode("utf-8", "replace")


def _parse_date(value: str, fallback: datetime) -> datetime:
    value = (value or "").strip()
    if not value:
        return fallback
    try:
        dt = parsedate_to_datetime(value)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    except (TypeError, ValueError, IndexError):
        pass
    try:
        iso = value.replace("Z", "+00:00")
        dt = datetime.fromisoformat(iso)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    except ValueError:
        return fallback


def _child_text(node: ET.Element, *names: str) -> str:
    wanted = {n.lower() for n in names}
    for child in list(node):
        if _local(child.tag) in wanted:
            text = "".join(child.itertext()).strip()
            if text:
                return text
    return ""


def _atom_link(entry: ET.Element) -> str:
    fallback = ""
    for child in list(entry):
        if _local(child.tag) != "link":
            continue
        href = (child.attrib.get("href") or "").strip()
        if not href:
            continue
        rel = (child.attrib.get("rel") or "alternate").lower()
        typ = (child.attrib.get("type") or "").lower()
        if rel == "alternate" and ("html" in typ or not typ):
            return href
        if not fallback and rel == "alternate":
            fallback = href
    return fallback


def _extract_image(entry: ET.Element, html_blobs: list[str]) -> str:
    for child in list(entry):
        name = _local(child.tag)
        if name in ("thumbnail", "content", "enclosure"):
            url = child.attrib.get("url") or child.attrib.get("href") or ""
            typ = (child.attrib.get("type") or "").lower()
            medium = (child.attrib.get("medium") or "").lower()
            if url.startswith("http") and (
                name == "thumbnail"
                or medium == "image"
                or typ.startswith("image/")
                or re.search(r"\.(jpe?g|png|webp)(\?|$)", url, re.I)
            ):
                return url
        if name == "link" and (child.attrib.get("rel") or "").lower() == "enclosure":
            url = child.attrib.get("href") or ""
            if (child.attrib.get("type") or "").lower().startswith("image/"):
                return url
    for blob in html_blobs:
        m = _IMG_SRC_RE.search(blob or "")
        if m and m.group(1).startswith("http"):
            return html.unescape(m.group(1))
    return ""


def parse_feed(
    raw: bytes,
    *,
    now: datetime | None = None,
    language: str = "en",
    content_type: str = "",
) -> list[FeedItem]:
    """Parse RSS 2.0, RSS 1.0/RDF or Atom into normalised FeedItems."""
    now = now or datetime.now(timezone.utc)
    text = _decode(raw, content_type).strip()
    if not text:
        return []
    text = _INVALID_XML_RE.sub("", text)
    # A single unescaped ampersand in a title otherwise discards an entire feed.
    text = _BARE_AMP_RE.sub("&amp;", text)
    try:
        root = ET.fromstring(text)
    except ET.ParseError:
        # Some feeds prepend whitespace or a second XML declaration; try the
        # first real element start.
        start = re.search(r"<(rss|feed|rdf:RDF)\b", text)
        if not start:
            raise
        text = re.sub(r"^\s*<\?xml[^>]*\?>", "", text[start.start():])
        root = ET.fromstring(text)

    root_name = _local(root.tag)
    if root_name == "feed":
        entries = [c for c in list(root) if _local(c.tag) == "entry"]
        is_atom = True
    else:
        entries = [c for c in list(root) if _local(c.tag) == "item"]
        if not entries:
            # RDF feeds can nest items below a channel-like wrapper.
            entries = [e for e in root.iter() if _local(e.tag) == "item"]
        is_atom = False

    items: list[FeedItem] = []
    seen_urls: set[str] = set()
    for entry in entries[: MAX_ITEMS_PER_FEED * 2]:
        title = strip_html(_child_text(entry, "title"))
        if not title:
            continue
        if is_atom:
            url = _atom_link(entry)
            published_raw = _child_text(entry, "published", "updated", "date")
            summary_raw = _child_text(entry, "summary", "subtitle")
            content_raw = _child_text(entry, "content", "encoded")
            author = _child_text(entry, "author", "creator")
            guid = _child_text(entry, "id")
        else:
            url = _child_text(entry, "link", "guid").strip()
            if not url.startswith("http"):
                # <link> can be empty while <guid isPermaLink="true"> holds it.
                for c in list(entry):
                    if _local(c.tag) == "guid" and c.attrib.get("isPermaLink", "true") == "true":
                        url = (c.text or "").strip()
                        break
            published_raw = _child_text(entry, "pubdate", "published", "updated", "date")
            summary_raw = _child_text(entry, "description", "summary")
            content_raw = _child_text(entry, "encoded", "content")
            author = _child_text(entry, "creator", "author")
            guid = _child_text(entry, "guid")

        if not url.startswith(("http://", "https://")):
            continue
        url = html.unescape(url).strip()
        if url in seen_urls:
            continue
        seen_urls.add(url)

        tags: list[str] = []
        for child in list(entry):
            if _local(child.tag) == "category":
                value = (child.attrib.get("term") or "".join(child.itertext())).strip()
                value = strip_html(value)
                if value and len(value) <= 40 and value not in tags:
                    tags.append(value)

        published = _parse_date(published_raw, now)
        if published > now.replace(microsecond=0) + timedelta(hours=24):
            published = now
        blobs = [summary_raw, content_raw]
        raw_body = content_raw if len(strip_html(content_raw)) > len(strip_html(summary_raw)) else summary_raw
        summary = make_summary(raw_body or summary_raw, title=title)
        image = _extract_image(entry, blobs)
        if author and "<" in author:
            author = strip_html(author)
        item = FeedItem(
            title=re.sub(r"\s+", " ", title).strip(),
            url=url,
            published_at=published,
            summary=summary,
            content=strip_html(raw_body)[:12000],
            author=author[:80],
            image_url=image,
            tags=clean_tags(tags)[:6],
            guid=guid[:300] or url,
            language=language,
        )
        items.append(item)

    items.sort(key=lambda i: i.published_at, reverse=True)
    return items[:MAX_ITEMS_PER_FEED]


def fetch_source(
    source: SourceRecord,
    *,
    now: datetime | None = None,
    timeout: int = HTTP_TIMEOUT_SECONDS,
) -> SourceResult:
    now = now or datetime.now(timezone.utc)
    started = time.monotonic()
    try:
        raw, status, _ = _request(source.feed_url, timeout=timeout)
        items = parse_feed(raw, now=now, language=source.language)
        elapsed = int((time.monotonic() - started) * 1000)
        if not items:
            return SourceResult(
                source_id=source.id,
                ok=False,
                error="feed parsed but contained no usable items",
                http_status=status,
                elapsed_ms=elapsed,
            )
        qualities = [
            item_quality(
                title=i.title,
                url=i.url,
                summary=i.summary,
                image_url=i.image_url,
                published=bool(i.published_at),
                trust=source.trust,
            )
            for i in items
        ]
        return SourceResult(
            source_id=source.id,
            ok=True,
            items=items,
            http_status=status,
            elapsed_ms=elapsed,
            quality=round(sum(qualities) / len(qualities), 3),
        )
    except Exception as exc:  # noqa: BLE001
        return SourceResult(
            source_id=source.id,
            ok=False,
            error=f"{type(exc).__name__}: {exc}"[:240],
            elapsed_ms=int((time.monotonic() - started) * 1000),
        )


class _AlternateLinkParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.links: list[tuple[str, str]] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag.lower() != "link":
            return
        data = {k.lower(): (v or "") for k, v in attrs}
        rel = data.get("rel", "").lower().split()
        typ = data.get("type", "").lower()
        href = data.get("href", "").strip()
        if "alternate" in rel and href and ("rss" in typ or "atom" in typ or "xml" in typ):
            self.links.append((data.get("title", "").strip(), href))


def discover_feed_urls(page_url: str, timeout: int = HTTP_TIMEOUT_SECONDS) -> list[tuple[str, str]]:
    """Best-effort feed autodiscovery from a blog's <link rel=alternate> tags."""
    try:
        raw, _, final_url = _request(page_url, timeout=timeout)
        parser = _AlternateLinkParser()
        parser.feed(_decode(raw[:800_000]))
        out: list[tuple[str, str]] = []
        seen: set[str] = set()
        for title, href in parser.links:
            full = urllib.parse.urljoin(final_url, href)
            if not full.startswith(("http://", "https://")) or full in seen:
                continue
            seen.add(full)
            out.append((title, full))
        return out[:4]
    except Exception:  # noqa: BLE001 - discovery is intentionally non-fatal
        return []