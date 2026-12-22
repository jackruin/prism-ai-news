import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../models/news_article.dart';
import '../state/app_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/badges.dart';
import '../widgets/news_card.dart';
import '../widgets/press_lens.dart';
import '../widgets/prism_chrome.dart';
import 'article_detail_page.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final issue = state.issue;
    final p = prismPalette(context);
    final topInset = MediaQuery.paddingOf(context).top;

    if (issue == null) {
      return _LoadingOrError(state: state, topInset: topInset);
    }

    final articles = state.todayArticles;
    final isFiltered = state.category != 'all';
    final hero = articles.isNotEmpty ? articles.first : null;
    final rest = articles.length > 1 ? articles.sublist(1) : const [];

    return RefreshIndicator(
      onRefresh: state.refresh,
      color: p.accent,
      backgroundColor: p.isDark ? const Color(0xFF12162B) : Colors.white,
      displacement: 26,
      edgeOffset: topInset + 56,
      child: CustomScrollView(
        key: const PageStorageKey('prism-today-scroll'),
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        scrollCacheExtent: const ScrollCacheExtent.pixels(640),
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: topInset + 58)),
          SliverToBoxAdapter(child: _Masthead(state: state)),
          SliverToBoxAdapter(child: _CategoryBar(state: state)),
          if (hero == null)
            SliverToBoxAdapter(child: _EmptyCategory(state: state))
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                child: _SectionHead(
                  title: isFiltered ? state.categories.firstWhere((c) => c.key == state.category).label : '今日焦点',
                  kicker: isFiltered ? '分类筛选' : '今日头条',
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: HeroStoryCard(
                  article: hero,
                  now: state.now,
                  saved: state.isSaved(hero.id),
                  onTap: () => _openArticle(context, hero),
                  onToggleSave: () => state.toggleSaved(hero.id),
                ),
              ),
            ),
            if (rest.isNotEmpty) ...[
              const SliverToBoxAdapter(child: SizedBox(height: 26)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: _SectionHead(
                    title: '最新信号',
                    kicker: '最新 · ${rest.length} 条',
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final article = rest[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: NewsCard(
                          article: article,
                          now: state.now,
                          saved: state.isSaved(article.id),
                          onTap: () => _openArticle(context, article),
                          onToggleSave: () => state.toggleSaved(article.id),
                        ),
                      );
                    },
                    childCount: rest.length,
                    findChildIndexCallback: (key) {
                      if (key is ValueKey<String>) {
                        final i = rest.indexWhere((a) => 'card-${a.id}' == key.value);
                        return i < 0 ? null : i;
                      }
                      return null;
                    },
                  ),
                ),
              ),
            ],
          ],
          SliverToBoxAdapter(child: _FooterNote(issue: issue)),
        ],
      ),
    );
  }

  void _openArticle(BuildContext context, NewsArticle article) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ArticleDetailPage(article: article)),
    );
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final issue = state.issue;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 20,
                height: 2,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: LinearGradient(colors: [p.accentWarm, p.accent]),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '每日信号 · ${formatLongDate(state.now)}',
                style: prismText(
                  context,
                  size: 10.5,
                  weight: FontWeight.w700,
                  color: p.textTertiary,
                  letterSpacing: 1.35,
                  height: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const PrismWordmark(fontSize: 44),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              '把喧嚣的 AI 新闻，折射成一束清晰的光。',
              style: prismText(
                context,
                size: 14.6,
                weight: FontWeight.w500,
                color: p.textSecondary,
                height: 1.5,
                letterSpacing: 0.1,
              ),
            ),
          ),
          const SizedBox(height: 13),
          if (issue != null) _SnapshotPill(state: state, articleCount: issue.articles.length),
        ],
      ),
    );
  }
}

class _SnapshotPill extends StatelessWidget {
  const _SnapshotPill({required this.state, required this.articleCount});

