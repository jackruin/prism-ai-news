import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/news_article.dart';
import '../theme/prism_theme.dart';

/// Deterministic prism artwork generated per story. It keeps the feed visually
/// rich without depending on flaky third-party image hosts.
class StoryArtwork extends StatelessWidget {
  const StoryArtwork({
    super.key,
    required this.article,
    this.height = 176,
    this.child,
    this.borderRadius = 0,
  });

  final NewsArticle article;
  final double height;
  final Widget? child;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = prismPalette(context);
    final art = RepaintBoundary(
      child: CustomPaint(
        painter: _PrismArtPainter(article: article, artDeep: palette.artDeep),
        child: const SizedBox.expand(),
      ),
    );
    final layered = Stack(
      fit: StackFit.expand,
      children: [
        art,
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.05),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.42),
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),
        if (child != null) child!,
      ],
    );
    if (borderRadius <= 0) return SizedBox(height: height, child: layered);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(height: height, child: layered),
    );
  }
}

class _PrismArtPainter extends CustomPainter {
  _PrismArtPainter({required this.article, required this.artDeep});

  final NewsArticle article;
  final Color artDeep;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final seed = article.id.codeUnits.fold<int>(17, (a, b) => (a * 31 + b) & 0x7fffffff);
    final rng = math.Random(seed);

    final accent = article.accentColor;
    final category = categoryColor(article.category);
    final second = Color.lerp(accent, category, 0.55)!;
    final glow = Color.lerp(accent, Colors.white, 0.25)!;

    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            artDeep,
            Color.lerp(artDeep, second, 0.52)!,
            Color.lerp(artDeep, accent, 0.34)!,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );

    // Ambient colored light.
    _glow(canvas, Offset(size.width * (0.12 + rng.nextDouble() * 0.2), size.height * 0.18),
        size.width * 0.62, accent.withValues(alpha: 0.62));
    _glow(canvas, Offset(size.width * 0.92, size.height * (0.55 + rng.nextDouble() * 0.25)),
        size.width * 0.55, second.withValues(alpha: 0.58));
    _glow(canvas, Offset(size.width * 0.58, size.height * 0.9),
        size.width * 0.44, category.withValues(alpha: 0.32));

    // Fine diagonal light beams.
    for (var i = 0; i < 3; i++) {
      final x = size.width * (0.42 + i * 0.14 + rng.nextDouble() * 0.04);
      final beam = Path()
        ..moveTo(x, -10)
        ..lineTo(x + size.width * 0.06, -10)
        ..lineTo(x - size.height * 0.36, size.height + 10)
        ..lineTo(x - size.height * 0.36 - size.width * 0.06, size.height + 10)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.12 - i * 0.025),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(rect),
      );
    }

    // Orbital rings.
    final cx = size.width * (0.62 + rng.nextDouble() * 0.14);
    final cy = size.height * (0.42 + rng.nextDouble() * 0.12);
    final rr = math.min(size.width, size.height);
    for (var i = 0; i < 3; i++) {
      final radius = rr * (0.30 + i * 0.105);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i == 0 ? 1.6 : 1.0
        ..color = Colors.white.withValues(alpha: 0.20 - i * 0.05);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: radius),
        -1.9 + i * 0.55 + rng.nextDouble() * 0.2,
        2.35 + i * 0.4,
        false,
        ring,
      );
    }

    // The prism shard: a faceted glass triangle with a bright edge.
    final prismSize = rr * 0.58;
    final rotation = (rng.nextDouble() - 0.5) * 0.5 + 0.16;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(rotation);
    final top = Offset(0, -prismSize * 0.66);
    final left = Offset(-prismSize * 0.60, prismSize * 0.48);
    final right = Offset(prismSize * 0.62, prismSize * 0.36);
    final center = Offset(prismSize * 0.02, prismSize * 0.10);

    final face = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.42),
            glow.withValues(alpha: 0.30),
            accent.withValues(alpha: 0.16),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: prismSize)),
    );

    // Facets.
    final facetLeft = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(facetLeft, Paint()..color = Colors.white.withValues(alpha: 0.10));

    final facetRight = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(center.dx, center.dy)
      ..close();
    canvas.drawPath(
      facetRight,
      Paint()
        ..shader = LinearGradient(
          colors: [accent.withValues(alpha: 0.38), category.withValues(alpha: 0.10)],
        ).createShader(Rect.fromCircle(center: center, radius: prismSize * 0.7)),
    );

    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.72);
    canvas.drawPath(face, edge);
    canvas.drawLine(
      top,
      center,
      Paint()
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.38),
    );
    canvas.drawLine(
      center,
      right,
      Paint()
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.24),
    );
    canvas.restore();

    // Small prismatic sparks.
    final spark = Paint()..color = Colors.white.withValues(alpha: 0.72);
    for (var i = 0; i < 9; i++) {
      final point = Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height);
      final r = rng.nextDouble() * 1.4 + 0.6;
      canvas.drawCircle(point, r, spark..color = Colors.white.withValues(alpha: 0.22 + rng.nextDouble() * 0.4));
    }
    _star(canvas, Offset(size.width * 0.18, size.height * 0.28), 5.2, Colors.white.withValues(alpha: 0.7));
    _star(canvas, Offset(size.width * 0.86, size.height * 0.20), 3.6, Colors.white.withValues(alpha: 0.5));

    // Fine grain.
    final grain = Paint()..color = Colors.white.withValues(alpha: 0.05);
    for (var i = 0; i < 36; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        rng.nextDouble() * 0.9 + 0.25,
        grain,
      );
    }
  }

  void _glow(Canvas canvas, Offset center, double radius, Color color) {
    final bounds = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(bounds),
    );
  }

  void _star(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center.translate(-radius, 0), center.translate(radius, 0), paint);
    canvas.drawLine(center.translate(0, -radius), center.translate(0, radius), paint);
  }

  @override
  bool shouldRepaint(_PrismArtPainter oldDelegate) =>
      oldDelegate.article.id != article.id || oldDelegate.artDeep != artDeep;
}