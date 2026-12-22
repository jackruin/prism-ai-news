# Prism · AI 信号

把喧嚣的 AI 新闻，折射成一束清晰的光。

Prism 是一个 **Android 端、纯本地、液态玻璃风格** 的中文 AI 新闻 App：Flutter 负责 UI，纯 Python 标准库数据管线每天抓取 RSS/Atom、清洗、去重、聚类同一事件，并生成 **中文标题、通俗摘要和三条核心要点**，产出静态 `assets/data/news.json`。无登录、无后端、无付费 AI API、无管理后台。

- GitHub 仓库：<https://github.com/jackruin/prism-ai-news>
- 自动更新数据源：<https://raw.githubusercontent.com/jackruin/prism-ai-news/main/assets/data/news.json>
- 每日自动更新：GitHub Actions（`.github/workflows/update-news.yml`，北京时间每天 07:15）

| 深色首页 | 滚动 Feed | 浅色首页 |
| --- | --- | --- |
| ![深色首页](docs/screenshots/home_dark.png) | ![滚动 Feed](docs/screenshots/feed_dark.png) | ![浅色首页](docs/screenshots/home_light.png) |

| 信源雷达 | 文章详情（中文核心概况） |
| --- | --- |
| ![信源雷达](docs/screenshots/sources_dark.png) | ![文章详情](docs/screenshots/detail_dark.png) |

> 截图由 `tool/golden_capture_test.dart` 在 Flutter 测试引擎中以 393×873 @3x 渲染。测试引擎没有 Impeller，因此信源页截图里的玻璃档位会显示“毛玻璃（MINIMAL）”；Android 真机/模拟器从 `GlassQuality.premium` 起步。

## 这一版更新了什么（v2）

1. **全中文阅读**
   - 所有英文新闻的标题、摘要、要点、来源名、分类与标签都提供中文版本。
   - 界面文案全部中文化（今日、搜索、收藏、信源，以及详情页的“核心概况”）。
   - 翻译策略：先查人工维护的 `pipeline/translations_zh.json` 种子/缓存；新文章由管线尝试免费翻译接口，并把结果写回缓存。品牌名（OpenAI、Anthropic、Google、The Verge 等）保留通行写法，方便对照原文。
2. **详情页“核心概况”**
   - 点开新闻不再只有“阅读原文”：顶部卡片先用一句大白话概括事件，再列出“重点看这几点”，每点尽量控制在通俗、短小的说明句。
   - 卡片明确标注“中文解读”，原文链接降为辅助入口（点击后在浏览器中打开原文）。
3. **滑动性能优化**
   - 背景极光由“32 秒循环动画”改为**静态绘制**，不再每帧强制全部液态玻璃重新采样背景（这是之前列表一卡一卡的主因）。
   - 关闭 `GlassScaffold` 顶部/底部额外的全宽边缘 `BackdropFilter`，减少滚动时叠加的模糊层；底部导航、搜索条与卡片自身的玻璃层次完整保留。
   - 玻璃插画增加 `RepaintBoundary`，列表预加载范围从 900 收窄到 640，减少离屏卡片构建。
   - 自适应降档改为**只降不升**（Premium → Standard → Minimal），避免运行中反复升降造成额外抖动；Minimal 依然是毛玻璃 + 悬浮层次，不会退化成平面 Material 卡片。
4. **自动更新上线**
   - App 内置默认远端地址：`https://raw.githubusercontent.com/jackruin/prism-ai-news/main/assets/data/news.json`。
   - 启动后会在后台自动拉取最新一期，也支持在“今日”页下拉手动刷新；拉取失败则继续使用本地缓存/内置快照，不会白屏。
   - 仓库配置了 GitHub Actions，每天北京时间 07:15 自动抓取、翻译、校验并提交新一期 `news.json`。

## 当前版本快照

最近一期（`2026-12-22T10:03:20+00:00`）：

