"""Text normalisation, bilingual title similarity and lightweight summaries."""

from __future__ import annotations

import html
import re
import unicodedata
from difflib import SequenceMatcher

_TAG_RE = re.compile(r"<[^>]+>")
_SCRIPT_RE = re.compile(r"<(script|style|noscript)\b[^>]*>.*?</\1>", re.I | re.S)
_BLOCK_RE = re.compile(r"</?(p|div|br|li|ul|ol|h[1-6]|figure|figcaption|blockquote)\b[^>]*>", re.I)
_SPACE_RE = re.compile(r"\s+")
_CJK_RE = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")
_WORD_RE = re.compile(r"[a-z0-9]+(?:[-'][a-z0-9]+)*|[\u3400-\u4dbf\u4e00-\u9fff]+")

_BOILERPLATE_RE = re.compile(
    r"(the post .{0,180}? appeared first on .{0,80}\.?|"
    r"read more\.?|continue reading\.?|"
    r"subscribe to our newsletter\.?|"
    r"sign up for .{0,80}?newsletter\.?)",
    re.I,
)

_STOPWORDS = {
    "a", "an", "and", "are", "as", "at", "be", "been", "but", "by", "for",
    "from", "has", "have", "how", "in", "into", "is", "it", "its", "new",
    "of", "on", "or", "that", "the", "their", "this", "to", "was", "were",
    "what", "when", "where", "which", "who", "why", "will", "with", "you",
    "your", "after", "before", "over", "under", "about", "more", "than",
    "can", "could", "would", "should", "not", "now", "just", "amid",
}
_CJK_STOP = {"的", "了", "和", "与", "及", "在", "是", "将", "对", "为", "中", "上", "下", "等", "这", "那", "一个", "一款", "我们", "他们", "它们"}

_CATEGORY_RULES: list[tuple[str, str, tuple[str, ...]]] = [
    ("open_source", "Open Source", (
        "open-source", "open source", "open-weight", "open weights", "开源",
        "hugging face", "huggingface", "github", "apache 2", "mit license",
    )),
    ("policy", "Policy & Society", (
        "regulation", "regulator", "lawsuit", "court", "congress", "senate", "ban",
        "policy", "copyright", "privacy", "safety", "安全", "监管", "法案", "诉讼", "版权",
        "治理", "伦理",
    )),
    ("chips", "Chips & Compute", (
        "nvidia", "amd", "gpu", "tpu", "chip", "semiconductor", "data center",
        "data centre", "inference cost", "算力", "芯片", "显卡", "数据中心", "英伟达",
    )),
    ("robotics", "Robotics", (
        "robot", "robotic", "humanoid", "embodied", "人形机器人", "具身智能", "机器人",
    )),
    ("models", "Models & Research", (
        "model", "benchmark", "paper", "research", "architecture", "reasoning",
        "training", "dataset", "tokenizer", "agent", "gemini", "gpt", "claude",
        "llama", "qwen", "deepseek", "mistral", "inference", "大模型", "模型",
        "推理", "基准", "论文", "训练", "智能体", "多模态",
    )),
    ("product", "Products & Tools", (
        "launch", "launches", "releases", "introducing", "update", "app", "feature",
        "api", "tool", "platform", "发布", "上线", "推出", "更新", "工具", "产品", "功能",
    )),
]
_CAPTION_RE = re.compile(
    r"^(image|photo|credit|illustration|graphic|banner|animated\b.{0,80}\bbanner|"
    r"abstract 3d\b|gemini\b.{0,40}\blogo|\w[\w .'-]{0,40}\blogo on\b|"
    r".{0,70}\bat the\b.{0,60}\b(banquet|summit|conference|keynote|stage|event)\.?$)",
    re.I,
)
_AI_SIGNAL_RE = re.compile(
    r"(?i)(?<![a-z])(ai|a\.i\.|artificial intelligence|machine learning|deep learning|"
    r"neural|llm|large language|foundation model|generative|chatbot|agents?|agentic|"
    r"copilot|chatgpt|openai|anthropic|claude|gemini|deepmind|gpt[\w.-]*|llama|qwen|"
    r"deepseek|mistral|grok|hugging ?face|robot\w*|humanoid|autonomous|self-driving|"
    r"inference|benchmark\w*|gpu|tpu|nvidia|data cent(?:er|re)|prompt\w*|"
    r"人工智能|大模型|模型|算法|算力|智能体|机器学习|深度学习|神经网络|具身|机器人|"
    r"自动驾驶|生成式|大语言|提示词|芯片|数据中心|通义|文心|豆包|智谱|月之暗面|基模|编程)"
)
_CLICKBAIT_RE = re.compile(
    r"(\byou won'?t believe\b|\bshocking\b|\bthis one trick\b|\bwhat happened next\b|"
    r"震惊|惊呆|炸裂|全网首发|速看)",
    re.I,
)


