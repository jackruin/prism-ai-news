import 'package:material_ui/material_ui.dart';

import '../theme/prism_theme.dart';

class SourceMark extends StatelessWidget {
  const SourceMark({super.key, required this.name, required this.accent, this.size = 34});

  final String name;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final light = Color.lerp(accent, Colors.white, 0.28)!;
    final deep = Color.lerp(accent, Colors.black, 0.25)!;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, accent, deep],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: Colors.white.withValues(alpha: 0.30), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.30),
            blurRadius: size * 0.42,
            offset: Offset(0, size * 0.14),
          ),
        ],
      ),
      child: Text(
        sourceMonogram(name),
        style: TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: kFontFallback,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          height: 1.0,
          color: Colors.white,
        ),
      ),
    );
  }
}

class CategoryPill extends StatelessWidget {
  const CategoryPill({super.key, required this.category, required this.label, this.compact = false});

  final String category;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(category);
    final palette = prismPalette(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: compact ? 3.5 : 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: palette.isDark ? 0.15 : 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: palette.isDark ? 0.30 : 0.24), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5.5,
            height: 5.5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: prismText(
              context,
              size: compact ? 10.5 : 11.5,
              weight: FontWeight.w700,
              color: palette.isDark ? Color.lerp(color, Colors.white, 0.35) : Color.lerp(color, Colors.black, 0.22),
              letterSpacing: 0.1,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class CoverageBadge extends StatelessWidget {
  const CoverageBadge({super.key, required this.count, this.accent});

  final int count;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    final color = accent ?? palette.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: palette.isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.layers_rounded, size: 11.5, color: color),
          const SizedBox(width: 4),
          Text(
            '$count 源报道',
            style: prismText(
              context,
              size: 10.5,
              weight: FontWeight.w700,
              color: palette.isDark ? Color.lerp(color, Colors.white, 0.30) : Color.lerp(color, Colors.black, 0.10),
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, this.size = 7});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 7, spreadRadius: 0.5)],
      ),
    );
  }
}