- 抓取 218 条 → URL 去重 0 条 → 标题去重 8 条 → 主题过滤 38 条 → **发布 36 条，来自 11 个信源**
- 36 条全部具备中文标题与中文摘要，均有中文要点或可作为要点的摘要句
- 同一事件被多家报道时合并为一张卡片（头条展示“4 家来源合并报道”等徽章）
- 信源健康状态：14 个 active（本轮 12 个成功、2 个失败记录）、1 个 retired（机器之心旧 RSS 源失效）
- 候选源池 7 个待观察；自动发现、试用、连续失败/低质量淘汰机制持续运行

## 功能一览

- **今日**：玻璃 Masthead、横向分类 chips、头条 Hero 插画卡 + 新闻卡片流；下拉刷新拉取远端最新 edition。
- **中文核心概况**：卡片上显示中文标题、中文来源、时间、1—2 句通俗摘要；点进详情可看“核心概况”及编号要点列表。
- **搜索**：底部 `GlassTabBar.searchable` 展开为玻璃搜索条；中英文标题、摘要、来源、分类、标签都可搜。
- **收藏**：书签切换即时生效并持久化到 `SharedPreferences`，收藏页复用中文新闻卡片。
- **信源雷达**：展示活跃/淘汰信源、信任度、最近更新时间、自动淘汰与发现规则，以及当前玻璃渲染档位（极致玻璃 / 标准玻璃 / 毛玻璃）。
- **详情**：中文大标题、来源行、核心概况玻璃卡、标签、相关报道来源、底部“阅读原文”入口。
- **深/浅双主题**：默认深色，顶部切换按钮，选择会被记住。
- **触摸与动效**：`PressLens` 按压缩放/上移/径向高光，松手弹簧回弹；滚动后顶部折叠为玻璃 pill；底部搜索栏/导航 morph 展开。

## 技术栈与硬性约束落地

| 约束 | 实现 |
| --- | --- |
| UI 库 | `liquid_glass_widgets: ^1.32.0`（GitHub `sdegenaar/liquid_glass_widgets`），**未使用** `adaptive_liquid_glass` |
| Apple News 风格 | 参考 `example/lib/apple_news/apple_news_demo.dart` 的 `GlassScaffold` + `GlassTabBar.searchable` + 折叠 pill；新闻列表卡片换成 `GlassContainer` 玻璃卡 |
| SDK | `flutter >= 3.41.0`、`dart >= 3.5.0`（本机验证：Flutter 3.50.4 / Dart 3.14.4） |
| Android 默认档位 | `AdaptiveLiquidGlassLayer(quality: GlassQuality.premium, blendAmount: 18)` + `LiquidGlassWidgets.wrap(adaptiveQuality: true)` |
| 性能兜底 | `GlassAdaptiveScopeConfig(minQuality: minimal, maxQuality: premium, allowStepUp: false, warmupPremiumThresholdMs: 18, warmupStandardThresholdMs: 26, minimalOpacity: 0.68)`；帧时间超标时逐级降档且不回弹。**Minimal 仍通过 `_FrostedFallback`（毛玻璃 + 悬浮层次）渲染**，不会退化成平面卡片 |
| 数据缓存 | `assets/data/news.json` 随包 + `SharedPreferences` JSON 缓存（`prism.news.cache.v1`）；第一版不使用 SQLite |
| 远端数据源 | 默认 `https://raw.githubusercontent.com/jackruin/prism-ai-news/main/assets/data/news.json`，可用 `--dart-define=NEWS_URL=...` 覆盖 |

### 数据读取与刷新顺序

`lib/data/news_repository.dart`：

1. `loadInitial()`：比较内置 JSON 与本地缓存的 `generated_at`，取较新的一份，保证离线可用。
2. `refresh()`：启动后由 `main.dart` 在后台自动调用一次（也可下拉手动触发），向 `NEWS_URL` 发起 HTTPS GET（12 秒超时）；要求 `https`、返回条目 ≥ 5 条，成功才写入缓存并更新 UI，失败保留当前 edition 并弹出 toast 提示。
3. 默认地址已指向本次 GitHub 仓库的 raw 文件；因此无需额外构建参数，打开 App 会自动拿到每日新内容（也可下拉刷新）。若之后把仓库改名或迁移，重新构建时加 `--dart-define=NEWS_URL=https://.../news.json` 即可。

