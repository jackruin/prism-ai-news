"""Offline unit tests for the Prism data pipeline (stdlib unittest only)."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "pipeline"))

import aggregate  # noqa: E402
from prism_news import config  # noqa: E402
from prism_news.dedupe import canonical_url, dedupe_items  # noqa: E402
from prism_news.fetch import parse_feed  # noqa: E402
from prism_news.models import FeedItem, SourceRecord, SourceResult  # noqa: E402
from prism_news.registry import SourceRegistry  # noqa: E402
from prism_news.translate import Translator, has_cjk, localize_payload  # noqa: E402
from prism_news.text import (  # noqa: E402
    clean_tags,
    event_similarity,
    looks_like_ai_news,
    make_summary,
    title_similarity,
)

FIXTURES = Path(__file__).parent / "fixtures"
NOW = datetime(2026, 12, 22, 4, 0, tzinfo=timezone.utc)


def source(sid: str, name: str, *, trust: float = 0.9, status: str = "active") -> SourceRecord:
    return SourceRecord(
        id=sid,
        name=name,
        feed_url=f"https://example.com/{sid}/feed.xml",
        site_url=f"https://example.com/{sid}",
        trust=trust,
        status=status,
    )


def item(title: str, hours_ago: float = 1, *, url: str | None = None, summary: str = "", guid: str | None = None) -> FeedItem:
    slug = abs(hash(title)) % 10**9
    return FeedItem(
        title=title,
        url=url or f"https://example.com/{slug}",
        published_at=NOW - timedelta(hours=hours_ago),
        summary=summary or f"{title}. This is a sufficiently detailed summary about AI models and research.",
        guid=guid or f"g-{slug}",
    )


class FeedParsingTests(unittest.TestCase):
    def test_rss_parsing_extracts_link_author_image_summary(self) -> None:
        raw = (FIXTURES / "rss.xml").read_bytes()
        items = parse_feed(raw, now=NOW)
        self.assertEqual(len(items), 2)
        first = items[0]
        self.assertEqual(first.title, "Anthropic launches Claude Opus 5.6 and Sonnet 5.6 with better computer use")
        self.assertEqual(first.url, "https://example.com/news/claude-5-6?utm_source=rss")
        self.assertEqual(first.author, "Fixture Author")
        self.assertEqual(first.image_url, "https://example.com/images/claude.png")
        self.assertIn("same prices", first.summary)
        self.assertEqual(first.tags, ["Models"])
        self.assertEqual(first.published_at, datetime(2026, 12, 21, 21, 6, 47, tzinfo=timezone.utc))

    def test_atom_parsing_uses_alternate_link_and_enclosure(self) -> None:
        raw = (FIXTURES / "atom.xml").read_bytes()
        items = parse_feed(raw, now=NOW)
        self.assertEqual(len(items), 2)
        first = items[0]
        self.assertEqual(first.url, "https://example.org/aws/claude-5-6")
        self.assertEqual(first.image_url, "https://example.org/images/aws-claude.png")
        self.assertEqual(first.author, "AWS News")
        self.assertIn("Amazon Bedrock", first.summary)
        self.assertEqual(first.published_at, datetime(2026, 12, 21, 19, 58, tzinfo=timezone.utc))

    def test_unusual_default_namespace_feed(self) -> None:
        raw = b"""<?xml version="1.0"?><rss version="2.0"><channel><item>
        <title>AI &amp; society weekly</title><link>https://example.com/a</link>
        <pubDate>Mon, 21 Dec 2026 10:00:00 +0000</pubDate>
        <description>Artificial intelligence policy news and analysis for researchers and builders.</description>
        </item></channel></rss>"""
        items = parse_feed(raw, now=NOW)
        self.assertEqual(items[0].title, "AI & society weekly")


class TextTests(unittest.TestCase):
    def test_title_similarity_reordered_headline(self) -> None:
        a = "OpenAI launches GPT-6.3 with faster reasoning for developers"
        b = "OpenAI launches faster reasoning in GPT-6.3 for developers"
        c = "Nvidia unveils a new data center GPU for training"
        self.assertGreater(title_similarity(a, b), 0.7)
        self.assertLess(title_similarity(a, c), 0.2)

    def test_conflicting_versions_never_match(self) -> None:
        a = "Anthropic launches Claude Opus 5.6 for coding"
        b = "Anthropic launches Claude Opus 5.5 for coding"
        self.assertLess(event_similarity(a, "", b, ""), 0.3)
        self.assertLess(title_similarity(a, b), config.DEDUPE_TITLE_THRESHOLD)

    def test_event_similarity_bridges_english_and_chinese(self) -> None:
        en = "Anthropic debuts new models with controversial restrictions on AI research"
        en_sum = "On Monday, Anthropic introduced two new models - Claude Opus 5.6 and Claude Sonnet 5.6 - for coding."
        zh = "Claude 5.6连发两弹！编程双超GPT-6.3 Astra，重夺基模王座"
        self.assertGreaterEqual(event_similarity(en, en_sum, zh, ""), 0.42)

    def test_platform_howtos_are_not_merged(self) -> None:
        a = ("Calibrate LLM judges with human experts using dataset generation in "
             "Amazon Bedrock AgentCore evaluation")
        b = "Legacy ETL migration with SnapLogic and Amazon Bedrock AgentCore"
        sa = "An LLM-as-a-judge uses a large language model to review responses. Build an evaluation workflow on AWS."
        sb = "Migrate legacy ETL jobs with SnapLogic and Amazon Bedrock AgentCore. Connect data sources and validate outputs."
        self.assertLess(event_similarity(a, sa, b, sb), 0.42)

    def test_summary_skips_image_caption_and_is_bounded(self) -> None:
        text = (
            "OpenAI CEO Sam Altman at the G20 leaders' banquet. "
            "OpenAI researchers say the new model solved a long-standing mathematics problem. "
            "The work will be submitted to a journal next month."
        )
        out = make_summary(text, title="OpenAI solves a math problem", max_chars=150)
        self.assertTrue(out.startswith("OpenAI researchers"))
        self.assertLessEqual(len(out), 151)

    def test_ai_relevance_filter_rejects_ev_battery_story(self) -> None:
        self.assertFalse(looks_like_ai_news("魏牌混合固液超充电池上车，26.98万元起！自燃报废赔新车", ""))
        self.assertTrue(looks_like_ai_news("报告：万亿市场实际收入38亿，具身智能的泡沫挤到哪一步了？", ""))
        self.assertTrue(looks_like_ai_news("Anthropic launches Claude Opus 5.6", ""))


class DedupeTests(unittest.TestCase):
    def test_canonical_url_strips_tracking(self) -> None:
        a = canonical_url("https://www.Example.com/post/?utm_source=x&id=3&fbclid=z#top")
        b = canonical_url("https://example.com/post?id=3")
        self.assertEqual(a, b)

    def test_exact_url_and_title_duplicates_collapse(self) -> None:
        s1, s2, s3 = source("a", "Alpha"), source("b", "Beta"), source("c", "Gamma")
        entries = [
            (item("OpenAI launches GPT-6.3 with faster reasoning", url="https://x.com/post?utm_source=a"), s1),
            (item("OpenAI launches GPT-6.3 with faster reasoning", url="https://x.com/post"), s2),
            (item("Totally different OpenAI safety story about model evaluations", url="https://y.com/other"), s3),
        ]
        articles, stats = dedupe_items(entries, now=NOW)
        self.assertEqual(len(articles), 2)
        self.assertEqual(stats["url_duplicates_removed"] + stats["title_duplicates_removed"], 1)

    def test_cross_language_event_cluster_keeps_one_article(self) -> None:
        names = [
            source("verge", "The Verge", trust=0.91),
            source("decoder", "The Decoder", trust=0.86),
            source("aws", "AWS ML", trust=0.86),
            source("tc", "TechCrunch", trust=0.87),
            source("qbitai", "量子位", trust=0.88),
        ]
        s1, s2, s3, s4, s5 = names
        entries = [
            (item("Anthropic debuts new models with controversial restrictions on AI research",
                  summary="Anthropic introduced Claude Opus 5.6 and Claude Sonnet 5.6 for everyday coding and professional work."), s1),
            (item("Anthropic launches Claude Opus 5.6 and Sonnet 5.6 with improved computer use and spatial reasoning",
                  summary="Anthropic is rolling out Claude Opus 5.6 and Sonnet 5.6 at the same per-token prices.", hours_ago=2), s2),
            (item("Introducing Claude Opus 5.6 and Claude Sonnet 5.6 on AWS",
                  summary="Today we are announcing Claude Opus 5.6 and Claude Sonnet 5.6 on Amazon Bedrock.", hours_ago=3), s3),
            (item("Anthropic releases new Sonnet and Opus models with enhanced 3D skills",
                  summary="Pricing will remain the same for both models.", hours_ago=4), s4),
            (item("Claude 5.6连发两弹！编程双超GPT-6.3 Astra，重夺基模王座",
                  url="https://qbitai.com/518000.html", summary="", hours_ago=0.5), s5),
        ]
        articles, stats = dedupe_items(entries, now=NOW)
        self.assertEqual(len(articles), 1, articles)
        self.assertEqual(articles[0]["coverage_count"], 5)
        self.assertEqual(len(articles[0]["related_sources"]), 4)
        self.assertEqual(stats["title_duplicates_removed"], 4)


class RegistryTests(unittest.TestCase):
    def _fresh(self, sid: str, suffix: str = "1") -> SourceResult:
        return SourceResult(
            source_id=sid,
            ok=True,
            quality=0.8,
            items=[item(f"AI model news number {suffix}", hours_ago=1, guid=f"{sid}-{suffix}")],
        )

    def test_idle_source_retires_after_n_days(self) -> None:
        reg = SourceRegistry([{"id": "stale", "name": "Stale", "feed_url": "https://example.com/feed"}])
        rec = reg.get("stale")
        assert rec is not None
        stale_item = item("Old AI model news", hours_ago=24 * 12)
        for day in range(config.MAX_IDLE_DAYS):
            res = SourceResult(source_id="stale", ok=True, items=[stale_item], quality=0.8)
            reg.record_result(rec, res, NOW + timedelta(days=day))
        self.assertEqual(rec.status, "retired")
        self.assertIn("no_fresh_update", rec.retired_reason)

    def test_repeated_failures_retire_source(self) -> None:
        reg = SourceRegistry([{"id": "flaky", "name": "Flaky", "feed_url": "https://example.com/feed"}])
        rec = reg.get("flaky")
        assert rec is not None
        for i in range(config.MAX_CONSECUTIVE_FAILURES):
            reg.record_result(rec, SourceResult(source_id="flaky", ok=False, error="503"), NOW + timedelta(hours=i))
        self.assertEqual(rec.status, "retired")
        self.assertEqual(rec.retired_reason, "consecutive_fetch_failures")

    def test_trial_source_promotes_after_three_clean_runs(self) -> None:
        reg = SourceRegistry(
            [],
            [{"id": "newbie", "name": "Newbie", "feed_url": "https://example.com/feed", "trust": 0.9}],
        )
        rec = reg.get("newbie")
        assert rec is not None
        promoted = reg.promote_candidates(lambda _: self._fresh("newbie"), now=NOW)
        self.assertEqual(len(promoted), 1)
        self.assertEqual(rec.status, "trial")
        reg.record_result(rec, self._fresh("newbie", "2"), NOW + timedelta(days=1))
        self.assertEqual(rec.status, "trial")
        reg.record_result(rec, self._fresh("newbie", "3"), NOW + timedelta(days=2))
        self.assertEqual(rec.status, "active")

    def test_low_quality_active_source_retires_on_rolling_score(self) -> None:
        reg = SourceRegistry([{"id": "lowq", "name": "LowQ", "feed_url": "https://example.com/feed"}])
        rec = reg.get("lowq")
        assert rec is not None
        for i in range(3):
            res = SourceResult(source_id="lowq", ok=True, quality=0.2, items=[item(f"AI report {i}", guid=str(i))])
            reg.record_result(rec, res, NOW + timedelta(hours=i))
        self.assertEqual(rec.status, "retired")
        self.assertEqual(rec.retired_reason, "rolling_quality_below_threshold")

    def test_discovered_candidates_are_deduplicated(self) -> None:
        reg = SourceRegistry([{"id": "seed", "name": "Seed", "feed_url": "https://example.com/feed.xml"}])
        added = reg.add_discovered([
            {"title": "Lab Blog", "feed_url": "https://lab.ai/rss.xml", "discovered_from": "https://lab.ai/"},
            {"title": "Lab Blog duplicate", "feed_url": "https://www.lab.ai/rss.xml/", "discovered_from": "https://lab.ai/"},
            {"title": "Seed duplicate", "feed_url": "https://example.com/feed.xml", "discovered_from": "x"},
        ])
        self.assertEqual(len(added), 1)
        self.assertEqual(added[0].status, "candidate")


class EndToEndTests(unittest.TestCase):
    def _sources(self) -> list[dict]:
        return [
            {"id": f"s{i}", "name": f"Source {i}", "feed_url": f"https://s{i}.example/feed", "trust": 0.9}
            for i in range(1, 7)
        ]

    def test_pipeline_publishes_deduped_edition_and_state(self) -> None:
        def fake_fetch(rec: SourceRecord) -> SourceResult:
            idx = int(rec.id[1:])
            items = [
                item(f"AI model release from lab {idx}: version {idx}.0 improves reasoning",
                     url=f"https://s{idx}.example/a", hours_ago=idx, guid=f"{rec.id}-a"),
                item(f"OpenAI launches GPT-9 with faster reasoning for developers",
                     url=f"https://s{idx}.example/gpt9", hours_ago=idx + 1, guid=f"{rec.id}-b"),
                item(f"Lab {idx} releases an AI robotics benchmark for warehouse picking",
                     url=f"https://s{idx}.example/c", hours_ago=idx + 2, guid=f"{rec.id}-c"),
            ]
            return SourceResult(source_id=rec.id, ok=True, items=items, quality=0.82)

        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            (tmp / "sources.json").write_text(json.dumps(self._sources()), "utf-8")
            (tmp / "candidates.json").write_text("[]", "utf-8")
            payload = aggregate.run(
                now=NOW,
                sources_path=tmp / "sources.json",
                candidates_path=tmp / "candidates.json",
                state_path=tmp / "state.json",
                output_path=tmp / "news.json",
                fetch_fn=fake_fetch,
                discover_fn=None,
                max_articles=30,
            )
            written = json.loads((tmp / "news.json").read_text("utf-8"))
            self.assertEqual(written["count"], payload["count"])
            # 6 GPT-9 duplicates collapse into one; 12 unique lab items remain.
            self.assertEqual(written["count"], 13)
            self.assertEqual(written["stats"]["title_duplicates_removed"], 5)
            self.assertEqual(written["source_count"], 6)
            self.assertTrue((tmp / "state.json").exists())
            self.assertTrue(written["articles"][0]["url"].startswith("https://"))

    def test_low_output_blocks_publication_and_preserves_old_file(self) -> None:
        def fake_fetch(rec: SourceRecord) -> SourceResult:
            return SourceResult(source_id=rec.id, ok=True, quality=0.8, items=[item(f"AI story {rec.id}")])

        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            (tmp / "sources.json").write_text(json.dumps(self._sources()[:2]), "utf-8")
            (tmp / "candidates.json").write_text("[]", "utf-8")
            old = tmp / "news.json"
            old.write_text('{"old": true}', "utf-8")
            with self.assertRaises(aggregate.PipelineError):
                aggregate.run(
                    now=NOW,
                    sources_path=tmp / "sources.json",
                    candidates_path=tmp / "candidates.json",
                    state_path=tmp / "state.json",
                    output_path=old,
                    fetch_fn=fake_fetch,
                    discover_fn=None,
                )
            self.assertEqual(old.read_text("utf-8"), '{"old": true}')


    def test_summary_prefers_complete_sentences(self) -> None:
        first = (
            "Anthropic introduced Claude Opus 5.6 and Claude Sonnet 5.6 as smarter "
            "models for everyday coding and professional work."
        )
        second = "But the biggest question is how far the new restrictions will reach."
        out = make_summary(f"{first} {second} A third sentence follows.", title="Anthropic debuts new models", max_chars=150)
        self.assertTrue(out.endswith("."))
        self.assertNotIn("But the biggest", out)
        self.assertLessEqual(len(out), 150)

    def test_summary_splits_after_closing_quote(self) -> None:
        text = (
            'The company called it a "smarter model for everyday work." '
            "But the biggest change was announced days earlier: stricter research limits. "
            "More coverage is expected next week."
        )
        out = make_summary(text, title="A new model arrives", max_chars=120)
        self.assertEqual(out, 'The company called it a "smarter model for everyday work."')

    def test_clean_tags_removes_generic_feed_categories(self) -> None:
        tags = clean_tags([
            "AI", "资讯", "首页轮播", "Artificial Intelligence", "Advanced (300)",
            "Anthropic", "Claude", "claude", "OpenAI", "AI Shorts", "Editors Pick",
        ])
        self.assertEqual(tags, ["Anthropic", "Claude", "OpenAI"])



class LocalizationTests(unittest.TestCase):
    def test_localize_payload_uses_seed_and_translates_details(self) -> None:
        import json
        import tempfile
        from pathlib import Path
        from prism_news.text import normalize_title

        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp) / "translations.json"
            tpath.write_text(json.dumps({
                "version": 1,
                "articles": {
                    normalize_title("Anthropic debuts new models"): {
                        "title_zh": "Anthropic 发布新模型",
                        "summary_zh": "Anthropic 推出了两款新模型。",
                        "key_points_zh": ["新模型主打写代码。", "强调日常办公场景。"],
                    }
                },
                "sources": {"The Verge · AI": "美国科技媒体 The Verge · AI"},
                "strings": {},
                "terms": {},
            }, ensure_ascii=False), encoding="utf-8")
            payload = {
                "stats": {},
                "sources": [{"name": "The Verge · AI"}],
                "articles": [
                    {
                        "title": "Anthropic debuts new models",
                        "summary": "Anthropic launched two models.",
                        "content": "Anthropic launched two models. They focus on coding.",
                        "source_name": "The Verge · AI",
                        "also_covered_by": [{"source_name": "The Verge · AI", "url": "https://example.com"}],
                    },
                    {
                        "title": "国产大模型发布新版本",
                        "summary": "某公司今天发布了新一代大模型，主打推理能力。",
                        "content": "某公司今天发布了新一代大模型，主打推理能力。新版本已在官网开放试用，开发者可以直接调用。",
                        "source_name": "量子位",
                        "also_covered_by": [],
                    },
                ],
            }
            localize_payload(payload, tpath, allow_network=False)
            en, zh = payload["articles"]
            self.assertEqual(en["title_zh"], "Anthropic 发布新模型")
            self.assertEqual(en["summary_zh"], "Anthropic 推出了两款新模型。")
            self.assertEqual(en["source_name_zh"], "美国科技媒体 The Verge · AI")
            self.assertEqual(en["also_covered_by"][0]["source_name_zh"], "美国科技媒体 The Verge · AI")
            self.assertNotIn("content", en)
            self.assertTrue(has_cjk(zh["title_zh"]))
            self.assertTrue(zh["summary_zh"])
            self.assertGreaterEqual(len(zh["key_points_zh"]), 1)
            self.assertEqual(payload["stats"]["translated_articles"], 2)
            self.assertEqual(payload["sources"][0]["name_zh"], "美国科技媒体 The Verge · AI")


if __name__ == "__main__":
    unittest.main()