def strip_html(raw: str | None) -> str:
    if not raw:
        return ""
    text = html.unescape(str(raw))
    text = _SCRIPT_RE.sub(" ", text)
    text = _BLOCK_RE.sub(" ", text)
    text = _TAG_RE.sub(" ", text)
    text = html.unescape(text)
    text = text.replace("\u00a0", " ").replace("\u200b", "")
    text = _BOILERPLATE_RE.sub(" ", text)
    return _SPACE_RE.sub(" ", text).strip(" -–—|·•")


def normalize_title(title: str) -> str:
    text = strip_html(title).lower()
    text = unicodedata.normalize("NFKC", text)
    text = re.sub(r"[\"'“”‘’`]", "", text)
    text = re.sub(r"[^0-9a-z\u3400-\u4dbf\u4e00-\u9fff]+", " ", text)
    return _SPACE_RE.sub(" ", text).strip()


def _content_tokens(normalized: str) -> set[str]:
    tokens: set[str] = set()
    for part in _WORD_RE.findall(normalized):
        if _CJK_RE.search(part):
            # CJK has no whitespace: character bigrams capture wording overlap
            # without pretending words exist where there are none.
            if len(part) == 1:
                if part not in _CJK_STOP:
                    tokens.add(part)
            else:
                tokens.update(
                    part[i:i + 2]
                    for i in range(len(part) - 1)
                    if part[i:i + 2] not in _CJK_STOP
                )
        elif len(part) > 2 and part not in _STOPWORDS:
            tokens.add(part)
        elif part.isdigit() and len(part) >= 2:
            tokens.add(part)
    return tokens


def _char_trigrams(normalized: str) -> set[str]:
    compact = normalized.replace(" ", "")
    if len(compact) < 3:
        return set(compact)
    return {compact[i:i + 3] for i in range(len(compact) - 2)}


def _jaccard(a: set[str], b: set[str]) -> float:
    if not a or not b:
        return 0.0
    return len(a & b) / len(a | b)


def _containment(a: set[str], b: set[str]) -> float:
    """Overlap relative to the shorter set, to catch a shortened headline."""
    if not a or not b:
        return 0.0
    return len(a & b) / min(len(a), len(b))


def title_similarity(a: str, b: str) -> float:
    """Return a 0..1 similarity score tuned for English and Chinese headlines.

    A mix of token Jaccard, overlap containment, character trigram Jaccard and
    sequence ratio: pure token overlap misses reordered headlines, while pure
    sequence ratio misses synonyms and different word order.
    """
    na, nb = normalize_title(a), normalize_title(b)
    if not na or not nb:
        return 0.0
    if na == nb:
        return 1.0

    ta, tb = _content_tokens(na), _content_tokens(nb)
    token_j = _jaccard(ta, tb)
    token_c = _containment(ta, tb)
    char_j = _jaccard(_char_trigrams(na), _char_trigrams(nb))
    seq = SequenceMatcher(None, na[:180], nb[:180]).ratio()

    score = 0.42 * token_j + 0.23 * token_c + 0.25 * char_j + 0.10 * seq

    # Numeric identifiers are strong signals for product/version launches:
    # "Claude Opus 5.6" and "Claude Opus 5.5" should not collapse together.
    nums_a = set(re.findall(r"\d+(?:\.\d+)?", a))
    nums_b = set(re.findall(r"\d+(?:\.\d+)?", b))
    if nums_a and nums_b and not (nums_a & nums_b):
        score *= 0.48
    return max(0.0, min(1.0, score))