## 中文翻译管线

`pipeline/prism_news/translate.py` + `pipeline/translations_zh.json`：

- `translations_zh.json` 包含 `articles`（按归一化英文标题索引的人工种子/缓存：中文标题、中文摘要、最多 3 条通俗要点）、`sources`（来源中文名）、`terms`（标签中文名）、`strings`（界面/短文本缓存）。
- 本地化时优先命中种子；新文章默认尝试免费翻译接口（Google gtx → MyMemory，6 秒超时；实测 GitHub Actions 上 Google 返回 429，会自动跳过并直接用可用的 MyMemory）。为节省免费额度，新文章只联网翻译标题和摘要（两次请求），要点由中文摘要本地拆分；成功结果写回 `strings` 缓存，下次不重复请求。
- `--no-translate-network` 或单元测试中不联网，只查种子/缓存，避免测试不稳定。
- `verify_edition.py` 设有中文质量门：所有文章必须有中文标题 + 摘要；若覆盖率不达标会阻止覆盖上一期 `news.json`，宁可当天不更新也不发布看不懂的英文内容。
- 若当天新增文章翻译失败，可把标题加入 `pipeline/translations_zh.json` 的 `articles` 后重新运行（或手动在 GitHub Actions 重新触发）。

## 数据管线

`pipeline/` 全部使用 Python 3 标准库，无第三方依赖。

```
pipeline/
  aggregate.py            # CLI 入口：抓取 → 去重 → 过滤 → 聚类 → 选取 → 中文化 → 写出
  verify_edition.py       # 发布前校验（数量、信源、去重、中文覆盖、要点覆盖）
  sources.json            # 种子信源
  candidates.json         # 自动发现/试用中的候选源
  state.json              # 每个信源的健康状态、运行历史
  translations_zh.json    # 中文标题/摘要/要点种子与缓存
  prism_news/
    config.py             # 阈值集中配置
    models.py             # 数据模型
    text.py               # HTML 清洗、分句、规则摘要、标签清洗、相似度
    fetch.py              # RSS 2.0 / Atom / RDF 解析、重试、feed 自动发现
    dedupe.py             # URL 规范化、双语标题相似度、事件指纹聚类
    registry.py           # 信源生命周期状态机与候选发现
    translate.py          # 中文翻译、种子命中、缓存、熔断、要点提取
  tests/                  # 23 个离线单测 + XML/HTML fixtures
```

### 处理流程

1. **抓取**：并发抓取（18 秒超时、2 次重试），解析 RSS 2.0 / Atom / RDF，最多取每源 40 条。失败记录连续失败次数，不影响其它源。
2. **清洗**：剥离 HTML、压缩空白、解析相对链接与发布时间；过滤通用 feed category，只保留有信息量的标签。
3. **主题过滤**：`looks_like_ai_news()` 基于标题、摘要、标签判断是否与 AI 相关，过滤综合科技源里的非 AI 文章。
4. **去重**：
   - URL 规范化（去 `utm_*`、`ref`、尾斜杠等）。
   - 96 小时窗口内的双语标题相似度（词/字符 n-gram 加权重合），阈值 `0.64`。
   - 事件指纹聚类（关键词/实体集合 Jaccard，阈值 `0.42`）：同一事件被多家报道时合并为一张卡，保留首发来源并写入 `coverage_count` 与 `also_covered_by`。
