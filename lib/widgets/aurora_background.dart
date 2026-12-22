import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/prism_theme.dart';

/// Static aurora field that the glass surfaces refract.
///
/// This used to run a 32-second repeating animation. That forced every
/// BackdropFilter / liquid-glass shader on screen to resample a changing
/// backdrop on every frame, which made feed scrolling visibly janky on
/// Android. The field is now painted once and cached in a RepaintBoundary:
/// it keeps the depth and colour, while scrolling only moves the cards.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _AuroraPainter(palette),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.palette);

  final PrismPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.bgTop, palette.bgMid, palette.bgBottom],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(rect),
    );

    final w = size.width;
    final h = size.height;
    final strength = palette.isDark ? 1.0 : 0.88;

    _glow(
      canvas,
      Offset(w * 0.08, h * 0.13),
      w * 0.86,
      palette.auroraA.withValues(alpha: palette.auroraA.a * strength),
    );
    _glow(
      canvas,
      Offset(w * 0.96, h * 0.26),
      w * 0.78,
      palette.auroraB.withValues(alpha: palette.auroraB.a * strength),
    );
    _glow(
      canvas,
      Offset(w * 0.14, h * 0.68),
      w * 0.74,
      palette.auroraC.withValues(alpha: palette.auroraC.a * strength),
    );
    _glow(
      canvas,
      Offset(w * 0.90, h * 0.90),
      w * 0.82,
      palette.auroraD.withValues(alpha: palette.auroraD.a * strength),
    );

    // A quiet diagonal prism beam adds direction without competing with text.
    final beam = Path()
      ..moveTo(w * 0.62, -20)
      ..lineTo(w * 0.82, -20)
      ..lineTo(w * 0.28, h * 0.62)
      ..lineTo(w * 0.08, h * 0.62)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: palette.isDark ? 0.045 : 0.20),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );

    // Deterministic film-grain speckles, drawn once.
    final grain = Paint()..color = (palette.isDark ? Colors.white : Colors.black).withValues(alpha: 0.035);
    final rng = math.Random(73);
    for (var i = 0; i < 46; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * w, rng.nextDouble() * h),
        rng.nextDouble() * 1.15 + 0.3,
        grain,
      );
    }
  }

  void _glow(Canvas canvas, Offset center, double radius, Color color) {
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0.0)],
        stops: const [0.0, 1.0],
      ).createShader(bounds);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_AuroraPainter oldDelegate) => oldDelegate.palette != palette;
}
