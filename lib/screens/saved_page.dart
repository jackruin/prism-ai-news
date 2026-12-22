import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/news_card.dart';
import '../widgets/press_lens.dart';
import 'article_detail_page.dart';

class SavedPage extends StatelessWidget {
  const SavedPage({super.key, required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = prismPalette(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final saved = state.savedArticles;

    return CustomScrollView(
      key: const PageStorageKey('prism-saved-scroll'),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: topInset + 66)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SAVED FOR LATER',
                  style: prismText(
                    context,
                    size: 10,
                    weight: FontWeight.w700,
                    color: p.textTertiary,
                    letterSpacing: 1.7,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '收藏',
                      style: prismText(context, size: 34, weight: FontWeight.w800, height: 1.1, letterSpacing: -0.8),
                    ),
                    const SizedBox(width: 10),
                    if (saved.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '${saved.length} 条',
                          style: prismText(context, size: 14, weight: FontWeight.w600, color: p.textSecondary),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '把值得细读的信号留在这里，离线也能慢慢看。',
                  style: prismText(context, size: 13.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.5),
                ),
              ],
            ),
          ),
        ),
        if (saved.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _EmptySaved(onExplore: onExplore),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final article = saved[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: NewsCard(
                      article: article,
                      now: state.now,
                      saved: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => ArticleDetailPage(article: article)),
                      ),
                      onToggleSave: () => state.toggleSaved(article.id),
                    ),
                  );
                },
                childCount: saved.length,
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: 138 + bottomInset)),
      ],
    );
  }
}

class _EmptySaved extends StatelessWidget {
  const _EmptySaved({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.accent.withValues(alpha: 0.32), p.accentAlt.withValues(alpha: 0.22)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: p.isDark ? 0.16 : 0.5), width: 0.8),
            ),
            child: Icon(Icons.bookmark_border_rounded, size: 27, color: p.isDark ? Colors.white : p.accent),
          ),
          const SizedBox(height: 16),
          Text('还没有收藏的信号', style: prismText(context, size: 17, weight: FontWeight.w800)),
          const SizedBox(height: 7),
          Text(
            '在新闻卡片或详情页点一下书签，\n稍后回来读，不错过重要的事。',
            textAlign: TextAlign.center,
            style: prismText(context, size: 13.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.55),
          ),
          const SizedBox(height: 20),
          PressLens(
            onTap: onExplore,
            borderRadius: 999,
            semanticLabel: '去今日列表看看',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: p.isDark ? const Color(0xFFF4F5FF) : const Color(0xFF151729),
                boxShadow: [
                  BoxShadow(
                    color: p.accent.withValues(alpha: 0.24),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '去今日列表看看',
                    style: prismText(
                      context,
                      size: 13,
                      weight: FontWeight.w700,
                      color: p.isDark ? const Color(0xFF0C0E1B) : Colors.white,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: p.isDark ? const Color(0xFF0C0E1B) : Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}