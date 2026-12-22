"""Source lifecycle: self-healing active pool, trial candidates and retirement."""

from __future__ import annotations

import hashlib
import json
import re
import urllib.parse
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Callable

from . import config
from .dedupe import canonical_url
from .models import FeedItem, SourceRecord, SourceResult

_ACCENTS = ["#7C6BFF", "#5BE7FF", "#FF7A8A", "#FFB86B", "#58E0A5", "#B58CFF", "#3DA9FC", "#FF6B6B"]


def _slug(text: str) -> str:
    value = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return value[:42] or "source"


def _parse_dt(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
        return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
    except ValueError:
        return None


class SourceRegistry:
    def __init__(
        self,
        seeds: list[dict[str, Any]],
        candidates: list[dict[str, Any]] | None = None,
        state: dict[str, Any] | None = None,
    ) -> None:
        self.records: dict[str, SourceRecord] = {}
        self.discovery_log: list[dict[str, Any]] = []
        self.run_log: list[dict[str, Any]] = []
        if state:
            self.discovery_log = list(state.get("discovery_log", []))[-30:]
            self.run_log = list(state.get("run_log", []))[-60:]
            for sid, raw in state.get("sources", {}).items():
                try:
                    self.records[sid] = SourceRecord(**raw)
                except TypeError:
                    # Forward/backward compatible with added optional fields.
                    allowed = SourceRecord.__dataclass_fields__.keys()
                    self.records[sid] = SourceRecord(**{k: v for k, v in raw.items() if k in allowed})

        for raw in seeds:
            self._upsert_metadata(raw, default_status="active", discovered_from="seed")
        for raw in candidates or []:
            self._upsert_metadata(raw, default_status="candidate", discovered_from="candidate_pool")

    # ------------------------------------------------------------------ loading
    @classmethod
    def load(
        cls,
        sources_path: Path = config.SEED_SOURCES_PATH,
        candidates_path: Path = config.CANDIDATES_PATH,
        state_path: Path = config.STATE_PATH,
    ) -> "SourceRegistry":
        seeds = json.loads(sources_path.read_text("utf-8")) if sources_path.exists() else []
        candidates = json.loads(candidates_path.read_text("utf-8")) if candidates_path.exists() else []
        state = json.loads(state_path.read_text("utf-8")) if state_path.exists() else None
        return cls(seeds, candidates, state)

    def _upsert_metadata(self, raw: dict[str, Any], *, default_status: str, discovered_from: str) -> SourceRecord:
        sid = _slug(str(raw.get("id") or raw.get("name") or "source"))
        existing = self.records.get(sid)
        if existing is None:
            existing = SourceRecord(
                id=sid,
                name=str(raw.get("name") or sid),
                feed_url=str(raw["feed_url"]),
                site_url=str(raw.get("site_url") or urllib.parse.urlsplit(str(raw["feed_url"])).scheme + "://" + urllib.parse.urlsplit(str(raw["feed_url"])).netloc),
                language=str(raw.get("language") or "en"),
                trust=float(raw.get("trust", 0.75)),
                accent=str(raw.get("accent") or _ACCENTS[len(self.records) % len(_ACCENTS)]),
                status=default_status,
                discovered_from=discovered_from,
            )
            self.records[sid] = existing
        else:
            # Refresh editable metadata, never resurrect a retired source or
            # overwrite lifecycle counters from the static seed list.
            existing.name = str(raw.get("name") or existing.name)
            existing.feed_url = str(raw.get("feed_url") or existing.feed_url)
            existing.site_url = str(raw.get("site_url") or existing.site_url)
            existing.language = str(raw.get("language") or existing.language)
            existing.trust = float(raw.get("trust", existing.trust))
            existing.accent = str(raw.get("accent") or existing.accent)
            if existing.discovered_from == "seed" and discovered_from == "candidate_pool":
                pass
        return existing

    # ------------------------------------------------------------------ queries
    @property
    def active(self) -> list[SourceRecord]:
        return [r for r in self.records.values() if r.status in ("active", "trial")]

    @property
    def candidates(self) -> list[SourceRecord]:
        return [r for r in self.records.values() if r.status == "candidate"]

    @property
    def retired(self) -> list[SourceRecord]:
        return [r for r in self.records.values() if r.status == "retired"]

    def get(self, source_id: str) -> SourceRecord | None:
        return self.records.get(source_id)

    # ------------------------------------------------------------------ lifecycle
    def _retire(self, record: SourceRecord, reason: str, now: datetime) -> None:
        if record.status == "retired":
            return
        record.status = "retired"
        record.retired_reason = reason
        record.retired_at = now.isoformat()

    def _mark_no_update(self, record: SourceRecord, now: datetime) -> None:
        today = now.date().isoformat()
        if record.last_no_update_date == today:
            return
        record.last_no_update_date = today
        record.consecutive_no_update_days += 1

    def record_result(self, record: SourceRecord, result: SourceResult, now: datetime) -> None:
        """Apply one fetch outcome and enforce retirement rules."""
        record.last_checked_at = now.isoformat()
        record.total_runs += 1
        record.quality_history = record.quality_history[-13:]

        if result.ok and result.items:
            latest = max(i.published_at for i in result.items)
            fresh_cutoff = now - timedelta(hours=config.FRESH_ITEM_HOURS)
            has_fresh = latest >= fresh_cutoff
            newest = max(result.items, key=lambda i: i.published_at)
            new_guid = newest.guid or newest.url
            has_new_guid = bool(new_guid) and new_guid != record.last_seen_guid

            record.consecutive_failures = 0
            record.last_success_at = now.isoformat()
            record.last_item_at = latest.isoformat()
            record.total_items += len(result.items)
            if new_guid:
                record.last_seen_guid = new_guid

            # Quality is blended over time so one noisy run cannot retire a
            # trustworthy source. First run uses the direct score.
            if record.quality_history:
                blended = round(record.quality_score * 0.55 + result.quality * 0.45, 3)
            else:
                blended = round(result.quality, 3)
            record.quality_score = blended
            record.quality_history.append(round(result.quality, 3))

            if has_fresh and (has_new_guid or record.total_runs == 1):
                record.consecutive_no_update_days = 0
                record.last_no_update_date = None
            elif not has_fresh:
                self._mark_no_update(record, now)
            elif not has_new_guid and record.status == "trial":
                # A trial feed that only repeats old items is not alive.
                self._mark_no_update(record, now)

            if record.status == "trial":
                record.trial_runs += 1
                if record.quality_score >= config.MIN_CANDIDATE_QUALITY and record.trial_runs >= config.TRIAL_RUNS:
                    record.status = "active"
                    record.notes = f"promoted from trial after {record.trial_runs} runs"
                    record.retired_reason = ""
                elif record.quality_score < config.MIN_CANDIDATE_QUALITY and record.trial_runs >= 2:
                    self._retire(record, "trial_quality_below_threshold", now)
                elif record.trial_runs >= config.TRIAL_RUNS + 1:
                    self._retire(record, "trial_expired_low_quality", now)
            elif record.status == "active":
                rolling = record.quality_history[-3:]
                if len(rolling) >= 3 and sum(rolling) / len(rolling) < config.MIN_SOURCE_QUALITY:
                    self._retire(record, "rolling_quality_below_threshold", now)
                elif record.consecutive_no_update_days >= config.MAX_IDLE_DAYS:
                    self._retire(record, f"no_fresh_update_for_{record.consecutive_no_update_days}_days", now)
            elif record.status == "candidate":
                # A candidate that happens to be fetched directly is treated as
                # a trial from this run onward.
                record.status = "trial"
                record.trial_runs = 1
            return

        # Failure path: parse errors, empty feeds, HTTP errors, timeouts.
        record.consecutive_failures += 1
        self._mark_no_update(record, now)
        record.quality_history.append(0.0)
        record.quality_history = record.quality_history[-14:]
        if record.quality_history:
            record.quality_score = round(record.quality_score * 0.85, 3)

        if record.status == "trial" and record.consecutive_failures >= config.TRIAL_MAX_FAILURES:
            self._retire(record, "trial_fetch_failed", now)
        elif record.status == "active" and record.consecutive_failures >= config.MAX_CONSECUTIVE_FAILURES:
            self._retire(record, "consecutive_fetch_failures", now)
        elif record.status == "active" and record.consecutive_no_update_days >= config.MAX_IDLE_DAYS:
            self._retire(record, f"no_fresh_update_for_{record.consecutive_no_update_days}_days", now)

    # ------------------------------------------------------------------ discovery
    def add_discovered(self, discovered: list[dict[str, str]]) -> list[SourceRecord]:
        """Add feeds found on external pages to the candidate pool."""
        existing_feeds = {canonical_url(r.feed_url) for r in self.records.values()}
        added: list[SourceRecord] = []
        for entry in discovered:
            feed_url = str(entry.get("feed_url", "")).strip()
            if not feed_url.startswith(("http://", "https://")):
                continue
            canon = canonical_url(feed_url)
            if canon in existing_feeds:
                continue
            host = urllib.parse.urlsplit(feed_url).netloc.lower().removeprefix("www.")
            base = _slug(host.split(".")[0] + "_" + str(entry.get("title") or "feed"))
            sid = base
            n = 2
            while sid in self.records:
                sid = f"{base}_{n}"
                n += 1
            rec = SourceRecord(
                id=sid,
                name=str(entry.get("title") or host),
                feed_url=feed_url,
                site_url=f"https://{host}",
                language="zh" if any("\u4e00" <= c <= "\u9fff" for c in str(entry.get("title", ""))) else "en",
                trust=0.72,
                accent=_ACCENTS[len(self.records) % len(_ACCENTS)],
                status="candidate",
                discovered_from=str(entry.get("discovered_from") or "web_discovery"),
            )
            self.records[sid] = rec
            existing_feeds.add(canon)
            added.append(rec)
            self.discovery_log.append({
                "at": datetime.now(timezone.utc).isoformat(),
                "source_id": sid,
                "feed_url": feed_url,
                "from": rec.discovered_from,
            })
        self.discovery_log = self.discovery_log[-30:]
        return added

    def promote_candidates(
        self,
        probe: Callable[[SourceRecord], SourceResult],
        *,
        now: datetime,
        max_promotions: int = config.MAX_PROMOTIONS_PER_RUN,
        max_active: int = config.MAX_ACTIVE_SOURCES,
    ) -> list[tuple[SourceRecord, SourceResult]]:
        """Probe candidates; return (record, probe_result) for those in trial."""
        slots = max(0, max_active - len(self.active))
        limit = min(slots, max_promotions)
        if limit <= 0:
            return []
        promoted: list[tuple[SourceRecord, SourceResult]] = []
        # Prefer high-trust curated candidates, then oldest untried.
        queue = sorted(self.candidates, key=lambda r: (-r.trust, r.id))
        fresh_cutoff = now - timedelta(hours=config.FRESH_ITEM_HOURS)
        for candidate in queue:
            if len(promoted) >= limit:
                break
            last_probe = _parse_dt(candidate.last_probed_at)
            if last_probe and candidate.probe_failures > 0 and (now - last_probe) < timedelta(hours=20):
                continue
            result = probe(candidate)
            candidate.last_probed_at = now.isoformat()
            candidate.total_runs += 0
            if not result.ok or not result.items:
                candidate.probe_failures += 1
                candidate.notes = f"probe failed: {result.error}"[:180]
                if candidate.probe_failures >= 3:
                    self._retire(candidate, "candidate_probe_failed", now)
                continue
            latest = max(i.published_at for i in result.items)
            if latest < fresh_cutoff or result.quality < config.MIN_CANDIDATE_QUALITY:
                candidate.probe_failures += 1
                candidate.notes = "probe rejected: stale items or low quality"[:180]
                if candidate.probe_failures >= 3:
                    self._retire(candidate, "candidate_stale_or_low_quality", now)
                continue
            newest = max(result.items, key=lambda i: i.published_at)
            candidate.status = "trial"
            candidate.trial_runs = 1
            candidate.total_runs = 1
            candidate.quality_score = round(result.quality, 3)
            candidate.quality_history = [round(result.quality, 3)]
            candidate.last_checked_at = now.isoformat()
            candidate.last_success_at = now.isoformat()
            candidate.last_item_at = latest.isoformat()
            candidate.last_seen_guid = newest.guid or newest.url
            candidate.consecutive_failures = 0
            candidate.consecutive_no_update_days = 0
            candidate.last_no_update_date = None
            candidate.probe_failures = 0
            candidate.retired_reason = ""
            candidate.notes = "entered trial via auto-promotion"
            promoted.append((candidate, result))
        return promoted

    # ------------------------------------------------------------------ outputs
    def to_state(self, now: datetime) -> dict[str, Any]:
        return {
            "version": 1,
            "updated_at": now.isoformat(),
            "sources": {sid: rec.state_dict() for sid, rec in sorted(self.records.items())},
            "discovery_log": self.discovery_log[-30:],
            "run_log": self.run_log[-60:],
        }

    def candidates_file_payload(self, existing: list[dict[str, Any]]) -> list[dict[str, Any]]:
        """Keep curated candidate metadata, appending web-discovered feeds."""
        out = list(existing)
        known = {canonical_url(str(x.get("feed_url", ""))) for x in out if x.get("feed_url")}
        for rec in self.records.values():
            if rec.status == "candidate" and rec.discovered_from not in ("seed", "candidate_pool"):
                cu = canonical_url(rec.feed_url)
                if cu not in known:
                    known.add(cu)
                    out.append({
                        "id": rec.id,
                        "name": rec.name,
                        "feed_url": rec.feed_url,
                        "site_url": rec.site_url,
                        "language": rec.language,
                        "trust": rec.trust,
                        "accent": rec.accent,
                    })
        return out


def item_fingerprint(items: list[FeedItem]) -> str:
    raw = "|".join(sorted((i.guid or i.url) for i in items))
    return hashlib.sha1(raw.encode("utf-8")).hexdigest()[:12]