def sentence_split(text: str) -> list[str]:
    """Split English and Chinese prose into sentences while keeping decimals.

    Handles closing quotes/brackets after terminal punctuation (``work." But``)
    and CJK punctuation that is not followed by whitespace.
    """
    text = text.strip()
    if not text:
        return []
    protected = re.sub(r"(\d)\.(\d)", r"\1<DOT>\2", text)
    closing = set('"\'”’)]）】」』')
    terminal_cjk = set("。！？")
    terminal_latin = set(".!?")
    out: list[str] = []
    start = 0
    i = 0
    n = len(protected)
    while i < n:
        ch = protected[i]
        if ch in terminal_cjk or ch in terminal_latin:
            j = i + 1
            while j < n and (protected[j] in terminal_cjk or protected[j] in terminal_latin):
                j += 1
            while j < n and protected[j] in closing:
                j += 1
            boundary_ok = ch in terminal_cjk or j >= n or protected[j].isspace()
            if boundary_ok:
                seg = protected[start:j].strip()
                if seg:
                    out.append(seg.replace("<DOT>", "."))
                start = j
            i = j
        else:
            i += 1
    tail = protected[start:].strip()
    if tail:
        out.append(tail.replace("<DOT>", "."))
    return [p for p in out if p]


def make_summary(text: str, title: str = "", max_chars: int = 190) -> str:
    """Extractive 1–2 sentence summary. No external API, never blocks the UI.

    Summaries prefer finishing a complete sentence over squeezing in the start
    of a second one: a reader should never see a dangling clause such as
    "But the biggest…" when the first sentence already stands on its own.
    """
    clean = strip_html(text)
    if not clean:
        return ""
    title_norm = normalize_title(title)
    sentences = sentence_split(clean)
    kept: list[str] = []
    for sentence in sentences:
        s = sentence.strip(" -–—|•·")
        if len(s) < 18:
            continue
        if _CAPTION_RE.search(s):
            continue
        # Drop a sentence that is just the headline repeated.
        ns = normalize_title(s)
        if title_norm and (ns == title_norm or (len(ns) > 24 and ns in title_norm)):
            continue
        if title_norm and len(ns) > 24 and title_norm in ns and len(ns) - len(title_norm) < 20:
            continue
        kept.append(s)
        if len(kept) == 2:
            break

    if not kept:
        return ""

    # Build the summary sentence by sentence. Whole sentences only, unless the
    # very first sentence alone exceeds the budget.
    out = ""
    for sentence in kept:
        candidate = sentence if not out else f"{out} {sentence}"
        if len(candidate) <= max_chars:
            out = candidate
            continue
        if out:
            break
        # A single long first sentence: cut at the last sentence boundary near
        # the limit, or fall back to a clean word-boundary ellipsis.
        cut = sentence[:max_chars].rstrip()
        boundary = -1
        for mark in ("。", "！", "？", ". ", "! ", "? "):
            boundary = max(boundary, cut.rfind(mark))
            if mark in "。！？":
                pass
        if boundary >= int(max_chars * 0.55):
            out = cut[: boundary + 1].strip()
        else:
            space = cut.rfind(" ")
            if space >= int(max_chars * 0.72) and not _CJK_RE.search(cut[-5:]):
                cut = cut[:space]
            out = cut.rstrip(" ,;:，；：") + "…"
        break
    return out


_GENERIC_TAGS = {
    "ai", "a.i.", "artificial intelligence", "ai news", "news", "tech", "technology",
    "innovation", "business", "research", "applications", "ai in practice",
    "ai shorts", "editors pick", "editor's pick", "policy", "ai infrastructure",
    "generative ai", "machine learning", "deep learning", "llm", "大模型", "人工智能",
    "资讯", "新闻", "首页轮播", "编辑精选", "深度", "业界", "观察", "热点", "推荐",
}
_GENERIC_TAG_RE = re.compile(r"^(?:advanced\s*)?\(?\d+\)?$|^\w[\w .'-]{0,24}\(\d+\)$", re.I)


def clean_tags(tags: list[str]) -> list[str]:
    """Strip feed categories that carry no retrieval value (AI, News, 首页轮播)."""
    out: list[str] = []
    seen: set[str] = set()
    for raw in tags or []:
        tag = _SPACE_RE.sub(" ", strip_html(str(raw))).strip(" #·-|")
        if not (2 <= len(tag) <= 28):
            continue
        lowered = tag.lower()
        if lowered in _GENERIC_TAGS or _GENERIC_TAG_RE.match(tag):
            continue
        if lowered in seen:
            continue
        seen.add(lowered)
        out.append(tag)
    return out


def looks_like_ai_news(title: str, summary: str = "", tags: list[str] | None = None) -> bool:
    """Reject general-tech items that slip in through broad feeds (e.g. EV news)."""
    haystack = f"{title} {summary} {' '.join(tags or [])}"
    return bool(_AI_SIGNAL_RE.search(haystack))


