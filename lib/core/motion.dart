import 'package:flutter/material.dart';

/// Shared motion language for the whole app: one set of durations and curves,
/// plus a few small reusable widgets. Everything here respects the system
/// "reduce motion" setting.
class Motion {
  static const fast = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 520);

  /// Decelerates into place; the default for things entering the screen.
  static const enter = Curves.easeOutCubic;

  /// Gentle overshoot for playful confirmations.
  static const bounce = Curves.easeOutBack;
}

bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// Fades and slides its child up the first time it is built.
///
/// Give list items their [index] to stagger them. Inside a lazy list this
/// doubles as a scroll-triggered reveal, because items are only built (and so
/// only animate) as they approach the viewport.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 18,
    this.duration = Motion.slow,
    this.stagger = const Duration(milliseconds: 55),
    this.maxStagger = 6,
  });

  final Widget child;

  /// Position in the list; each step delays the entrance a little.
  final int index;

  /// Distance, in logical pixels, the child travels upward.
  final double offset;
  final Duration duration;
  final Duration stagger;

  /// Items beyond this index share the longest delay, so long lists never
  /// make the user wait.
  final int maxStagger;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final delay = widget.stagger * widget.index.clamp(0, widget.maxStagger);
    final total = widget.duration + delay;
    _c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: Motion.enter,
      ),
    );
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * widget.offset),
          child: child,
        ),
      ),
    );
  }
}

/// Shrinks its child slightly while a finger is down, then springs back.
/// It only listens to raw pointers, so it never steals taps from the child.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 0.97,
  });

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (!widget.enabled || _down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || reduceMotion(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: _down ? Motion.fast : Motion.base,
        curve: _down ? Curves.easeOut : Motion.bounce,
        child: widget.child,
      ),
    );
  }
}

/// Counts up from zero to [value] when first shown, and glides between
/// values afterwards. [format] turns the in-between number into text.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.duration = const Duration(milliseconds: 900),
  });

  final double value;
  final String Function(double) format;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return Text(format(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(format(v), style: style),
    );
  }
}

/// Page transition for Android and other non-iOS platforms: the new page
/// fades and rises a little while the page underneath eases back. iOS keeps
/// the native swipe-back slide.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Motion.enter);
    final under = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeInOutCubic,
    );

    return FadeTransition(
      opacity: Tween<double>(begin: 0, end: 1).animate(curved),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          // The outgoing page recedes slightly as the next one arrives.
          scale: Tween<double>(begin: 1, end: 0.96).animate(under),
          child: child,
        ),
      ),
    );
  }
}
