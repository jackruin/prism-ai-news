"""Central configuration for the Prism AI News pipeline."""

from __future__ import annotations

from pathlib import Path

PIPELINE_DIR = Path(__file__).resolve().parent.parent
PROJECT_ROOT = PIPELINE_DIR.parent

SEED_SOURCES_PATH = PIPELINE_DIR / "sources.json"
CANDIDATES_PATH = PIPELINE_DIR / "candidates.json"
STATE_PATH = PIPELINE_DIR / "state.json"
DEFAULT_OUTPUT = PROJECT_ROOT / "assets" / "data" / "news.json"

# Source lifecycle: a source is retired after this many days without a fresh item,
# or after this many consecutive failed / empty fetch runs.
MAX_IDLE_DAYS = 5
MAX_CONSECUTIVE_FAILURES = 3
TRIAL_MAX_FAILURES = 2
TRIAL_RUNS = 3
MIN_SOURCE_QUALITY = 0.38
MIN_CANDIDATE_QUALITY = 0.46

# How many new feeds may enter trial per pipeline run.
MAX_PROMOTIONS_PER_RUN = 2
# Keep the graph broad, but bounded so runtime and review stay manageable.
MAX_ACTIVE_SOURCES = 14

# A feed item is considered "fresh enough" for the feed to count as alive.
FRESH_ITEM_HOURS = 72
# Dedupe compares articles published within this rolling window.
DEDUPE_WINDOW_HOURS = 96
# Weighted title similarity threshold, calibrated on bilingual AI headlines.
DEDUPE_TITLE_THRESHOLD = 0.64

HTTP_TIMEOUT_SECONDS = 18
HTTP_RETRIES = 2
MAX_ITEMS_PER_FEED = 40
MAX_ARTICLES = 36
MAX_ARTICLES_PER_SOURCE = 4
MIN_ARTICLES_FOR_PUBLISH = 10
MIN_SOURCES_FOR_PUBLISH = 6

USER_AGENT = (
    "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36 "
    "PrismAINewsBot/1.0 (+https://github.com/)"
)

# Pages scanned (best effort) for <link rel="alternate" type="application/rss+xml">.
# Discovery never blocks publishing: any failure is recorded and ignored.
DISCOVERY_PAGES = [
    "https://www.anthropic.com/news",
    "https://ai.meta.com/blog/",
    "https://www.microsoft.com/en-us/research/blog/",
    "https://stability.ai/news",
]