import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// A card that flips around its Y axis like a playing card.
///
/// Tap to flip. The flip is driven by a spring, so it settles with a small
/// natural overshoot, and a perspective transform gives it real depth: the
/// card lifts toward the viewer mid-flip and its shadow shifts with the turn.
/// The front sizes the card; the back is stretched to match.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    this.radius = AppRadius.card,
    this.frontColor = AppColors.surface,
    this.backGradient,
    this.perspective = 0.0012,
    this.haptics = true,
  });

  final Widget front;
  final Widget back;
  final double radius;
  final Color frontColor;

  /// Back face fill. Defaults to the brand gradient.
  final Gradient? backGradient;

  /// Perspective strength (the m34 entry). Higher is more dramatic.
  final double perspective;
  final bool haptics;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  // 0 = front, 1 = back. The spring may overshoot slightly past either end.
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  bool _showBack = false;

  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 150,
    damping: 17,
  );

  void _flip() {
    if (widget.haptics) HapticFeedback.selectionClick();
    _showBack = !_showBack;
    final target = _showBack ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = target;
      return;
    }
    _c.animateWith(SpringSimulation(_spring, _c.value, target, _c.velocity));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(widget.radius);

    return Semantics(
      button: true,
      label: _showBack ? 'Show summary' : 'Show details',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _flip,
        // The faces are static, so build them once and only re-transform.
        child: AnimatedBuilder(
          animation: _c,
          child: RepaintBoundary(
            child: _Faces(
              front: widget.front,
              back: widget.back,
              frontColor: widget.frontColor,
              backGradient:
                  widget.backGradient ??
                  LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.gradientStart, AppColors.gradientEnd],
                  ),
              radius: radius,
              progress: _c,
            ),
          ),
          builder: (context, child) {
            final t = _c.value;
            final angle = t * math.pi;
            // 0 at rest, 1 when edge-on.
            final edge = math.sin(angle.clamp(0.0, math.pi)).abs();
            final lift = reduced ? 0.0 : edge;

            final m = Matrix4.identity()
              ..setEntry(3, 2, widget.perspective)
              ..rotateY(angle)
              ..scaleByDouble(1 + 0.06 * lift, 1 + 0.06 * lift, 1, 1);

            return Transform(
              alignment: Alignment.center,
              transform: m,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF3A2A05)
                          .withValues(alpha: 0.07 + 0.12 * lift),
                      blurRadius: 18 + 16 * lift,
                      offset: Offset(-math.sin(angle) * 10, 6 + 8 * lift),
                    ),
                  ],
                ),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Faces extends StatelessWidget {
  const _Faces({
    required this.front,
    required this.back,
    required this.frontColor,
    required this.backGradient,
    required this.radius,
    required this.progress,
  });

  final Widget front;
  final Widget back;
  final Color frontColor;
  final Gradient backGradient;
  final BorderRadius radius;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        // Past the halfway point the back face is the one facing us.
        final showFront = progress.value < 0.5;
        return Stack(
          children: [
            // Always laid out so the card keeps its size; only painted when
            // facing the viewer.
            Visibility(
              visible: showFront,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _face(color: frontColor, child: front),
            ),
            if (!showFront)
              Positioned.fill(
                child: Transform(
                  alignment: Alignment.center,
                  // Pre-rotate so the back isn't mirrored.
                  transform: Matrix4.rotationY(math.pi),
                  child: _face(gradient: backGradient, child: back),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _face({Color? color, Gradient? gradient, required Widget child}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        gradient: gradient,
        borderRadius: radius,
      ),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}