5. **摘要与中文化**：纯规则抽取摘要，不调用付费 AI API；随后 `localize_payload()` 为每篇文章写入 `title_zh`、`summary_zh`、`key_points_zh`、`source_name_zh`，为来源写入 `name_zh`，为标签写入中文标签。中文文章直接复用原文，并尝试从正文提取要点。
6. **选取**：按新鲜度（72 小时内）、信源质量分、发布时间排序；单源上限 4 条、总上限 36 条，保证列表多元。
7. **发布**：原子写 JSON（临时文件 + `fsync` + `os.replace`）。若发布数量 < 10 条、< 6 个信源或中文化校验失败，默认 **阻止覆盖已有 `news.json`**（`--allow-low` 仅供开发）。
8. **信源自动维护**：
   - **淘汰**：连续 3 次抓取失败/为空，或 5 天没有 72 小时内的新文章，或质量分低于 `0.38`，移出 active 并写入 `state.json` 的退役记录。
   - **发现**：每次运行对固定发现页做 feed 自动发现（`<link rel="alternate" type="application/rss+xml">`），同时接收人工维护的候选列表，去重后进入候选池。
   - **试用/转正**：每轮最多 `2` 个候选进入 trial；连续 3 轮正常更新且质量分 ≥ `0.46` 转正，active 上限 `14`；trial 连续失败 2 次即淘汰。

### 手动运行

```bash
# 离线单测（23 个）
python3 -m unittest discover -s pipeline/tests -v

# 真实抓取并写入 assets/data/news.json（默认尝试联网翻译新文章）
python3 pipeline/aggregate.py --output assets/data/news.json --state pipeline/state.json

# 只读当前 edition 做校验
python3 pipeline/verify_edition.py assets/data/news.json
```

## 每日自动更新（GitHub Actions）

`.github/workflows/update-news.yml`：

- 触发：`cron: "15 23 * * *"`（UTC，即北京时间每天 07:15）+ 手动 `workflow_dispatch`
- 步骤：跑管线单测（23 项）→ `aggregate.py` 更新 `assets/data/news.json` / `pipeline/state.json` / `pipeline/candidates.json` / `pipeline/translations_zh.json` → `verify_edition.py` 校验 → 有变化则自动 commit & push
- 权限：`permissions: contents: write`；不需要任何 Secrets 或付费 API Key
- App 侧：安装包默认指向该仓库的 raw `news.json`；每次打开 App 会自动拉取新一期（也可下拉刷新），无需重新安装 APK

如某天管线产出不达标（信源不足、去重异常或中文覆盖不全），工作流会失败且**不会覆盖上一期内容**，App 继续展示上一期。可在 GitHub 仓库 Actions 页面点 “Run workflow” 手动触发。

## 项目结构

```
.
├── android/                     # Android 工程（applicationId com.prismnews.prism_ai_news）
├── assets/
│   ├── data/news.json           # 当前一期内容（App 内置快照 + 远端每日更新）
│   └── fonts/Manrope*.ttf       # UI 使用的 Manrope 字体及 OFL 许可
├── docs/screenshots/            # 深/浅色首页、滚动 Feed、信源雷达、详情页截图
├── lib/
│   ├── main.dart                # 初始化 Flutter、edge-to-edge、LiquidGlassWidgets、SharedPreferences
│   ├── app.dart                 # LiquidGlassWidgets.wrap + 自适应档位配置 + MaterialApp
│   ├── localization.dart        # 中文显示名/分类/标签/作者本地化工具
│   ├── models/news_article.dart # 模型及 title_zh/summary_zh/key_points_zh/display* getter
│   ├── data/news_repository.dart# bundled + 本地缓存 + 默认远端刷新
│   ├── state/app_state.dart     # 主题/收藏/分类/搜索/刷新/玻璃档位等状态
│   ├── theme/prism_theme.dart   # 深/浅色 palette、字体、渐变与格式化工具
│   ├── widgets/
│   │   ├── aurora_background.dart # 静态渐变极光背景（无逐帧动画）
│   │   ├── story_artwork.dart     # 按文章 id 确定性生成的棱镜/轨道插画（RepaintBoundary）
│   │   ├── press_lens.dart        # 触摸透镜缩放 + 高光 + 弹簧回弹
│   │   ├── news_card.dart         # GlassContainer 新闻卡 / Hero 头条卡 / 收藏按钮
│   │   ├── prism_chrome.dart      # 渐变三角 logo、圆形玻璃按钮、折叠 pill
│   │   └── badges.dart            # 来源标记、分类 pill、多源报道徽章、状态点
│   └── screens/                 # home_shell / today / article_detail / saved / search / sources
├── pipeline/                    # Python 数据管线与中文翻译（见上）
├── test/                        # 11 个 Flutter 测试（widget + 数据/状态）
├── tool/golden_capture_test.dart# 生成 docs/screenshots 的 393×873 截图脚本
├── .github/workflows/update-news.yml
└── pubspec.yaml
```