  final AppState state;
  final int articleCount;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final issue = state.issue!;
    final deduped = issue.stats.totalDuplicatesRemoved;
    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 999),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      quality: GlassQuality.premium,
      clipBehavior: Clip.antiAlias,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 5,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StatusDot(color: p.success, size: 6),
              const SizedBox(width: 7),
              Text(
                '$articleCount 条信号 · ${issue.distinctSourceCount} 个信源',
                style: prismText(context, size: 12, weight: FontWeight.w700, height: 1.15),
              ),
            ],
          ),
          if (deduped > 0)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.layers_rounded, size: 12, color: p.accent),
                  const SizedBox(width: 4),
                  Text(
                    '已合并 $deduped 条重复',
                    style: prismText(context, size: 11.5, weight: FontWeight.w600, color: p.textSecondary, height: 1.15),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final categories = state.categories;
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final c = categories[index];
          return _CategoryChip(
            label: c.label,
            selected: state.category == c.key,
            onTap: () => state.setCategory(c.key),
          );
        },
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final selectedBg = p.isDark ? const Color(0xFFF4F5FF) : const Color(0xFF151729);
    return PressLens(
      onTap: onTap,
      borderRadius: 999,
      enableHaptic: false,
      child: AnimatedContainer(
        key: ValueKey('category-$label-${p.isDark}'),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? selectedBg : p.chipFill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? selectedBg : p.chipStroke,
            width: 0.8,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: (p.isDark ? p.accent : const Color(0xFF151729)).withValues(alpha: 0.24),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: prismText(
            context,
            size: 12.5,
            weight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? selectedBg.invertText : p.textSecondary,
            height: 1.15,
          ),
        ),
      ),
    );
  }
}

extension on Color {
  Color get invertText {
    final luminance = computeLuminance();
    return luminance > 0.5 ? const Color(0xFF0C0E1B) : Colors.white;
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, required this.kicker});

  final String title;
  final String kicker;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          style: prismText(context, size: 17, weight: FontWeight.w800, letterSpacing: -0.2, height: 1.2),
        ),
        const Spacer(),
        Text(
          kicker,
          style: prismText(
            context,
            size: 9.5,
            weight: FontWeight.w700,
            color: p.textTertiary,
            letterSpacing: 1.6,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

class _FooterNote extends StatelessWidget {
  const _FooterNote({required this.issue});

  final NewsIssue issue;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 18, 24, 132 + bottomInset),
      child: Column(
        children: [
          const PrismGlyph(size: 24),
          const SizedBox(height: 10),
          Text(
            'Prism 每天自动抓取、去重并筛选 AI 信号',
            textAlign: TextAlign.center,
            style: prismText(context, size: 12, weight: FontWeight.w600, color: p.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(
            '本期生成于 ${formatEditionTime(issue.generatedAt)} · 下拉可刷新',
            textAlign: TextAlign.center,
            style: prismText(context, size: 11, weight: FontWeight.w500, color: p.textTertiary, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _EmptyCategory extends StatelessWidget {
  const _EmptyCategory({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 34, 16, 20),
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 28),
        padding: const EdgeInsets.all(26),
        quality: GlassQuality.premium,
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Icon(Icons.blur_on_rounded, size: 34, color: p.accent),
            const SizedBox(height: 12),
            Text('这个分类暂时没有新信号',
                style: prismText(context, size: 16, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('换一个折射角度看看。',
                style: prismText(context, size: 13, color: p.textSecondary)),
            const SizedBox(height: 16),
            _CategoryChip(label: '查看全部', selected: true, onTap: () => state.setCategory('all')),
          ],
        ),
      ),
    );
  }
}

class _LoadingOrError extends StatelessWidget {
  const _LoadingOrError({required this.state, required this.topInset});

  final AppState state;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, topInset + 80, 24, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const PrismWordmark(fontSize: 42),
          const SizedBox(height: 24),
          if (state.booting)
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: p.accent),
            )
          else ...[
            Text(
              state.error ?? '简报尚未载入',
              textAlign: TextAlign.center,
              style: prismText(context, size: 14, color: p.textSecondary),
            ),
            const SizedBox(height: 16),
            PressLens(
              onTap: state.bootstrap,
              borderRadius: 999,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                decoration: BoxDecoration(
                  color: p.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('重新载入', style: prismText(context, size: 13, weight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}