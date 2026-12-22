import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/news_article.dart';
import '../state/app_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badges.dart';
import '../widgets/press_lens.dart';
import '../widgets/prism_chrome.dart';
import '../widgets/story_artwork.dart';

class ArticleDetailPage extends StatefulWidget {
  const ArticleDetailPage({super.key, required this.article});

  final NewsArticle article;

  @override
  State<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends State<ArticleDetailPage> {
  Future<void> _openOriginal(BuildContext context, String url) async {
    final state = AppScope.read(context);
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      state.showToast('这条链接暂时无法打开');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) state.showToast('未能打开浏览器，请稍后再试');
    } catch (_) {
      if (context.mounted) state.showToast('未能打开浏览器，请稍后再试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final article = widget.article;
    final p = prismPalette(context);
    final saved = state.isSaved(article.id);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final accent = article.accentColor;

    return GlassScaffold(
      background: const AuroraBackground(),
      statusBarStyle: p.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      edgeToEdge: true,
      topEdgeFade: false,
      bottomEdgeFade: false,
      backgroundColor: p.bgTop,
      resizeToAvoidBottomInset: false,
      body: AdaptiveLiquidGlassLayer(
        quality: GlassQuality.premium,
        blendAmount: 16,
        clipBehavior: Clip.none,
        child: Stack(
          children: [
            SingleChildScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.fromLTRB(16, topInset + 72, 16, bottomInset + 46),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GlassContainer(
                    shape: const LiquidRoundedSuperellipse(borderRadius: 30),
                    clipBehavior: Clip.antiAlias,
                    quality: GlassQuality.premium,
                    child: Hero(
                      tag: 'story-art-${article.id}',
                      child: StoryArtwork(
                        article: article,
                        height: 238,
                        child: Stack(
                          children: [
                            Positioned(
                              left: 14,
                              top: 14,
                              child: _DarkPill(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: categoryColor(article.category),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      article.displayCategoryLabel,
                                      style: prismText(context,
                                          size: 11, weight: FontWeight.w700, color: Colors.white, height: 1.1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 16,
                              bottom: 15,
                              child: Text(
                                'PRISM 速览',
                                style: prismText(
                                  context,
                                  size: 10,
                                  weight: FontWeight.w800,
                                  color: Colors.white.withValues(alpha: 0.82),
                                  letterSpacing: 2.0,
                                  height: 1.1,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 16,
                              bottom: 12,
                              child: SourceMark(name: article.displaySourceName, accent: accent, size: 38),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SourceMark(name: article.displaySourceName, accent: accent, size: 34),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    article.displaySourceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: prismText(context, size: 13.5, weight: FontWeight.w700, height: 1.2),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${formatRelative(article.publishedAt, state.now)} · ${article.readingLanguage}'
                                    '${article.displayAuthor.isNotEmpty ? ' · ${article.displayAuthor}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: prismText(context,
                                        size: 11.5, weight: FontWeight.w500, color: p.textTertiary, height: 1.2),
                                  ),
                                ],
                              ),
                            ),
                            if (article.coverageCount > 1)
                              CoverageBadge(count: article.coverageCount, accent: accent),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          article.displayTitle,
                          style: prismText(
                            context,
                            size: 28,
                            weight: FontWeight.w800,
                            height: 1.26,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  _SummaryCard(article: article),
                  if (article.displayTags.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in article.displayTags.take(6))
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: p.chipFill,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: p.chipStroke, width: 0.8),
                              ),
                              child: Text(
                                '# $tag',
                                style: prismText(context,
                                    size: 11, weight: FontWeight.w600, color: p.textSecondary, height: 1.1),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (article.coverageCount > 1 || article.alsoCoveredBy.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _CoverageCard(
                      article: article,
                      onOpen: (url) => _openOriginal(context, url),
                    ),
                  ],
                  const SizedBox(height: 22),
                  PressLens(
                    onTap: () => _openOriginal(context, article.url),
                    borderRadius: 28,
                    semanticLabel: '打开原文',
                    child: Container(
                      height: 56,
                      width: double.infinity,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [accent, Color.lerp(accent, p.accentWarm, 0.6)!],
                        ),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.8),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.34),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.open_in_new_rounded, size: 17, color: Colors.white),
                          const SizedBox(width: 9),
                          Text(
                            '阅读原文',
                            style: prismText(context,
                                size: 15, weight: FontWeight.w800, color: Colors.white, letterSpacing: 0.2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      '点击后将在浏览器中打开原文',
                      style: prismText(context, size: 11, weight: FontWeight.w500, color: p.textTertiary),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      GlassCircleButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        iconSize: 17,
                        semanticLabel: '返回',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const Spacer(),
                      GlassCircleButton(
                        icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        iconColor: saved ? accent : null,
                        semanticLabel: saved ? '取消收藏' : '收藏',
                        onTap: () => state.toggleSaved(article.id),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DarkPill extends StatelessWidget {
  const _DarkPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 0.8),
      ),
      child: child,
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.article});

  final NewsArticle article;

  static String _norm(String value) => value.replaceAll(RegExp(r'\s+'), '');

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final accent = article.accentColor;
    final summary = article.displaySummary.trim();
    final points = article.displayPoints
        .where((point) => _norm(point) != _norm(summary) && point.trim().isNotEmpty)
        .toList(growable: false);
    final hasSummary = summary.isNotEmpty || points.isNotEmpty;
    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 26),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: p.isDark ? 0.075 : 0.24),
                    Colors.transparent,
                    accent.withValues(alpha: p.isDark ? 0.055 : 0.06),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [accent, Color.lerp(accent, p.accentAlt, 0.55)!],
                        ),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, size: 14, color: Colors.white),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasSummary ? '核心概况' : '阅读提示',
                            style: prismText(context,
                                size: 15, weight: FontWeight.w800, height: 1.15, letterSpacing: 0.1),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            hasSummary ? '用通俗中文帮你快速看懂这条新闻' : '这条新闻暂时只有标题',
                            style: prismText(context,
                                size: 11, weight: FontWeight.w500, color: p.textTertiary, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                    if (hasSummary)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: p.isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: accent.withValues(alpha: 0.28), width: 0.7),
                        ),
                        child: Text(
                          '中文解读',
                          style: prismText(context,
                              size: 10, weight: FontWeight.w700, color: p.isDark ? Colors.white : accent, height: 1.1),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (summary.isNotEmpty)
                  Text(
                    summary,
                    style: prismText(
                      context,
                      size: 15.2,
                      weight: FontWeight.w600,
                      height: 1.7,
                      color: p.textPrimary,
                    ),
                  ),
                if (points.isNotEmpty) ...[
                  if (summary.isNotEmpty) const SizedBox(height: 14),
                  if (summary.isNotEmpty)
                    Container(height: 1, color: p.divider, margin: const EdgeInsets.only(bottom: 13)),
                  Text(
                    '重点看这几点',
                    style: prismText(context,
                        size: 11.5, weight: FontWeight.w700, color: p.textSecondary, height: 1.2, letterSpacing: 0.4),
                  ),
                  const SizedBox(height: 9),
                  for (var i = 0; i < points.length; i++) ...[
                    if (i > 0) const SizedBox(height: 9),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.only(top: 2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(alpha: p.isDark ? 0.22 : 0.14),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: prismText(context,
                                size: 10.5, weight: FontWeight.w800, color: p.isDark ? Colors.white : accent, height: 1.0),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            points[i],
                            style: prismText(
                              context,
                              size: 14,
                              weight: FontWeight.w500,
                              height: 1.62,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
                if (!hasSummary)
                  Text(
                    '这条信号暂未生成中文摘要。你仍然可以点击下方按钮前往来源查看完整内容。',
                    style: prismText(
                      context,
                      size: 14.5,
                      weight: FontWeight.w500,
                      height: 1.65,
                      color: p.textSecondary,
                    ),
                  ),
                if (hasSummary && article.displayAuthor.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '原文作者：${article.displayAuthor}',
                    style: prismText(context, size: 11, weight: FontWeight.w500, color: p.textTertiary, height: 1.3),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverageCard extends StatelessWidget {
  const _CoverageCard({required this.article, required this.onOpen});

  final NewsArticle article;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final accent = article.accentColor;
    final rows = <_CoverageRowData>[
      _CoverageRowData(
        name: article.displaySourceName,
        url: article.url,
        accent: accent,
        badge: '首选来源',
      ),
      for (final r in article.alsoCoveredBy)
        if (r.url.isNotEmpty && r.url != article.url)
          _CoverageRowData(
            name: r.displaySourceName.isEmpty ? '其他来源' : r.displaySourceName,
            url: r.url,
            accent: Color.lerp(p.accent, p.accentAlt, (rowsSeed(r.sourceId)) % 2 == 0 ? 0.0 : 0.55)!,
            badge: '',
          ),
    ];
    final mergedCount = article.coverageCount > 1
        ? article.coverageCount - 1
        : (rows.length > 1 ? rows.length - 1 : 0);

    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 26),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.layers_rounded, size: 17, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '消息来源',
                  style: prismText(context, size: 14.5, weight: FontWeight.w800, height: 1.2),
                ),
              ),
              if (mergedCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: p.isDark ? 0.15 : 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '已合并 $mergedCount 条重复报道',
                    style: prismText(context, size: 10.5, weight: FontWeight.w700, color: p.accent, height: 1.1),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              '同一事件在不同媒体的报道已被聚合为一条信号。',
              style: prismText(context, size: 12, weight: FontWeight.w500, color: p.textTertiary, height: 1.45),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 0.7, color: p.divider, indent: 2, endIndent: 8),
            PressLens(
              onTap: () => onOpen(rows[i].url),
              borderRadius: 18,
              enableHaptic: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                child: Row(
                  children: [
                    SourceMark(name: rows[i].name, accent: rows[i].accent, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        rows[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: prismText(context, size: 13, weight: FontWeight.w700, height: 1.2),
                      ),
                    ),
                    if (rows[i].badge.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: p.chipFill,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: p.chipStroke, width: 0.7),
                        ),
                        child: Text(
                          rows[i].badge,
                          style: prismText(context, size: 10, weight: FontWeight.w600, color: p.textSecondary, height: 1.1),
                        ),
                      ),
                    const SizedBox(width: 6),
                    Icon(Icons.north_east_rounded, size: 15, color: p.textTertiary),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  int rowsSeed(String value) => value.codeUnits.fold<int>(0, (a, b) => a + b);
}

class _CoverageRowData {
  const _CoverageRowData({
    required this.name,
    required this.url,
    required this.accent,
    required this.badge,
  });

  final String name;
  final String url;
  final Color accent;
  final String badge;
}