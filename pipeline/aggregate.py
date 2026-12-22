"""Prism AI News — daily static JSON generator.

Run:
    python3 pipeline/aggregate.py
    python3 pipeline/aggregate.py --offline-fixtures pipeline/tests/fixtures
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
import traceback
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Callable

# Allow direct script execution: `python3 pipeline/aggregate.py`.
sys.path.insert(0, str(Path(__file__).resolve().parent))

from prism_news import config  # noqa: E402
from prism_news.dedupe import dedupe_items, select_for_feed  # noqa: E402
from prism_news.fetch import discover_feed_urls, fetch_source  # noqa: E402
from prism_news.models import SourceRecord, SourceResult  # noqa: E402
from prism_news.registry import SourceRegistry  # noqa: E402
from prism_news.translate import localize_payload  # noqa: E402

TRANSLATIONS_PATH = config.PIPELINE_DIR / "translations_zh.json"


class PipelineError(RuntimeError):
    """Raised when a run cannot satisfy the publication contract."""


def atomic_write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(text)
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp_name, path)
    finally:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)


def _now(value: str | None) -> datetime:
    if not value:
        return datetime.now(timezone.utc).replace(microsecond=0)
    dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _discover(registry: SourceRegistry, discover_fn: Callable[[str], list[tuple[str, str]]]) -> int:
    found: list[dict[str, str]] = []
    for page in config.DISCOVERY_PAGES:
        try:
            links = discover_fn(page)
        except Exception:  # noqa: BLE001 - optional enrichment only
            links = []
        for title, feed_url in links:
            found.append({
                "title": title,
                "feed_url": feed_url,
                "discovered_from": page,
            })
    added = registry.add_discovered(found)
    return len(added)


def build_edition(
    registry: SourceRegistry,
    *,
    now: datetime,
    fetch_fn: Callable[[SourceRecord], SourceResult] = fetch_source,
    discover_fn: Callable[[str], list[tuple[str, str]]] | None = discover_feed_urls,
    max_articles: int = config.MAX_ARTICLES,
) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    """Advance source state and build the deduplicated edition for this run."""
    targets = list(registry.active)
    results: dict[str, SourceResult] = {}

    # Bounded concurrency keeps a single slow feed from holding the edition.
    if targets:
        with ThreadPoolExecutor(max_workers=min(5, len(targets))) as pool:
            futures = {pool.submit(fetch_fn, rec): rec for rec in targets}
            for future in as_completed(futures):
                rec = futures[future]
                try:
                    results[rec.id] = future.result()
                except Exception as exc:  # noqa: BLE001
                    results[rec.id] = SourceResult(
                        source_id=rec.id, ok=False, error=f"worker_error: {type(exc).__name__}: {exc}"[:240]
                    )

    for rec in targets:
        result = results.get(rec.id) or SourceResult(source_id=rec.id, ok=False, error="no result")
        registry.record_result(rec, result, now)

    discovered_count = _discover(registry, discover_fn) if discover_fn else 0

    # Probe a small number of candidates to keep the active pool healthy.
    promoted_payload = registry.promote_candidates(fetch_fn, now=now)
    for rec, result in promoted_payload:
        # Trial candidates contribute to today's edition immediately.
        results[rec.id] = result

    entries = []
    for rec in registry.active:
        result = results.get(rec.id)
        if result and result.ok:
            for item in result.items:
                entries.append((item, rec))

    articles, dedupe_stats = dedupe_items(entries, now=now)
    selected = select_for_feed(articles, max_articles=max_articles)

    active_now = registry.active
    ok_ids = {sid for sid, r in results.items() if r.ok}
    stats = {
        **dedupe_stats,
        "sources_checked": len(targets),
        "sources_ok": sum(1 for rec in registry.records.values() if rec.id in ok_ids),
        "sources_failed": sum(1 for sid, r in results.items() if not r.ok),
        "sources_active": sum(1 for r in active_now if r.status == "active"),
        "sources_trial": sum(1 for r in active_now if r.status == "trial"),
        "sources_retired_total": len(registry.retired),
        "candidates_waiting": len(registry.candidates),
        "candidates_discovered": discovered_count,
        "candidates_promoted": len(promoted_payload),
        "published": len(selected),
        "distinct_published_sources": len({a["source_id"] for a in selected}),
        "ok_source_ids": sorted(ok_ids),
    }
    registry.run_log.append({
        "at": now.isoformat(),
        "checked": stats["sources_checked"],
        "ok": stats["sources_ok"],
        "failed": stats["sources_failed"],
        "fetched": stats["fetched"],
        "published": stats["published"],
        "duplicates_removed": stats["total_duplicates_removed"],
        "promoted": [rec.id for rec, _ in promoted_payload],
    })
    registry.run_log = registry.run_log[-60:]
    return selected, stats


def make_payload(
    selected: list[dict[str, Any]],
    registry: SourceRegistry,
    stats: dict[str, Any],
    now: datetime,
) -> dict[str, Any]:
    # Keep source health visible to the app (for transparency + debugging)
    # without exposing internal run logs or feed errors.
    source_health = []
    order = {"active": 0, "trial": 1, "retired": 2, "candidate": 3}
    for rec in sorted(registry.records.values(), key=lambda r: (order.get(r.status, 9), -r.quality_score, r.name)):
        if rec.status == "candidate":
            continue
        entry = rec.public_dict()
        entry.update({
            "quality_score": round(rec.quality_score, 3),
            "last_item_at": rec.last_item_at,
            "retired_reason": rec.retired_reason,
            "trial_runs": rec.trial_runs if rec.status == "trial" else 0,
        })
        # Never ship a retired feed credential-like query or diagnostics.
        source_health.append(entry)

    return {
        "schema_version": 1,
        "generated_at": now.isoformat(),
        "edition": "Daily Signal",
        "count": len(selected),
        "source_count": len({a["source_id"] for a in selected}),
        "stats": stats,
        "sources": source_health,
        "articles": selected,
    }


def validate_payload(payload: dict[str, Any], *, allow_low: bool = False) -> None:
    count = len(payload.get("articles", []))
    distinct = len({a.get("source_id") for a in payload.get("articles", [])})
    if allow_low:
        return
    if count < config.MIN_ARTICLES_FOR_PUBLISH:
        raise PipelineError(
            f"only {count} articles survived (minimum {config.MIN_ARTICLES_FOR_PUBLISH}); "
            "keeping the previous news.json"
        )
    if distinct < config.MIN_SOURCES_FOR_PUBLISH:
        raise PipelineError(
            f"only {distinct} distinct sources survived (minimum {config.MIN_SOURCES_FOR_PUBLISH}); "
            "keeping the previous news.json"
        )
    for article in payload["articles"]:
        if not article.get("title") or not article.get("url", "").startswith(("http://", "https://")):
            raise PipelineError("article missing title or valid URL")


def run(
    *,
    now: datetime | None = None,
    sources_path: Path = config.SEED_SOURCES_PATH,
    candidates_path: Path = config.CANDIDATES_PATH,
    state_path: Path = config.STATE_PATH,
    output_path: Path = config.DEFAULT_OUTPUT,
    fetch_fn: Callable[[SourceRecord], SourceResult] = fetch_source,
    discover_fn: Callable[[str], list[tuple[str, str]]] | None = discover_feed_urls,
    allow_low: bool = False,
    persist: bool = True,
    max_articles: int = config.MAX_ARTICLES,
    translations_path: Path = TRANSLATIONS_PATH,
    translate_network: bool = False,
) -> dict[str, Any]:
    now = now or datetime.now(timezone.utc).replace(microsecond=0)
    registry = SourceRegistry.load(sources_path, candidates_path, state_path)
    existing_candidates = json.loads(candidates_path.read_text("utf-8")) if candidates_path.exists() else []
    selected, stats = build_edition(
        registry,
        now=now,
        fetch_fn=fetch_fn,
        discover_fn=discover_fn,
        max_articles=max_articles,
    )
    payload = make_payload(selected, registry, stats, now)
    localize_payload(payload, translations_path, allow_network=translate_network)
    validate_payload(payload, allow_low=allow_low)

    if persist:
        # State and candidate pool are written even when low, so the next run
        # knows which sources failed; news.json is only replaced after checks.
        atomic_write_json(state_path, registry.to_state(now))
        updated_candidates = registry.candidates_file_payload(existing_candidates)
        if updated_candidates != existing_candidates:
            atomic_write_json(candidates_path, updated_candidates)
        atomic_write_json(output_path, payload)
    return payload


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build Prism AI News static JSON")
    parser.add_argument("--now", help="Override UTC timestamp (ISO 8601), for reproducible runs")
    parser.add_argument("--output", type=Path, default=config.DEFAULT_OUTPUT)
    parser.add_argument("--state", type=Path, default=config.STATE_PATH)
    parser.add_argument("--sources", type=Path, default=config.SEED_SOURCES_PATH)
    parser.add_argument("--candidates", type=Path, default=config.CANDIDATES_PATH)
    parser.add_argument("--max-articles", type=int, default=config.MAX_ARTICLES)
    parser.add_argument("--no-discovery", action="store_true", help="Skip HTML feed autodiscovery")
    parser.add_argument("--allow-low", action="store_true", help="Publish even below safety minimums (dev only)")
    parser.add_argument("--translations", type=Path, default=TRANSLATIONS_PATH,
                        help="Chinese translation seed/cache JSON")
    parser.add_argument("--no-translate-network", action="store_true",
                        help="Use only local translation seed/cache (no free web translation)")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)

    now = _now(args.now)
    try:
        payload = run(
            now=now,
            sources_path=args.sources,
            candidates_path=args.candidates,
            state_path=args.state,
            output_path=args.output,
            discover_fn=None if args.no_discovery else discover_feed_urls,
            allow_low=args.allow_low,
            max_articles=args.max_articles,
            translations_path=args.translations,
            translate_network=not args.no_translate_network,
        )
    except PipelineError as exc:
        print(f"[prism] PUBLISH BLOCKED: {exc}", file=sys.stderr)
        return 2
    except Exception:  # noqa: BLE001
        traceback.print_exc()
        return 1

    if not args.quiet:
        s = payload["stats"]
        print(
            f"[prism] {payload['generated_at']}  published={s['published']} "
            f"distinct_sources={s['distinct_published_sources']} "
            f"fetched={s['fetched']} deduped={s['total_duplicates_removed']} "
            f"ok={s['sources_ok']}/{s['sources_checked']} "
            f"active={s['sources_active']} trial={s['sources_trial']} "
            f"retired_total={s['sources_retired_total']} "
            f"promoted={s['candidates_promoted']} discovered={s['candidates_discovered']}"
        )
        for a in payload["articles"][:6]:
            extra = f" (+{a['coverage_count'] - 1} more)" if a["coverage_count"] > 1 else ""
            print(f"  - [{a['source_name']}] {a['title'][:88]}{extra}")
        print(f"[prism] wrote {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())