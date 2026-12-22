import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/news_card.dart';
import '../widgets/press_lens.dart';
import 'article_detail_page.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key, required this.onPickQuery});

  final ValueChanged<String> onPickQuery;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = prismPalette(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final query = state.query.trim();
    final results = state.queryResults;

    if (query.isEmpty) {
      final tagCounts = <String, int>{};
      for (final a in state.allArticles) {
        for (final t in a.displayTags) {
          final clean = t.trim();
          if (clean.length >= 2 && clean.length <= 20) {
            tagCounts[clean] = (tagCounts[clean] ?? 0) + 1;
          }
        }
      }
      final hotTags = tagCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final suggestions = <String>['Claude', 'OpenAI', 'Gemini', '机器人', '芯片', '开源'];
      final tagSuggestions = hotTags.take(8).map((e) => e.key).toList();

      return ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(18, topInset + 26, 18, 150 + bottomInset + keyboard),
        children: [
          _SearchHeading(
            kicker: '搜索',
            title: '寻找一束信号',
            subtitle: '输入关键词，从 ${state.allArticles.length} 条已去重的 AI 信号中检索。',
          ),
          const SizedBox(height: 26),
          _SearchSectionLabel(label: '试试这些关键词', icon: Icons.auto_awesome_rounded),
          const SizedBox(height: 12),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (final s in suggestions)
                _SuggestionChip(label: s, onTap: () => onPickQuery(s)),
            ],
          ),
          if (tagSuggestions.isNotEmpty) ...[
            const SizedBox(height: 26),
            _SearchSectionLabel(label: '本期热词', icon: Icons.local_fire_department_rounded),
            const SizedBox(height: 12),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                for (final t in tagSuggestions)
                  _SuggestionChip(label: '# $t', onTap: () => onPickQuery(t)),
              ],
            ),
          ],
          const SizedBox(height: 28),
          GlassContainer(
            shape: const LiquidRoundedSuperellipse(borderRadius: 26),
            clipBehavior: Clip.antiAlias,
            quality: GlassQuality.premium,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 17),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.accent.withValues(alpha: p.isDark ? 0.18 : 0.12),
                  ),
                  child: Icon(Icons.search_rounded, size: 17, color: p.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('搜索小提示', style: prismText(context, size: 13.5, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        '可搜索标题、提炼摘要、来源名称与主题标签；多个词用空格分隔。',
                        style: prismText(context, size: 12.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, topInset + 26, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '搜索结果',
                        style: prismText(context, size: 26, weight: FontWeight.w800, letterSpacing: -0.5, height: 1.15),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: p.isDark ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: p.accent.withValues(alpha: 0.24), width: 0.7),
                      ),
                      child: Text(
                        '${results.length} 条',
                        style: prismText(context, size: 11.5, weight: FontWeight.w700, color: p.accent, height: 1.1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '“$query”',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: prismText(context, size: 13.5, weight: FontWeight.w500, color: p.textSecondary),
                ),
              ],
            ),
          ),
        ),
        if (results.isEmpty)
          SliverToBoxAdapter(child: _NoResults(query: query, onClear: () => onPickQuery('')))
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final article = results[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: NewsCard(
                      key: ValueKey<String>('search-card-${article.id}'),
                      article: article,
                      now: state.now,
                      saved: state.isSaved(article.id),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => ArticleDetailPage(article: article)),
                      ),
                      onToggleSave: () => state.toggleSaved(article.id),
                    ),
                  );
                },
                childCount: results.length,
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: 150 + bottomInset + keyboard)),
      ],
    );
  }
}

class _SearchHeading extends StatelessWidget {
  const _SearchHeading({required this.kicker, required this.title, required this.subtitle});

  final String kicker;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          kicker,
          style: prismText(
            context,
            size: 10,
            weight: FontWeight.w700,
            color: p.textTertiary,
            letterSpacing: 1.8,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 10),
        Text(title, style: prismText(context, size: 33, weight: FontWeight.w800, letterSpacing: -0.8, height: 1.15)),
        const SizedBox(height: 8),
        Text(subtitle, style: prismText(context, size: 13.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.5)),
      ],
    );
  }
}

class _SearchSectionLabel extends StatelessWidget {
  const _SearchSectionLabel({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Row(
      children: [
        Icon(icon, size: 15, color: p.accent),
        const SizedBox(width: 6),
        Text(label, style: prismText(context, size: 13.5, weight: FontWeight.w700)),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return PressLens(
      onTap: onTap,
      borderRadius: 999,
      enableHaptic: false,
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 999),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        quality: GlassQuality.premium,
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: prismText(context, size: 13, weight: FontWeight.w700, height: 1.1),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.north_east_rounded, size: 12, color: p.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 0),
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 28),
        clipBehavior: Clip.antiAlias,
        quality: GlassQuality.premium,
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.chipFill,
                border: Border.all(color: p.chipStroke, width: 0.8),
              ),
              child: Icon(Icons.search_off_rounded, size: 26, color: p.textSecondary),
            ),
            const SizedBox(height: 16),
            Text('没有找到“$query”', textAlign: TextAlign.center, style: prismText(context, size: 17, weight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(
              '换个更短的关键词试试，\n例如“模型”“芯片”或“OpenAI”。',
              textAlign: TextAlign.center,
              style: prismText(context, size: 13.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.55),
            ),
            const SizedBox(height: 18),
            PressLens(
              onTap: onClear,
              borderRadius: 999,
              enableHaptic: false,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: p.isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.accent.withValues(alpha: 0.32), width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.close_rounded, size: 14, color: p.accent),
                    const SizedBox(width: 5),
                    Text('清空搜索', style: prismText(context, size: 12.5, weight: FontWeight.w700, color: p.accent, height: 1.1)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}