def classify_category(title: str, summary: str = "") -> tuple[str, str]:
    haystack = f"{title} {summary}".lower()
    for key, label, needles in _CATEGORY_RULES:
        if any(n in haystack for n in needles):
            return key, label
    return "industry", "Industry"


def item_quality(
    *,
    title: str,
    url: str,
    summary: str,
    image_url: str,
    published: bool,
    trust: float,
) -> float:
    """Heuristic 0..1 quality score. Deliberately explainable and deterministic."""
    score = 0.0
    title_len = len(title.strip())
    if 12 <= title_len <= 160:
        score += 0.26
    elif title_len >= 8:
        score += 0.12
    if url.startswith(("http://", "https://")):
        score += 0.14
    if len(summary.strip()) >= 40:
        score += 0.20
    elif len(summary.strip()) >= 15:
        score += 0.10
    if published:
        score += 0.14
    if image_url.startswith(("http://", "https://")):
        score += 0.08
    score += 0.18 * max(0.0, min(1.0, trust))
    if _CLICKBAIT_RE.search(title):
        score -= 0.18
    return max(0.0, min(1.0, round(score, 3)))


def edit_distance(a: str, b: str) -> int:
    """Small Levenshtein helper used by the dedupe tests and diagnostics."""
    if len(a) < len(b):
        a, b = b, a
    previous = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        current = [i]
        for j, cb in enumerate(b, 1):
            current.append(min(current[-1] + 1, previous[j] + 1, previous[j - 1] + (ca != cb)))
        previous = current
    return previous[-1]

_ACTION_CANON = [
    (re.compile(r"\b(launch(?:es|ed|ing)?|debut(?:s|ed)?|introduc(?:e|es|ed|ing)|releas(?:e|es|ed|ing)|unveil(?:s|ed|ing)?|announc(?:e|es|ed|ing)|roll(?:s|ing)? out)\b|发布|推出|上线|亮相|连发", re.I), " launch "),
    (re.compile(r"\b(solv(?:e|es|ed|ing)|crack(?:s|ed)?|tackl(?:e|es|ed|ing)|help(?:s|ed|ing)?|mak(?:e|es|ing)|made progress|progress)\b|解决|攻克|破解|突破", re.I), " solve "),
    (re.compile(r"\b(says?|said|claims?|claimed|reportedly|report(?:s|ed)?)\b|称|报道|消息", re.I), " claim "),
]
_ORG_WORDS = (
    "openai", "anthropic", "google", "deepmind", "microsoft", "meta", "apple",
    "nvidia", "amazon", "aws", "hugging face", "huggingface", "techcrunch",
    "berkeley", "mit", "ibm", "xai", "spacex", "tesla", "bytedance", "字节",
    "阿里", "alibaba", "腾讯", "tencent", "百度", "baidu", "华为", "huawei",
    "月之暗面", "moonshot", "智谱", "zhipu", "minimax", "阶跃", "商汤",
)
_PRODUCT_WORDS = (
    "chatgpt", "gpt", "claude", "gemini", "llama", "qwen", "deepseek", "mistral",
    "grok", "sora", "veo", "gemma", "phi", "opus", "sonnet", "haiku", "bedrock",
    "agentcore", "voyager", "dflash", "intellect", "lfm", "cursor", "copilot",
    "android", "chips", "chip", "gpu", "tpu", "robotaxi", "robot", "agents",
    "agent", "model", "models", "benchmark", "reasoning", "open-source", "open weights",
    "开源", "模型", "大模型", "基模", "智能体", "机器人", "芯片", "算力", "推理",
)
_TOPIC_MAP = {
    "mathematics": "math", "mathematics": "math", "math": "math", "prize": "math",
    "theorem": "math", "数学": "math",
    "security": "security", "cybersecurity": "security", "安全": "security",
    "chip": "chips", "chips": "chips", "gpu": "chips", "export": "chips", "芯片": "chips",
    "research": "research", "paper": "research", "preprint": "research", "study": "research", "研究": "research", "论文": "research",
    "robot": "robotics", "robots": "robotics", "robotaxi": "robotics", "humanoid": "robotics", "机器人": "robotics", "具身": "robotics",
    "coding": "code", "code": "code", "programming": "code", "developer": "code", "编程": "code", "代码": "code",
    "funding": "money", "valuation": "money", "deal": "money", "billion": "money", "million": "money", "融资": "money", "收购": "money",
}


