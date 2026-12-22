import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../models/news_article.dart';
import '../state/app_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/badges.dart';

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final issue = state.issue;
    final p = prismPalette(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final sources = issue?.sources ?? const <NewsSource>[];

    final active = sources.where((s) => s.status == 'active').toList()
      ..sort((a, b) => b.qualityScore.compareTo(a.qualityScore));
    final trial = sources.where((s) => s.status == 'trial').toList()
      ..sort((a, b) => b.qualityScore.compareTo(a.qualityScore));
    final retired = sources
        .where((s) => s.status != 'active' && s.status != 'trial')
        .toList(growable: false);
    final live = [...active, ...trial];
    final adaptive = GlassAdaptiveScopeData.maybeOf(context);
    final quality = adaptive?.effectiveQuality ?? GlassQuality.premium;
    final stats = issue?.stats;

    return CustomScrollView(
      key: const PageStorageKey('prism-sources-scroll'),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: topInset + 66)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SOURCE NETWORK',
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
                Text(
                  '信源雷达',
                  style: prismText(context, size: 34, weight: FontWeight.w800, height: 1.1, letterSpacing: -0.8),
                ),
                const SizedBox(height: 8),
                Text(
                  'Prism 自己挑选、试用与淘汰信源，\n空出的位置会由新候选自动补上。',
                  style: prismText(context, size: 13.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.5),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: '活跃信源',
                      value: '${active.length}',
                      caption: '稳定产出',
                      icon: Icons.sensors_rounded,
                      accent: p.success,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: '试用中',
                      value: '${trial.length}',
                      caption: '3 轮后择优',
                      icon: Icons.science_outlined,
                      accent: p.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: '已淘汰',
                      value: '${retired.isNotEmpty ? retired.length : (stats?.sourcesRetiredTotal ?? 0)}',
                      caption: '自动补位',
                      icon: Icons.autorenew_rounded,
                      accent: p.accentWarm,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: '已去重',
                      value: '${stats?.totalDuplicatesRemoved ?? 0}',
                      caption: '标题 + 事件指纹',
                      icon: Icons.layers_rounded,
                      accent: p.accentAlt,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _RoundSummary(issue: issue),
              const SizedBox(height: 26),
              _SectionTitle(title: '玻璃渲染档位', kicker: '渲染质量'),
              const SizedBox(height: 11),
              _GlassQualityCard(quality: quality, adaptive: adaptive),
              const SizedBox(height: 26),
              _SectionTitle(title: '正在工作的信源', kicker: '运行中 · ${live.length}'),
              const SizedBox(height: 11),
              if (live.isEmpty)
                _InfoCard(
                  icon: Icons.radar_rounded,
                  title: '信源正在准备中',
                  body: '下一次数据管线运行完成后，这里会显示每个信源的健康度。',
                )
              else
                for (final s in live) ...[
                  _SourceRow(source: s, now: state.now),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 18),
              _SectionTitle(title: '淘汰记录', kicker: '已淘汰 · ${retired.length}'),
              const SizedBox(height: 11),
              if (retired.isEmpty)
                _InfoCard(
                  icon: Icons.shield_outlined,
                  title: '目前没有被淘汰的信源',
                  body: '连续 5 天无有效更新、连续 3 次抓取失败，或滚动内容质量低于阈值时，信源会自动移出网络。',
                )
              else
                for (final s in retired) ...[
                  _SourceRow(source: s, now: state.now),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 18),
              _SectionTitle(title: '自动维护规则', kicker: '工作方式'),
              const SizedBox(height: 11),
              _RulesCard(stats: stats),
              SizedBox(height: 142 + bottomInset),
            ]),
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return GlassContainer(
      height: 106,
      shape: const LiquidRoundedSuperellipse(borderRadius: 24),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(15, 13, 13, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: prismText(context, size: 11.5, weight: FontWeight.w600, color: p.textSecondary, height: 1.1),
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: prismText(context, size: 29, weight: FontWeight.w800, height: 1.0, letterSpacing: -0.8),
              ),
              const SizedBox(width: 7),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: prismText(context, size: 10, weight: FontWeight.w600, color: p.textTertiary, height: 1.1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundSummary extends StatelessWidget {
  const _RoundSummary({required this.issue});

  final NewsIssue? issue;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final stats = issue?.stats;
    final fetched = stats?.fetched ?? 0;
    final published = stats?.published ?? issue?.articles.length ?? 0;
    final clusters = stats?.clustersWithMultipleSources ?? 0;
    final candidates = stats?.candidatesWaiting ?? 0;
    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 24),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusDot(color: p.success, size: 6),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '最近一轮自动管线',
                  style: prismText(context, size: 12.5, weight: FontWeight.w700, height: 1.15),
                ),
              ),
              if (issue != null)
                Text(
                  formatEditionTime(issue!.generatedAt),
                  style: prismText(context, size: 11, weight: FontWeight.w500, color: p.textTertiary, height: 1.1),
                ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              _MiniStat(label: '抓取', value: '$fetched'),
              _MiniArrow(color: p.textTertiary),
              _MiniStat(label: '发布', value: '$published'),
              _MiniArrow(color: p.textTertiary),
              _MiniStat(label: '多源事件', value: '$clusters'),
              _MiniArrow(color: p.textTertiary),
              _MiniStat(label: '候选池', value: '$candidates'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Expanded(
      child: Column(
        children: [
          Text(value, style: prismText(context, size: 17, weight: FontWeight.w800, height: 1.1, letterSpacing: -0.3)),
          const SizedBox(height: 3),
          Text(label, style: prismText(context, size: 10, weight: FontWeight.w600, color: p.textTertiary, height: 1.1)),
        ],
      ),
    );
  }
}

