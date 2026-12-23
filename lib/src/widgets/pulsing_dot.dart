import "package:flutter/widgets.dart";
import "package:interactive_chart/src/theme/interactive_chart_theme.dart";
import "package:interactive_chart/src/theme/chart_marker_theme.dart";

/// A solid dot with a ring that continuously expands and fades — the usual
/// "live" marker for the latest point of a streaming series.
class PulsingDot extends StatefulWidget {
  const PulsingDot({
    this.color,
    this.dotSize,
    this.pulseSize,
    this.duration,
    super.key,
  });

  /// Each of these takes the theme's when null.
  final Color? color;

  /// Diameter of the solid centre dot.
  final double? dotSize;

  /// Diameter the pulse ring grows to. This is also the widget's own size.
  final double? pulseSize;

  final Duration? duration;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  late ChartPulsingDotTheme _theme;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _theme = InteractiveChartTheme.of(context).pulsingDot;
    _pulse();
  }

  @override
  void didUpdateWidget(PulsingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pulse();
  }

  /// Starts pulsing, or restarts when the length of a pulse changed.
  void _pulse() {
    final duration = widget.duration ?? _theme.duration;
    if (_controller.duration != duration) {
      _controller
        ..duration = duration
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? _theme.color;
    final dotSize = widget.dotSize ?? _theme.dotSize;
    final pulseSize = widget.pulseSize ?? _theme.pulseSize;
    return SizedBox.square(
      dimension: pulseSize,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _theme.curve.transform(_controller.value);
          final ringSize = dotSize + (pulseSize - dotSize) * t;
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: ringSize,
                height: ringSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: _theme.pulseOpacity * (1 - t)),
                ),
              ),
              Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
            ],
          );
        },
      ),
    );
  }
}
