import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/anchored_layout.dart";
import "package:interactive_chart/src/painting/label_sizes.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";
import "package:interactive_chart/src/value_axis/value_ticks.dart";
import "package:interactive_chart/src/widgets/crosshair_badge.dart";

/// What the horizontal line of a `CrosshairLayer` follows. The vertical line
/// always snaps to the centre of a slot.
enum CrosshairSnapTo {
  /// The value of the highlighted datum.
  snap,

  /// The pointer, wherever it is.
  free,
}

enum CrosshairLineStyle { solid, dashed }

/// Builds the widget of one of a `CrosshairLayer`'s slots. [tickMark] is the
/// highlighted slot and [value] the value of the horizontal line, null when
/// there is no such line.
typedef CrosshairSlotBuilder =
    Widget Function(BuildContext context, TickMark tickMark, double? value);

/// Follows the highlighted slot with a vertical and a horizontal line
/// (R-INT-1/2), and places a widget at the end of each and where they cross.
///
/// A slot on the side of an axis is drawn on that axis, the others in the
/// viewport. The value axis slot ([rightBuilder], or [leftBuilder] with the
/// axis on the left) and the time axis slot ([bottomBuilder] or [topBuilder])
/// show a [CrosshairBadge] unless given a builder; the other slots are empty.
/// Without an axis, [rightBuilder] or [bottomBuilder] takes its place, inside
/// the viewport. No slot takes pointer events.
///
/// Where there is no horizontal line, only [topBuilder] and [bottomBuilder] are
/// built. That is so over a projected slot when snapping (R-TIME-29).
///
/// Put this layer after others that draw on an axis, such as `PriceTagLayer`,
/// so its labels are on top.
class CrosshairLayer<T> extends ChartLayer<T> {
  const CrosshairLayer({
    this.valueOf,
    this.timeOf,
    this.timeFormatter,
    this.snapTo = CrosshairSnapTo.snap,
    this.lineColor = const Color(0x80000000),
    this.lineStyle = CrosshairLineStyle.solid,
    this.dashLength = 4,
    this.dashGap = 3,
    this.labelStyle = const TextStyle(fontSize: 11, color: Color(0xFFFFFFFF)),
    this.labelBackground = const Color(0xFF111111),
    this.labelBorderRadius = BorderRadius.zero,
    this.leftBuilder,
    this.rightBuilder,
    this.topBuilder,
    this.bottomBuilder,
    this.centerBuilder,
  }) : assert(dashLength > 0, "dashLength must be positive"),
       assert(dashGap >= 0, "dashGap must not be negative");

  /// The value of a datum, for [CrosshairSnapTo.snap].
  final double Function(T datum)? valueOf;

  /// The time of a datum, for the default time badge.
  final DateTime Function(T datum)? timeOf;

  /// Formats the default time badge. Null uses [defaultTimeBadge].
  final String Function(DateTime time)? timeFormatter;
  final CrosshairSnapTo snapTo;
  final Color lineColor;
  final CrosshairLineStyle lineStyle;

  /// The length of a dash and of the space after it, in logical pixels. Only
  /// used with [CrosshairLineStyle.dashed].
  final double dashLength;
  final double dashGap;

  /// The look of the default badges.
  final TextStyle labelStyle;
  final Color labelBackground;
  final BorderRadius labelBorderRadius;

  final CrosshairSlotBuilder? leftBuilder;
  final CrosshairSlotBuilder? rightBuilder;
  final CrosshairSlotBuilder? topBuilder;
  final CrosshairSlotBuilder? bottomBuilder;
  final CrosshairSlotBuilder? centerBuilder;

  @override
  bool get dependsOnHighlight => true;

  @override
  bool get dependsOnPointer => snapTo == CrosshairSnapTo.free;

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final at = _read(size: size, ctx: ctx, data: data);
    if (at == null) {
      return const SizedBox.shrink();
    }
    final x = at.x;
    final y = at.y;