## 构建与运行

环境：Flutter ≥ 3.41.0、JDK 17、Android SDK（platform 36、build-tools 36.0.0）。

```bash
flutter pub get
flutter analyze --no-pub
flutter test                                      # 11 个测试
flutter run                                       # 连接 Android 真机/模拟器

# Release APK（默认已内置 GitHub raw NEWS_URL）
flutter build apk --release
# 可选：按 ABI 拆分，减小单包体积
flutter build apk --release --split-per-abi
```

产物位于 `build/app/outputs/flutter-apk/`。

> **签名说明**：`android/app/build.gradle.kts` 的 release 构建暂时沿用 Flutter 默认的 debug 签名，目的是第一版可以直接 `flutter run --release` / 侧载安装自用。如果要长期使用或分发，请按 Flutter 官方文档生成 keystore 并替换 `signingConfigs`；当前未上架 Google Play。

### Android 配置细节

- 应用名 `Prism`；applicationId / namespace `com.prismnews.prism_ai_news`
- Manifest 已声明 `INTERNET` 权限、`<queries>` 中 `https` 的 VIEW intent（`url_launcher` 打开原文需要）、`EnableImpeller=true`
- 自适应图标（`mipmap-anydpi-v26` + 矢量前景渐变三角），legacy 图标已替换
- 启动页：深色背景 `#07060D` + 居中 Prism 棱镜标记；`values-v31` 配置 Android 12+ 的 `windowSplashScreenBackground` / `windowSplashScreenAnimatedIcon`，避免白屏闪烁
- 浅色主题由 App 内部切换，启动窗口固定为深色避免首帧闪白

### 重新生成截图

`tool/golden_capture_test.dart` 依赖 Linux 上的 Noto CJK 与 Flutter 自带 MaterialIcons 字体路径（见文件顶部），仅用于本地出图，不参与 `flutter test` 与 CI：

```bash
flutter test tool/golden_capture_test.dart --update-goldens
```

## 测试

| 命令 | 覆盖 |
| --- | --- |
| `python3 -m unittest discover -s pipeline/tests` | 23 项：RSS/Atom/RDF 解析、HTML 清洗、分句、规则摘要、通用标签过滤、URL 规范化、标题/事件去重、多源聚类、信源状态机、低产出阻止覆盖、原子写、中文种子本地化/来源与标签翻译/要点提取/缓存 |
| `flutter test` | 11 项：真实 edition 渲染、滚动后折叠 pill、收藏与主题持久化、搜索 morph 与多词搜索、详情“核心概况”与中文要点展示；数据契约（≥10 条、≥6 源、中文标题与摘要、要点覆盖、多源聚类字段、标题唯一）、JSON round-trip、MockClient 刷新写缓存、拒绝 http、失败刷新保留旧 edition、时间/格式化工具 |

## 已知限制 / 第一版不做的事

- 不做用户系统、后端、付费 AI 摘要 API、管理后台、Google Play 上架。
- 新文章的免费翻译接口在 GitHub Actions 上的可用性取决于运行环境网络（已实测 MyMemory 可用，Google gtx 返回 429 会被跳过）；种子文章完全离线可译。若某天接口不可用且新文章无种子，质量门会阻止当天更新（不会发布英文标题），保留上一期。
- 规则摘要是抽取式而非生成式；要点由种子人工撰写或从原文句子中提取，不一定每篇都有 3 条。
- 玻璃效果的真实 GPU 表现（premium 折射、帧率与自动降档）需在 Android 真机/模拟器上确认；当前自动化测试环境是 `flutter_tester`，会用 Minimal 毛玻璃回退渲染。如果首帧偏重，App 会自动降档，信源雷达页可看到当前档位与阶段。