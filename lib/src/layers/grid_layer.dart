import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";

/// Horizontal lines at the value ticks, vertical lines at the time ticks —
/// including projected ones, so the grid does not stop dead at the last bar
/// (R-TIME-26). Purely decorative, so it never intercepts gestures meant for
/// the layers above it.
class GridLayer<T> extends ChartLayer<T> {
  const GridLayer({this.axis, this.color = const Color(0x1F000000)});

  /// Which lines are drawn: [Axis.horizontal] only those at the value ticks,
  /// [Axis.vertical] only those at the time ticks. Null (the default) draws
  /// both.
  final Axis? axis;

  final Color color;

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final lines = <Widget>[
      if (axis != Axis.vertical)
        for (final v in ctx.valueTicks)
          Positioned(
            left: 0,
            top: ctx.snap(ctx.yOf(v)),
            width: size.width,
            height: 1,
            child: ColoredBox(color: color),
          ),
      if (axis != Axis.horizontal) ..._timeLines(size, ctx),
    ];
    return IgnorePointer(child: Stack(children: lines));
  }

  /// A vertical line per time mark inside the view. The marks are in slot
  /// order, so the first one inside is found by bisection and the walk stops
  /// past the right edge, instead of testing every mark of the series on every
  /// build.
  Iterable<Widget> _timeLines(Size size, InteractiveChartContext ctx) sync* {
    final marks = ctx.timeTicks;
    var lo = 0;
    var hi = marks.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (ctx.xOf(marks[mid].index) < -1) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    for (var k = lo; k < marks.length; k++) {
      final x = ctx.xOf(marks[k].index);
      if (x > size.width + 1) {
        break;
      }
      yield Positioned(
        left: ctx.snap(x),
        top: 0,
        width: 1,
        height: size.height,
        child: ColoredBox(color: color),
      );
    }
  }
}