class _MiniArrow extends StatelessWidget {
  const _MiniArrow({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Icon(Icons.chevron_right_rounded, size: 14, color: color),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.kicker});

  final String title;
  final String kicker;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Text(title, style: prismText(context, size: 17, weight: FontWeight.w800, letterSpacing: -0.2, height: 1.2)),
          const Spacer(),
          Text(
            kicker,
            style: prismText(
              context,
              size: 9.5,
              weight: FontWeight.w700,
              color: p.textTertiary,
              letterSpacing: 1.4,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassQualityCard extends StatelessWidget {
  const _GlassQualityCard({required this.quality, required this.adaptive});

  final GlassQuality quality;
  final GlassAdaptiveScopeData? adaptive;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final phase = adaptive?.phase;
    final phaseLabel = switch (phase?.name) {
      'probe' => '硬件能力探测',
      'warmup' => '试跑帧时间采样',
      'runtime' => '实时帧时间监测',
      _ => '由库里自动管理',
    };
    final description = switch (quality) {
      GlassQuality.premium => '折射、霜面与镜面高光全开，呈现最完整的液态玻璃质感。',
      GlassQuality.standard => '已自动降为轻量玻璃：保留透镜折射与模糊，优先保障滑动帧率。',
      GlassQuality.minimal => '已自动降为毛玻璃兜底：保留背景模糊与高光描边，不会退化成平面卡片。',
    };
    final activeColor = switch (quality) {
      GlassQuality.premium => p.accent,
      GlassQuality.standard => p.accentAlt,
      GlassQuality.minimal => p.warning,
    };

    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 26),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '当前档位',
                      style: prismText(context, size: 11, weight: FontWeight.w600, color: p.textTertiary, height: 1.1),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      switch (quality) {
                        GlassQuality.premium => '极致玻璃',
                        GlassQuality.standard => '标准玻璃',
                        GlassQuality.minimal => '毛玻璃',
                      },
                      style: prismText(
                        context,
                        size: 24,
                        weight: FontWeight.w800,
                        color: activeColor,
                        height: 1.05,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: p.chipFill,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.chipStroke, width: 0.7),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.speed_rounded, size: 12, color: p.textSecondary),
                    const SizedBox(width: 5),
                    Text(
                      phaseLabel,
                      style: prismText(context, size: 10.5, weight: FontWeight.w600, color: p.textSecondary, height: 1.1),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              _TierPill(label: '极致', selected: quality == GlassQuality.premium, color: p.accent),
              _TierConnector(active: quality != GlassQuality.premium),
              _TierPill(label: '标准', selected: quality == GlassQuality.standard, color: p.accentAlt),
              _TierConnector(active: quality == GlassQuality.minimal),
              _TierPill(label: '精简', selected: quality == GlassQuality.minimal, color: p.warning),
            ],
          ),
          const SizedBox(height: 13),
          Text(description, style: prismText(context, size: 12.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.5)),
          const SizedBox(height: 7),
          Text(
            '安卓默认从极致档启动，帧率不够会自动降到标准或精简档；精简档仍保留毛玻璃模糊与高光，不会变成普通平面卡片。',
            style: prismText(context, size: 11.5, weight: FontWeight.w500, color: p.textTertiary, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _TierPill extends StatelessWidget {
  const _TierPill({required this.label, required this.selected, required this.color});

  final String label;
  final bool selected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: p.isDark ? 0.24 : 0.16) : p.chipFill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? color.withValues(alpha: 0.65) : p.chipStroke, width: 0.8),
      ),
      child: Text(
        label,
        style: prismText(
          context,
          size: 10.5,
          weight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? (p.isDark ? Color.lerp(color, Colors.white, 0.3) : Color.lerp(color, Colors.black, 0.15)) : p.textTertiary,
          height: 1.1,
        ),
      ),
    );
  }
}

