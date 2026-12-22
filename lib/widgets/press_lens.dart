import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Tactile press wrapper: a soft jelly squash on touch-down, a spring settle
/// with slight overshoot on release, and a lens-like specular highlight that
/// follows the finger across the glass surface.
class PressLens extends StatefulWidget {
  const PressLens({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = 28,
    this.enableHaptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double borderRadius;
  final bool enableHaptic;
  final String? semanticLabel;

  @override
  State<PressLens> createState() => _PressLensState();
}

class _PressLensState extends State<PressLens> with TickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(vsync: this, value: 0);
  final ValueNotifier<Offset?> _finger = ValueNotifier<Offset?>(null);
  Size _size = Size.zero;

  @override
  void dispose() {
    _press.dispose();
    _finger.dispose();
    super.dispose();
  }

  void _handleDown(PointerDownEvent event) {
    final box = context.findRenderObject() as RenderBox?;
    if (box != null) {
      _size = box.size;
      final local = event.localPosition;
      _finger.value = Offset(
        _size.width == 0 ? 0.5 : (local.dx / _size.width).clamp(0.0, 1.0),
        _size.height == 0 ? 0.5 : (local.dy / _size.height).clamp(0.0, 1.0),
      );
    }
    _press.animateTo(
      1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleMove(PointerMoveEvent event) {
    if (_size.isEmpty) return;
    final local = event.localPosition;
    _finger.value = Offset(
      (local.dx / _size.width).clamp(0.0, 1.0),
      (local.dy / _size.height).clamp(0.0, 1.0),
    );
  }

  void _release() {
    if (!mounted) return;
    _press.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 360, damping: 18),
        _press.value,
        0,
        _press.velocity.clamp(-8.0, 8.0),
      ),
    );
  }

  void _handleTap() {
    if (widget.enableHaptic) HapticFeedback.selectionClick();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: Listener(
        onPointerDown: enabled ? _handleDown : null,
        onPointerMove: enabled ? _handleMove : null,
        onPointerUp: enabled ? (_) => _release() : null,
        onPointerCancel: enabled ? (_) => _release() : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap == null ? null : _handleTap,
          onLongPress: widget.onLongPress,
          child: AnimatedBuilder(
            animation: Listenable.merge([_press, _finger]),
            builder: (context, child) {
              final v = _press.value.clamp(0.0, 1.25).toDouble();
              final scale = 1.0 - 0.018 * v;
              final lift = -2.4 * v;
              final pos = _finger.value;
              return Transform.translate(
                offset: Offset(0, lift),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: Stack(
                    fit: StackFit.passthrough,
                    children: [
                      child!,
                      if (pos != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: (v * 0.95).clamp(0.0, 1.0),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(widget.borderRadius),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      center: Alignment(pos.dx * 2 - 1, pos.dy * 2 - 1),
                                      radius: 0.95,
                                      colors: [
                                        Colors.white.withValues(alpha: 0.20),
                                        Colors.white.withValues(alpha: 0.06),
                                        Colors.white.withValues(alpha: 0.0),
                                      ],
                                      stops: const [0.0, 0.38, 1.0],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}