    final children = <Widget>[
      Positioned(
        left: ctx.snap(x),
        top: 0,
        width: 1,
        height: size.height,
        child: _line(ctx),
      ),
    ];

    void place({
      required Widget? child,
      required Offset anchor,
      required Offset translation,
      bool keepInside = true,
    }) {
      if (child != null) {
        children.add(
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: AnchoredLayoutDelegate(
                anchor: anchor,
                translation: translation,
                keepInside: keepInside,
              ),
              child: child,
            ),
          ),
        );
      }
    }

    if (y != null) {
      children.add(
        Positioned(
          left: 0,
          top: ctx.snap(y),
          width: size.width,
          height: 1,
          child: _line(ctx),
        ),
      );
      place(
        child: _slot(centerBuilder, at),
        anchor: Offset(x, y),
        translation: const Offset(-0.5, -0.5),
        keepInside: false,
      );
      if (ctx.valueAxisPlacement != ValueAxisPlacement.left) {
        place(
          child: _slot(leftBuilder, at),
          anchor: Offset(0, y),
          translation: const Offset(0, -0.5),
        );
      }
      if (ctx.valueAxisPlacement != ValueAxisPlacement.right) {
        place(
          child: ctx.valueAxisPlacement == null
              ? _valueSlot(rightBuilder, ctx: ctx, at: at)
              : _slot(rightBuilder, at),
          anchor: Offset(size.width, y),
          translation: const Offset(-1, -0.5),
        );
      }
    }
    if (ctx.timeAxisPlacement != TimeAxisPlacement.top) {
      place(
        child: _slot(topBuilder, at),
        anchor: Offset(x, 0),
        translation: const Offset(-0.5, 0),
      );
    }
    if (ctx.timeAxisPlacement != TimeAxisPlacement.bottom) {
      place(
        child: ctx.timeAxisPlacement == null
            ? _timeSlot(bottomBuilder, at: at)
            : _slot(bottomBuilder, at),
        anchor: Offset(x, size.height),
        translation: const Offset(-0.5, -1),
      );
    }

    return IgnorePointer(child: Stack(children: children));
  }

  @override
  Widget? buildValueAxisOverlay({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final at = _read(
      size: Size(ctx.viewportWidth, size.height),
      ctx: ctx,
      data: data,
    );
    final y = at?.y;
    if (at == null || y == null) {
      return null;
    }
    final child = _valueSlot(
      ctx.valueAxisPlacement == ValueAxisPlacement.left
          ? leftBuilder
          : rightBuilder,
      ctx: ctx,
      at: at,
    );
    if (child == null) {
      return null;
    }
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: ValueTagLayoutDelegate(centerY: ctx.snap(y)),
        child: child,
      ),
    );
  }

  @override
  Widget? buildTimeAxisOverlay({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final at = _read(
      size: Size(size.width, ctx.viewportHeight),
      ctx: ctx,
      data: data,
    );
    if (at == null) {
      return null;
    }
    final child = _timeSlot(
      ctx.timeAxisPlacement == TimeAxisPlacement.top
          ? topBuilder
          : bottomBuilder,
      at: at,
    );
    if (child == null) {
      return null;
    }
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: AnchoredLayoutDelegate(
          anchor: Offset(at.x, size.height / 2),
          translation: const Offset(-0.5, -0.5),
        ),
        child: child,
      ),
    );
  }

  /// Room for the default value badge at both ends of the axis, so it does not
  /// widen while the pointer moves.
  @override
  double measureValueAxisOverlayWidth({
    required InteractiveChartContext ctx,
    required List<T> data,
    required TextScaler textScaler,
  }) {
    final custom = ctx.valueAxisPlacement == ValueAxisPlacement.left
        ? leftBuilder
        : rightBuilder;
    if (custom != null) {
      return 0;
    }
    var width = 0.0;
    for (final value in [ctx.valueMin, ctx.valueMax]) {
      final label = LabelSizes.instance.of(
        text: _format(ctx, value),
        style: labelStyle,
        textScaler: textScaler,
      );
      if (label.width > width) {
        width = label.width;
      }
    }
    return width + CrosshairBadge.defaultPadding.horizontal;
  }

  /// Where the crosshair is, or null when nothing is highlighted. [size] is the
  /// viewport's.
  _Reading? _read({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final index = ctx.highlightedIndex;
    final tickMark = index == null ? null : ctx.tickMarkAt?.call(index);
    if (index == null || tickMark == null) {
      return null;
    }
    final projectedTime = ctx.highlightedProjectedTime;
    final datum = projectedTime == null && index >= 0 && index < data.length
        ? data[index]
        : null;

    double? value;
    double? y;
    final valueOf = this.valueOf;
    final pointer = ctx.pointer;
    switch (snapTo) {
      case CrosshairSnapTo.free:
        if (pointer != null && size.height > 0) {
          y = pointer.dy.clamp(0, size.height);
          value = ctx.valueOfViewportY(y);
        }
      case CrosshairSnapTo.snap:
        final read = datum == null ? null : valueOf?.call(datum);
        if (read != null && read.isFinite) {
          value = read;
          y = ctx.yOf(read);
        }
    }

    final timeOf = this.timeOf;
    return (
      tickMark: tickMark,
      x: ctx.xOf(index),
      y: y,
      value: value,
      time: projectedTime ?? (datum == null ? null : timeOf?.call(datum)),
    );
  }

  String _format(InteractiveChartContext ctx, double value) =>
      truncateToDecimals(value, valueDecimals(ctx.valueTicks));

  Widget _badge(String text) => CrosshairBadge(
    text: text,
    style: labelStyle,
    background: labelBackground,
    borderRadius: labelBorderRadius,
  );

  Widget? _slot(CrosshairSlotBuilder? builder, _Reading at) => builder == null
      ? null
      : Builder(builder: (context) => builder(context, at.tickMark, at.value));

  /// The slot of the value label: the default badge without a [builder].
  Widget? _valueSlot(
    CrosshairSlotBuilder? builder, {
    required InteractiveChartContext ctx,
    required _Reading at,
  }) {
    final value = at.value;
    return builder == null && value != null
        ? _badge(_format(ctx, value))
        : _slot(builder, at);
  }

  /// The slot of the time label: the default badge without a [builder].
  Widget? _timeSlot(CrosshairSlotBuilder? builder, {required _Reading at}) {
    final time = at.time;
    return builder == null && time != null
        ? _badge((timeFormatter ?? defaultTimeBadge)(time))
        : _slot(builder, at);
  }

  Widget _line(InteractiveChartContext ctx) => switch (lineStyle) {
    CrosshairLineStyle.solid => ColoredBox(color: lineColor),
    CrosshairLineStyle.dashed => CustomPaint(
      painter: DashedLinePainter(
        color: lineColor,
        dashLength: dashLength,
        dashGap: dashGap,
        devicePixelRatio: ctx.devicePixelRatio,
      ),
    ),
  };

  /// The default time badge (R-TIME-16: full precision of the datum). Daily
  /// or coarser bars, which sit on midnight, show the date; anything with a
  /// time of day also shows it, with seconds only when they are non-zero.
  static String defaultTimeBadge(DateTime t) {
    String two(int n) => n.toString().padLeft(2, "0");
    final date = "${t.year}-${two(t.month)}-${two(t.day)}";
    if (t.hour == 0 && t.minute == 0 && t.second == 0 && t.millisecond == 0) {
      return date;
    }
    final time = "${two(t.hour)}:${two(t.minute)}";
    return t.second == 0 ? "$date $time" : "$date $time:${two(t.second)}";
  }
}

/// What a [CrosshairLayer] shows: the slot, its x, the y and value of the
/// horizontal line if there is one, and the time for the default badge.
typedef _Reading = ({
  TickMark tickMark,
  double x,
  double? y,
  double? value,
  DateTime? time,
});