def event_signature(title: str, summary: str = "") -> set[str]:
    """Compact event fingerprint from headline + lead summary.

    Maps release/solve synonyms to a single action verb, preserves product
    tokens and dotted versions, and adds coarse topic buckets. This is what
    lets "Anthropic debuts Claude 5.6", "Introducing Claude 5.6 on AWS" and
    "Claude 5.6连发两弹" collapse even when their word overlap is low.
    """
    raw = f"{title} {summary[:320]}".lower()
    raw = unicodedata.normalize("NFKC", raw)
    # Drop boilerplate section labels before extraction.
    raw = re.sub(r"\b(the verge|ars technica|techcrunch|mit technology review)\b", " ", raw)

    sig: set[str] = set()
    for pattern, placeholder in _ACTION_CANON:
        if pattern.search(raw):
            sig.add(placeholder.strip())
            raw = pattern.sub(" ", raw)

    for org in _ORG_WORDS:
        if re.search(rf"(?<![a-z0-9]){re.escape(org)}(?![a-z0-9])", raw) or (re.search(r"[\u4e00-\u9fff]", org) and org in raw):
            sig.add(f"org:{org}")

    for product in _PRODUCT_WORDS:
        if re.search(rf"(?<![a-z0-9]){re.escape(product)}(?![a-z0-9])", raw) or (re.search(r"[\u4e00-\u9fff]", product) and product in raw):
            canonical = "model" if product in ("models", "开源", "模型", "大模型", "基模") else product
            if product in ("机器人", "具身"):
                canonical = "robotics"
            sig.add(f"prod:{canonical}")

    # Versions written as 5.6, or glued to a product name like GPT-5 / Claude 4.
    for version in re.findall(r"(?<![a-z0-9])\d+\.\d+(?:\.\d+)?(?![a-z0-9])", raw):
        sig.add(f"ver:{version}")
    for m in re.finditer(r"\b(gpt|gemini|claude|llama|qwen|deepseek|grok|phi|gemma)[-\s]?(\d+(?:\.\d+)?)\b", raw):
        sig.add(f"ver:{m.group(1)}-{m.group(2)}")

    # Remaining distinctive title tokens (not from the noisy summary tail).
    title_norm = normalize_title(title)
    for token in _content_tokens(title_norm):
        if len(token) >= 3 and not token.isdigit():
            sig.add(token)
    for word, bucket in _TOPIC_MAP.items():
        if word in raw:
            sig.add(f"topic:{bucket}")
    return sig


def event_similarity(a_title: str, a_summary: str, b_title: str, b_summary: str) -> float:
    """Similarity of two news events, tolerant of wording but strict on versions."""
    sig_a = event_signature(a_title, a_summary)
    sig_b = event_signature(b_title, b_summary)
    if not sig_a or not sig_b:
        return 0.0
    ver_a = {x for x in sig_a if x.startswith("ver:")}
    ver_b = {x for x in sig_b if x.startswith("ver:")}
    if ver_a and ver_b and not (ver_a & ver_b):
        # Explicit conflicting versions mean two different launches.
        return 0.0
    nums_a = set(re.findall(r"(?<![a-z0-9])\d+(?:\.\d+)?(?![a-z0-9])", a_title.lower()))
    nums_b = set(re.findall(r"(?<![a-z0-9])\d+(?:\.\d+)?(?![a-z0-9])", b_title.lower()))
    if nums_a and nums_b and not (nums_a & nums_b):
        # Different numbered editions / labs / top-N lists are different events.
        return 0.0
    shared = sig_a & sig_b
    if len(shared) < 2:
        return 0.0
    jac = len(shared) / len(sig_a | sig_b)
    con = len(shared) / min(len(sig_a), len(sig_b))
    # Require a shared organisation/product/version anchor, not just generic words.
    anchors = [x for x in shared if x.startswith(("org:", "prod:", "ver:"))]
    if not anchors:
        return 0.0
    # Two how-to posts about the same cloud platform are not one event. Event
    # matching requires a shared action verb (launch / solve / claim) unless
    # the raw headlines are already close.
    if not (shared & {"launch", "solve", "claim"}):
        if title_similarity(a_title, b_title) < 0.45:
            return 0.0
    anchor_bonus = 0.10 if len(anchors) >= 2 else 0.04
    return round(min(1.0, 0.35 * jac + 0.55 * con + anchor_bonus), 4)
