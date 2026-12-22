"""Typed records passed between pipeline stages."""

from __future__ import annotations

from dataclasses import dataclass, field, asdict
from datetime import datetime
from typing import Any


@dataclass
class FeedItem:
    title: str
    url: str
    published_at: datetime
    summary: str = ""
    content: str = ""
    author: str = ""
    image_url: str = ""
    tags: list[str] = field(default_factory=list)
    guid: str = ""
    language: str = "en"

    def to_dict(self) -> dict[str, Any]:
        data = asdict(self)
        data["published_at"] = self.published_at.isoformat()
        return data


@dataclass
class SourceResult:
    source_id: str
    ok: bool
    items: list[FeedItem] = field(default_factory=list)
    error: str = ""
    http_status: int | None = None
    elapsed_ms: int = 0
    quality: float = 0.0


@dataclass
class SourceRecord:
    id: str
    name: str
    feed_url: str
    site_url: str
    language: str = "en"
    trust: float = 0.75
    accent: str = "#7C6BFF"
    status: str = "active"  # active | trial | candidate | retired
    quality_score: float = 0.0
    consecutive_failures: int = 0
    consecutive_no_update_days: int = 0
    last_no_update_date: str | None = None
    last_checked_at: str | None = None
    last_success_at: str | None = None
    last_item_at: str | None = None
    last_seen_guid: str = ""
    trial_runs: int = 0
    total_runs: int = 0
    total_items: int = 0
    quality_history: list[float] = field(default_factory=list)
    retired_reason: str = ""
    retired_at: str | None = None
    discovered_from: str = "seed"
    probe_failures: int = 0
    last_probed_at: str | None = None
    notes: str = ""

    def public_dict(self) -> dict[str, Any]:
        return {
            "id": self.id,
            "name": self.name,
            "site_url": self.site_url,
            "feed_url": self.feed_url,
            "language": self.language,
            "trust": round(self.trust, 2),
            "accent": self.accent,
            "status": self.status,
            "quality_score": round(self.quality_score, 3),
        }

    def state_dict(self) -> dict[str, Any]:
        data = asdict(self)
        data["quality_history"] = [round(v, 3) for v in self.quality_history[-14:]]
        return data