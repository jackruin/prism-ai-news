"""Two-stage dedupe: canonical URL, then bilingual title-similarity clustering."""

from __future__ import annotations

import hashlib
import math
import re
import urllib.parse
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Any

from .config import (
    DEDUPE_TITLE_THRESHOLD,
    DEDUPE_WINDOW_HOURS,
    MAX_ARTICLES,
    MAX_ARTICLES_PER_SOURCE,
)
from .models import FeedItem, SourceRecord
from .text import (
    classify_category,
    event_similarity,
    item_quality,
    clean_tags,
    looks_like_ai_news,
    title_similarity,
)

_TRACKING_PARAMS = {
    "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content",
    "utm_id", "fbclid", "gclid", "mc_cid", "mc_eid", "ref", "ref_src",
    "spm", "from", "share_token", "source",
}


def canonical_url(url: str) -> str:
    parsed = urllib.parse.urlsplit(url.strip())
    host = parsed.netloc.lower().removeprefix("www.")
    path = re.sub(r"/+", "/", parsed.path or "/")
    if path != "/":
        path = path.rstrip("/")
    query = [
        (k, v)
        for k, v in urllib.parse.parse_qsl(parsed.query, keep_blank_values=False)
        if k.lower() not in _TRACKING_PARAMS and not k.lower().startswith("utm_")
    ]
    query.sort()
    return urllib.parse.urlunsplit(("https", host, path, urllib.parse.urlencode(query), ""))


def _clean_source_name(name: str) -> str:
    return re.sub(r"\s+", " ", name).strip()


@dataclass
class Cluster:
    now: datetime
    members: list[dict[str, Any]] = field(default_factory=list)
    rep: dict[str, Any] | None = None

    def add(self, article: dict[str, Any]) -> None:
        self.members.append(article)
        if self.rep is None:
            self.rep = article
            return
        # Representative preference: authoritative + complete + fresh. This is
        # the version a reader sees; other outlets become "also covered by".
        current = self.rep
        def authority(a: dict[str, Any]) -> float:
            age_h = max(0.0, (self.now - a["_published_dt"]).total_seconds() / 3600)
            freshness = math.exp(-age_h / 72)
            summary_bonus = min(len(a.get("summary", "")) / 180, 1.0) * 0.08
            image_bonus = 0.03 if a.get("image_url") else 0.0
            return (
                a["_trust"] * 0.42
                + a["_quality"] * 0.32
                + freshness * 0.15
                + summary_bonus
                + image_bonus
            )
        if authority(article) > authority(current):
            self.rep = article


