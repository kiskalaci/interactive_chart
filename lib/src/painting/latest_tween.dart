import "package:flutter/widgets.dart";

/// Shows [target], the live value of the newest datum, and when a tick
/// changes it in place, moves from the value on show to the new one over
/// [duration].
///
/// It animates only when the same datum ([index]) gets a new target. A new
/// datum (a new bar), no [duration], or a start or end that [lerp] cannot
/// blend (it returns its second argument then) shows the target at once.
class LatestTween<V> extends StatefulWidget {
  const LatestTween({
    required this.index,
    required this.target,
    required this.duration,
    required this.lerp,
    required this.builder,
    super.key,
  });

  /// Which datum [target] belongs to.
  final int index;
  final V target;
  final Duration? duration;

  /// The value `t` (0 to 1) of the way from `a` to `b`.
  final V Function(V a, V b, double t) lerp;
  final Widget Function(BuildContext context, V value) builder;

  /// Blends two doubles, but not through a NaN or an infinity, which have no
  /// middle: the target shows at once.
  static double lerpDouble(double a, double b, double t) =>
      a.isFinite && b.isFinite ? a + (b - a) * t : b;

  @override
  State<LatestTween<V>> createState() => _LatestTweenState<V>();
}

class _LatestTweenState<V> extends State<LatestTween<V>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );
  late V _from = widget.target;
  late V _to = widget.target;

  V get _current =>
      widget.lerp(_from, _to, Curves.easeOutCubic.transform(_controller.value));

  @override
  void didUpdateWidget(LatestTween<V> old) {
    super.didUpdateWidget(old);
    final duration = widget.duration;
    final animate =
        duration != null &&
        duration > Duration.zero &&
        widget.index == old.index &&
        widget.target != _to;
    if (animate) {
      _from = _current;
      _to = widget.target;
      _controller
        ..duration = duration
        ..forward(from: 0);
    } else if (widget.target != _to || widget.index != old.index) {
      _from = _to = widget.target;
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => widget.builder(context, _current),
  );
}
