"""Sanity-check a Prism news.json before it is committed or shipped.

Exit code 0 means the edition satisfies the publication contract:
- valid ISO timestamp and >= 10 articles
- >= 6 distinct sources, no duplicate normalised titles
- >= 60% of articles carry a non-empty summary
- every article has title/source/url/published_at; URL is https
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import datetime
from pathlib import Path

MIN_ARTICLES = 10
MIN_SOURCES = 6
MIN_SUMMARY_RATIO = 0.60
MIN_POINTS_RATIO = 0.85


def normalise_title(title: str) -> str:
    return re.sub(r"[\s\W_]+", "", title.lower())


def verify(path: Path) -> list[str]:
    errors: list[str] = []
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        return [f"cannot read {path}: {exc}"]

    articles = data.get("articles")
    if not isinstance(articles, list):
        return ["missing articles list"]

    try:
        datetime.fromisoformat(str(data.get("generated_at", "")).replace("Z", "+00:00"))
    except ValueError:
        errors.append("generated_at is not valid ISO 8601")

    if len(articles) < MIN_ARTICLES:
        errors.append(f"only {len(articles)} articles (need >= {MIN_ARTICLES})")

    sources: set[str] = set()
    seen_titles: dict[str, str] = {}
    with_summary = 0
    with_points = 0
    with_chinese = 0
    cjk_re = re.compile(r"[\u3400-\u9fff]")
    for index, article in enumerate(articles):
        label = f"article[{index}]"
        title = str(article.get("title") or "").strip()
        source_id = str(article.get("source_id") or article.get("source_name") or "").strip()
        url = str(article.get("url") or "").strip()
        if not title or not source_id or not url or not article.get("published_at"):
            errors.append(f"{label}: missing title/source/url/published_at")
            continue
        if not url.startswith("https://"):
            errors.append(f"{label}: url must be https ({url[:40]})")
        sources.add(source_id)
        key = normalise_title(title)
        if key in seen_titles:
            errors.append(f"{label}: duplicate title with article {seen_titles[key]} ({title[:40]})")
        else:
            seen_titles[key] = str(index)
        if str(article.get("summary") or "").strip():
            with_summary += 1
        if str(article.get("key_points_zh") or article.get("summary_zh") or "").strip():
            with_points += 1
        if cjk_re.search(str(article.get("title_zh") or "")) and cjk_re.search(
            str(article.get("summary_zh") or "")
        ):
            with_chinese += 1

    if len(sources) < MIN_SOURCES:
        errors.append(f"only {len(sources)} distinct sources (need >= {MIN_SOURCES})")

    if articles:
        ratio = with_summary / len(articles)
        if ratio < MIN_SUMMARY_RATIO:
            errors.append(f"summary coverage {ratio:.0%} below {MIN_SUMMARY_RATIO:.0%}")
        points_ratio = with_points / len(articles)
        if points_ratio < MIN_POINTS_RATIO:
            errors.append(f"Chinese key points coverage {points_ratio:.0%} below {MIN_POINTS_RATIO:.0%}")
        if with_chinese != len(articles):
            errors.append(
                f"only {with_chinese}/{len(articles)} articles have Chinese title + summary"
            )

    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Verify Prism news.json")
    parser.add_argument("path", nargs="?", type=Path, default=Path("assets/data/news.json"))
    args = parser.parse_args(argv)
    errors = verify(args.path)
    if errors:
        for error in errors:
            print(f"[verify] FAIL: {error}", file=sys.stderr)
        return 1
    data = json.loads(args.path.read_text(encoding="utf-8"))
    print(
        f"[verify] OK: {len(data['articles'])} articles, "
        f"{len({a.get('source_id') or a.get('source_name') for a in data['articles']})} sources, "
        f"generated_at={data.get('generated_at')}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