def dedupe_items(
    entries: list[tuple[FeedItem, SourceRecord]],
    *,
    now: datetime | None = None,
    threshold: float = DEDUPE_TITLE_THRESHOLD,
    event_threshold: float = 0.42,
    window_hours: int = DEDUPE_WINDOW_HOURS,
) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    """Deduplicate raw (item, source) pairs and return ranked article dicts.

    Stage 1 drops identical canonical URLs. Stage 2 clusters near-identical
    headlines inside a rolling time window; each cluster is emitted once with
    an `related_sources` list so the UI can show corroborating coverage.
    """
    now = now or datetime.now(timezone.utc)
    before_all = len(entries)

    prepared: list[dict[str, Any]] = []
    off_topic = 0
    for item, source in entries:
        title = item.title.strip()
        if not title or not item.url.startswith(("http://", "https://")):
            continue
        if not looks_like_ai_news(title, item.summary, item.tags):
            off_topic += 1
            continue
        category_key, category_label = classify_category(title, item.summary)
        quality = item_quality(
            title=title,
            url=item.url,
            summary=item.summary,
            image_url=item.image_url,
            published=True,
            trust=source.trust,
        )
        prepared.append({
            "title": title,
            "summary": item.summary,
            "content": item.content[:4000],
            "url": item.url,
            "canonical_url": canonical_url(item.url),
            "published_at": item.published_at.isoformat(),
            "author": item.author,
            "image_url": item.image_url,
            "tags": list(item.tags),
            "language": item.language,
            "source_id": source.id,
            "source_name": _clean_source_name(source.name),
            "source_url": source.site_url,
            "source_accent": source.accent,
            "category": category_key,
            "category_label": category_label,
            "quality_score": quality,
            "_published_dt": item.published_at,
            "_trust": source.trust,
            "_quality": quality,
        })

    # Stage 1 — exact article identity.
    url_seen: set[str] = set()
    unique_urls: list[dict[str, Any]] = []
    for a in prepared:
        if a["canonical_url"] in url_seen:
            continue
        url_seen.add(a["canonical_url"])
        unique_urls.append(a)

    url_removed = len(prepared) - len(unique_urls)

    # Stage 2 — graph clustering inside the rolling time window. A pair is
    # linked when either the headline score or the event-fingerprint score
    # clears its threshold. Connected components avoid greedy order effects:
    # a Chinese story can anchor an English cluster that a middle article did
    # not directly resemble.
    ordered = sorted(unique_urls, key=lambda a: a["_published_dt"], reverse=True)
    n = len(ordered)
    parent = list(range(n))

    def find(x: int) -> int:
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    def union(a: int, b: int) -> None:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra

    window_seconds = window_hours * 3600
    for i in range(n):
        for j in range(i + 1, n):
            dt_i = ordered[i]["_published_dt"]
            dt_j = ordered[j]["_published_dt"]
            if (dt_i - dt_j).total_seconds() > window_seconds:
                break  # sorted newest first: every later j is even older
            ts = title_similarity(ordered[i]["title"], ordered[j]["title"])
            if ts >= threshold:
                union(i, j)
                continue
            es = event_similarity(
                ordered[i]["title"], ordered[i]["summary"],
                ordered[j]["title"], ordered[j]["summary"],
            )
            if es >= event_threshold:
                union(i, j)

    grouped: dict[int, list[dict[str, Any]]] = {}
    for idx, article in enumerate(ordered):
        grouped.setdefault(find(idx), []).append(article)
    clusters: list[Cluster] = []
    for members in grouped.values():
        c = Cluster(now=now)
        for member in members:
            c.add(member)
        clusters.append(c)

    title_removed = len(unique_urls) - len(clusters)

    articles: list[dict[str, Any]] = []
    for cluster in clusters:
        rep = cluster.rep
        if rep is None:
            continue
        # Fill gaps from corroborating coverage; title/url always from the rep.
        if not rep["summary"]:
            summaries = [m["summary"] for m in cluster.members if m["summary"]]
            if summaries:
                rep["summary"] = max(summaries, key=len)
        if not rep["image_url"]:
            images = [m["image_url"] for m in cluster.members if m["image_url"]]
            if images:
                rep["image_url"] = images[0]
        tags: list[str] = []
        for member in cluster.members:
            for tag in member["tags"]:
                if tag not in tags:
                    tags.append(tag)
        rep["tags"] = clean_tags(tags)[:6]

        other_sources: list[str] = []
        for member in cluster.members:
            if member["source_id"] != rep["source_id"] and member["source_name"] not in other_sources:
                other_sources.append(member["source_name"])
        rep["related_sources"] = other_sources
        rep["coverage_count"] = len(other_sources) + 1
        rep["also_covered_by"] = [
            {"source_id": m["source_id"], "source_name": m["source_name"], "url": m["url"]}
            for m in cluster.members if m["source_id"] != rep["source_id"]
        ][:6]

        age_hours = max(0.0, (now - rep["_published_dt"]).total_seconds() / 3600)
        freshness = math.exp(-age_hours / 42.0)
        coverage = min(max(0, rep["coverage_count"] - 1) / 3.0, 1.0)
        trending = (
            rep["_trust"] * 0.36
            + rep["_quality"] * 0.24
            + freshness * 0.30
            + coverage * 0.10
        )
        rep["trending_score"] = round(trending, 4)
        rep["age_hours"] = round(age_hours, 2)
        rep["id"] = hashlib.sha1(rep["canonical_url"].encode("utf-8")).hexdigest()[:12]
        for private_key in ("_published_dt", "_trust", "_quality"):
            rep.pop(private_key, None)
        articles.append(rep)

    articles.sort(key=lambda a: (a["trending_score"], a["published_at"]), reverse=True)

    stats = {
        "fetched": before_all,
        "after_url_dedupe": len(unique_urls),
        "after_title_dedupe": len(articles),
        "url_duplicates_removed": url_removed,
        "title_duplicates_removed": title_removed,
        "off_topic_removed": off_topic,
        "total_duplicates_removed": url_removed + title_removed,
        "clusters_with_multiple_sources": sum(1 for a in articles if a["coverage_count"] > 1),
        "threshold": threshold,
        "event_threshold": event_threshold,
        "window_hours": window_hours,
    }
    return articles, stats


def select_for_feed(
    articles: list[dict[str, Any]],
    *,
    max_articles: int = MAX_ARTICLES,
    per_source: int = MAX_ARTICLES_PER_SOURCE,
) -> list[dict[str, Any]]:
    """Rank by trending score while guaranteeing source variety."""
    selected: list[dict[str, Any]] = []
    counts: dict[str, int] = {}
    overflow: list[dict[str, Any]] = []
    for a in articles:
        sid = a["source_id"]
        if counts.get(sid, 0) < per_source and len(selected) < max_articles:
            selected.append(a)
            counts[sid] = counts.get(sid, 0) + 1
        else:
            overflow.append(a)
    # If the first pass could not fill the edition (few sources), relax the cap.
    for a in overflow:
        if len(selected) >= max_articles:
            break
        selected.append(a)
    selected.sort(key=lambda a: (a["trending_score"], a["published_at"]), reverse=True)
    return selected[:max_articles]