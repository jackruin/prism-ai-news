import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/prism_theme.dart';
import 'press_lens.dart';

class PrismGlyph extends StatelessWidget {
  const PrismGlyph({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PrismGlyphPainter(p)),
    );
  }
}

class _PrismGlyphPainter extends CustomPainter {
  _PrismGlyphPainter(this.palette);

  final PrismPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final top = Offset(w * 0.52, h * 0.06);
    final right = Offset(w * 0.96, h * 0.86);
    final left = Offset(w * 0.08, h * 0.70);
    final center = Offset(w * 0.50, h * 0.57);
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.accentWarm, palette.accent, palette.accentAlt],
        ).createShader(Offset.zero & size),
    );
    final leftFacet = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(leftFacet, Paint()..color = Colors.white.withValues(alpha: 0.22));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(_PrismGlyphPainter oldDelegate) => oldDelegate.palette != palette;
}

class PrismWordmark extends StatelessWidget {
  const PrismWordmark({super.key, this.fontSize = 44, this.showGlyph = true});

  final double fontSize;
  final bool showGlyph;

  @override
  Widget build(BuildContext context) {
    final p = prismPalette(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showGlyph) ...[
          PrismGlyph(size: fontSize * 0.72),
          SizedBox(width: fontSize * 0.20),
        ],
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Prism',
                style: prismText(
                  context,
                  size: fontSize,
                  weight: FontWeight.w800,
                  height: 1.0,
                  letterSpacing: -fontSize * 0.045,
                ),
              ),
              TextSpan(
                text: '.',
                style: prismText(
                  context,
                  size: fontSize,
                  weight: FontWeight.w800,
                  height: 1.0,
                  color: p.accentWarm,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Circular glass action. Must live inside an AdaptiveLiquidGlassLayer so it
/// shares the backdrop capture with neighbouring glass rather than adding a
/// separate render pass per button.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = 44,
    this.iconColor,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String semanticLabel;
  final double size;
  final Color? iconColor;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    return PressLens(
      onTap: onTap,
      borderRadius: size / 2,
      semanticLabel: semanticLabel,
      child: GlassContainer(
        width: size,
        height: size,
        shape: LiquidRoundedSuperellipse(borderRadius: size / 2),
        clipBehavior: Clip.antiAlias,
        quality: GlassQuality.premium,
        child: Center(
          child: Icon(
            icon,
            size: iconSize,
            color: iconColor ?? palette.textPrimary.withValues(alpha: 0.86),
          ),
        ),
      ),
    );
  }
}

/// Compact top pill shown after the editorial masthead scrolls away.
class CompactTopPill extends StatelessWidget {
  const CompactTopPill({super.key, required this.dateLabel});

  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    return GlassContainer(
      height: 44,
      shape: const LiquidRoundedSuperellipse(borderRadius: 22),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      quality: GlassQuality.premium,
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PrismGlyph(size: 21),
          const SizedBox(width: 8),
          Text(
            'Prism',
            style: prismText(context, size: 17, weight: FontWeight.w800, height: 1.0, letterSpacing: -0.4),
          ),
          Container(
            width: 1,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: palette.divider,
          ),
          Text(
            dateLabel,
            style: prismText(context, size: 12, weight: FontWeight.w600, color: palette.textSecondary, height: 1.0),
          ),
        ],
      ),
    );
  }
}