class _TierConnector extends StatelessWidget {
  const _TierConnector({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Container(
          height: 1,
          color: active ? p.textTertiary : p.divider,
        ),
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source, required this.now});

  final NewsSource source;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final isTrial = source.status == 'trial';
    final isRetired = source.status != 'active' && source.status != 'trial';
    final statusColor = isRetired ? p.textTertiary : (isTrial ? p.warning : p.success);
    final statusLabel = isRetired ? '已淘汰' : (isTrial ? '试用中' : '活跃');
    final quality = source.qualityScore.clamp(0.0, 1.0).toDouble();
    final updated = source.lastItemAt != null ? formatRelative(source.lastItemAt!, now) : '暂无更新';

    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 23),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Row(
        children: [
          SourceMark(name: source.displayName, accent: source.accentColor, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        source.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: prismText(context, size: 13.5, weight: FontWeight.w700, height: 1.2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: p.isDark ? 0.16 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusDot(color: statusColor, size: 5),
                          const SizedBox(width: 4),
                          Text(
                            isTrial ? '试用 ${source.trialRuns}/3' : statusLabel,
                            style: prismText(
                              context,
                              size: 9.5,
                              weight: FontWeight.w700,
                              color: isRetired ? p.textSecondary : Color.lerp(statusColor, Colors.black, p.isDark ? 0.0 : 0.25),
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  isRetired
                      ? humanizeRetiredReason(source.retiredReason)
                      : '信任度 ${formatPercent(source.trust)} · $updated 更新',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: prismText(context, size: 10.8, weight: FontWeight.w500, color: p.textTertiary, height: 1.2),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: quality,
                          minHeight: 4.5,
                          backgroundColor: p.chipFill,
                          color: isRetired ? p.textTertiary : (isTrial ? p.warning : source.accentColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '质量 ${formatPercent(quality)}',
                      style: prismText(context, size: 10, weight: FontWeight.w600, color: p.textSecondary, height: 1.1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 24),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.accent.withValues(alpha: p.isDark ? 0.16 : 0.10),
            ),
            child: Icon(icon, size: 17, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: prismText(context, size: 13.5, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(body, style: prismText(context, size: 12.5, weight: FontWeight.w500, color: p.textSecondary, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.stats});

  final NewsStats? stats;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    final rules = <(IconData, String, String)>[
      (
        Icons.rss_feed_rounded,
        '每天自动抓取并解析',
        'RSS / Atom / RDF 统一清洗，按标题相似度与事件指纹双阶段聚类去重。',
      ),
      (
        Icons.timer_outlined,
        '自动淘汰失活信源',
        '连续 5 天无有效更新，或连续 3 次抓取失败，自动移出活跃网络。',
      ),
      (
        Icons.science_outlined,
        '候选源自动发现与试用',
        '探测站点 feed，试用 3 轮并按内容质量择优转正；低质量滚动降权。',
      ),
      (
        Icons.auto_fix_high_rounded,
        '不拿坏数据覆盖旧简报',
        '当有效产出少于 10 条或信源少于 6 个时，保留上一期 news.json。',
      ),
    ];
    return GlassContainer(
      shape: const LiquidRoundedSuperellipse(borderRadius: 26),
      clipBehavior: Clip.antiAlias,
      quality: GlassQuality.premium,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        children: [
          for (var i = 0; i < rules.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 0.7, color: p.divider),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.chipFill,
                      border: Border.all(color: p.chipStroke, width: 0.8),
                    ),
                    child: Icon(rules[i].$1, size: 15, color: p.accent),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rules[i].$2, style: prismText(context, size: 13, weight: FontWeight.w700, height: 1.25)),
                        const SizedBox(height: 4),
                        Text(
                          rules[i].$3,
                          style: prismText(context, size: 12, weight: FontWeight.w500, color: p.textSecondary, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}