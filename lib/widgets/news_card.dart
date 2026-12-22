import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../models/news_article.dart';
import '../theme/prism_theme.dart';
import 'badges.dart';
import 'press_lens.dart';
import 'story_artwork.dart';

class SaveButton extends StatelessWidget {
  const SaveButton({
    super.key,
    required this.saved,
    required this.onTap,
    this.size = 34,
    this.onImage = false,
  });

  final bool saved;
  final VoidCallback onTap;
  final double size;
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    final background = onImage
        ? Colors.black.withValues(alpha: 0.34)
        : (saved ? palette.accent.withValues(alpha: palette.isDark ? 0.28 : 0.16) : palette.chipFill);
    final border = onImage
        ? Colors.white.withValues(alpha: 0.28)
        : (saved ? palette.accent.withValues(alpha: 0.55) : palette.chipStroke);
    final iconColor = onImage ? Colors.white : (saved ? palette.accent : palette.textSecondary);
    return Semantics(
      button: true,
      label: saved ? '取消收藏' : '收藏',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: size + 8,
          height: size + 8,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: 0.8),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Icon(
                  saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  key: ValueKey(saved),
                  size: size * 0.52,
                  color: iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardSheen extends StatelessWidget {
  const _CardSheen();

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: palette.isDark ? 0.075 : 0.26),
              Colors.white.withValues(alpha: 0.0),
              palette.accentAlt.withValues(alpha: palette.isDark ? 0.035 : 0.05),
            ],
            stops: const [0.0, 0.46, 1.0],
          ),
        ),
      ),
    );
  }
}

class NewsCard extends StatelessWidget {
  const NewsCard({
    super.key,
    required this.article,
    required this.now,
    required this.saved,
    required this.onTap,
    required this.onToggleSave,
  });

  final NewsArticle article;
  final DateTime now;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final accent = article.accentColor;
    final hasSummary = article.displaySummary.isNotEmpty;
    final tags = article.displayTags.where((t) => t.trim().isNotEmpty).take(1).toList();

    return PressLens(
      onTap: onTap,
      borderRadius: 28,
      semanticLabel: '${article.displayTitle}，来自 ${article.displaySourceName}',
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 28),
        clipBehavior: Clip.antiAlias,
        clipExpansion: const EdgeInsets.all(5),
        quality: GlassQuality.premium,
        child: Stack(
          children: [
            const Positioned.fill(child: _CardSheen()),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 15, 10, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SourceMark(name: article.displaySourceName, accent: accent, size: 32),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              article.displaySourceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: prismText(context,
                                  size: 12.5, weight: FontWeight.w700, height: 1.2, letterSpacing: 0.1),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  formatRelative(article.publishedAt, now),
                                  style: prismText(context,
                                      size: 11, weight: FontWeight.w500, color: p.textTertiary, height: 1.15),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 5),
                                  child: Container(
                                    width: 2.5,
                                    height: 2.5,
                                    decoration: BoxDecoration(
                                      color: p.textTertiary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                Text(
                                  article.readingLanguage,
                                  style: prismText(context,
                                      size: 11, weight: FontWeight.w600, color: p.textTertiary, height: 1.15),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (article.coverageCount > 1) ...[
                        CoverageBadge(count: article.coverageCount, accent: accent),
                        const SizedBox(width: 2),
                      ],
                      SaveButton(saved: saved, onTap: onToggleSave),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      article.displayTitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: prismText(
                        context,
                        size: 18,
                        weight: FontWeight.w700,
                        height: 1.32,
                        letterSpacing: -0.22,
                      ),
                    ),
                  ),
                  if (hasSummary) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        article.displaySummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: prismText(
                          context,
                          size: 13.5,
                          weight: FontWeight.w500,
                          height: 1.55,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      children: [
                        CategoryPill(
                          category: article.category,
                          label: article.displayCategoryLabel,
                          compact: true,
                        ),
                        if (tags.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '# ${tags.first}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: prismText(context,
                                  size: 11, weight: FontWeight.w600, color: p.textTertiary, height: 1.1),
                            ),
                          ),
                        ],
                        const Spacer(),
                        Text(
                          '阅读',
                          style: prismText(context,
                              size: 12, weight: FontWeight.w700, color: accent, height: 1.1),
                        ),
                        const SizedBox(width: 3),
                        Icon(Icons.arrow_forward_rounded, size: 15, color: accent),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HeroStoryCard extends StatelessWidget {
  const HeroStoryCard({
    super.key,
    required this.article,
    required this.now,
    required this.saved,
    required this.onTap,
    required this.onToggleSave,
  });

  final NewsArticle article;
  final DateTime now;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final accent = article.accentColor;
    final coverage = article.coverageCount;

    return PressLens(
      onTap: onTap,
      borderRadius: 30,
      semanticLabel: '今日焦点：${article.displayTitle}',
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 30),
        clipBehavior: Clip.antiAlias,
        clipExpansion: const EdgeInsets.all(5),
        quality: GlassQuality.premium,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'story-art-${article.id}',
              child: StoryArtwork(
                article: article,
                height: 162,
                child: Stack(
                  children: [
                    Positioned(
                      left: 14,
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.34),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              coverage > 1 ? Icons.layers_rounded : Icons.auto_awesome_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              coverage > 1 ? '$coverage 家来源合并报道' : '今日焦点',
                              style: prismText(context,
                                  size: 10.5,
                                  weight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.1,
                                  letterSpacing: 0.3),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 7,
                      child: SaveButton(saved: saved, onTap: onToggleSave, onImage: true, size: 36),
                    ),
                    Positioned(
                      left: 16,
                      bottom: 13,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.38),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.8),
                        ),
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
                      right: 18,
                      bottom: 12,
                      child: Text(
                        formatRelative(article.publishedAt, now),
                        style: prismText(context,
                            size: 11, weight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.86)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Stack(
              children: [
                const Positioned.fill(child: _CardSheen()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SourceMark(name: article.displaySourceName, accent: accent, size: 30),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              article.displaySourceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: prismText(context,
                                  size: 13, weight: FontWeight.w700, height: 1.2, letterSpacing: 0.1),
                            ),
                          ),
                          if (article.displayAuthor.isNotEmpty)
                            Flexible(
                              child: Text(
                                article.displayAuthor,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: prismText(context,
                                    size: 11, weight: FontWeight.w500, color: p.textTertiary),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 13),
                      Text(
                        article.displayTitle,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: prismText(
                          context,
                          size: 24,
                          weight: FontWeight.w800,
                          height: 1.25,
                          letterSpacing: -0.55,
                        ),
                      ),
                      if (article.displaySummary.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          article.displaySummary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: prismText(
                            context,
                            size: 14.2,
                            weight: FontWeight.w500,
                            height: 1.58,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            '阅读完整简报',
                            style: prismText(context,
                                size: 13, weight: FontWeight.w700, color: p.textPrimary, letterSpacing: 0.1),
                          ),
                          const Spacer(),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [accent, Color.lerp(accent, p.accentWarm, 0.55)!],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.36),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(Icons.arrow_outward_rounded, size: 17, color: Colors.white),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}