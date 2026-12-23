import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/anchored_layout.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/theme/chart_marker_theme.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";

export "package:interactive_chart/src/theme/chart_marker_theme.dart"
    show CrosshairLineStyle;

/// What the horizontal line of a `CrosshairLayer` follows. The vertical line
/// always snaps to the centre of a slot.
enum CrosshairSnapTo {
  /// The value of the highlighted datum.
  snap,

  /// The pointer, wherever it is.
  free,
}

/// Builds the widget of one of a `CrosshairLayer`'s slots. [tickMark] is the
/// highlighted slot and [value] the value of the horizontal line, null when
/// there is no such line.
typedef CrosshairSlotBuilder =
    Widget Function(BuildContext context, TickMark tickMark, double? value);

/// Follows the highlighted slot with a vertical and a horizontal line
/// (R-INT-1/2), and places a widget at the end of each.
///
/// Every slot is empty unless given a builder, so without any only the lines
/// are drawn. `CrosshairBadge` is a ready-made label for a builder to return.
/// A slot on the side of an axis is drawn on that axis, the others in the
/// viewport. No slot takes pointer events.
///
/// Where there is no horizontal line, only [topBuilder] and [bottomBuilder] are
/// built. That is so over a projected slot when snapping (R-TIME-29).
///
/// Put this layer after others that draw on an axis, such as `PriceTagLayer`,
/// so its labels are on top.
class CrosshairLayer<T> extends ChartLayer<T> {
  const CrosshairLayer({
    this.valueOf,
    this.snapTo = CrosshairSnapTo.snap,
    this.lineColor,
    this.lineStyle,
    this.dashLength,
    this.dashGap,
    this.leftBuilder,
    this.rightBuilder,
    this.topBuilder,
    this.bottomBuilder,
  }) : assert(
         dashLength == null || dashLength > 0,
         "dashLength must be positive",
       ),
       assert(dashGap == null || dashGap >= 0, "dashGap must not be negative");

  /// The value of a datum, for [CrosshairSnapTo.snap].
  final double Function(T datum)? valueOf;
  final CrosshairSnapTo snapTo;

  /// The look of the lines. Each takes the theme's when null.
  final Color? lineColor;
  final CrosshairLineStyle? lineStyle;

  /// The length of a dash and of the space after it, in logical pixels. Only
  /// used with [CrosshairLineStyle.dashed].
  final double? dashLength;
  final double? dashGap;

  /// A builder for each end of the two lines. The one on the side of the value
  /// axis builds the value label, and the one on the side of the time axis the
  /// time label. Null shows nothing.
  final CrosshairSlotBuilder? leftBuilder;
  final CrosshairSlotBuilder? rightBuilder;
  final CrosshairSlotBuilder? topBuilder;
  final CrosshairSlotBuilder? bottomBuilder;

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
        width: ctx.theme.crosshair.lineWidth,
        height: size.height,
        child: _line(ctx),
      ),
    ];

    void place({
      required Widget? child,
      required Offset anchor,
      required Offset translation,
    }) {
      if (child != null) {
        children.add(
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: AnchoredLayoutDelegate(
                anchor: anchor,
                translation: translation,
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
          height: ctx.theme.crosshair.lineWidth,
          child: _line(ctx),
        ),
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
          child: _slot(rightBuilder, at),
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
        child: _slot(bottomBuilder, at),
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
    final child = _slot(
      ctx.valueAxisPlacement == ValueAxisPlacement.left
          ? leftBuilder
          : rightBuilder,
      at,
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
    final child = _slot(
      ctx.timeAxisPlacement == TimeAxisPlacement.top
          ? topBuilder
          : bottomBuilder,
      at,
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

    return (tickMark: tickMark, x: ctx.xOf(index), y: y, value: value);
  }

  Widget? _slot(CrosshairSlotBuilder? builder, _Reading at) => builder == null
      ? null
      : Builder(builder: (context) => builder(context, at.tickMark, at.value));

  Widget _line(InteractiveChartContext ctx) {
    final theme = ctx.theme.crosshair;
    final color = lineColor ?? theme.lineColor;
    return switch (lineStyle ?? theme.lineStyle) {
      CrosshairLineStyle.solid => ColoredBox(color: color),
      CrosshairLineStyle.dashed => CustomPaint(
        painter: DashedLinePainter(
          color: color,
          dashLength: dashLength ?? theme.dashLength,
          dashGap: dashGap ?? theme.dashGap,
          devicePixelRatio: ctx.devicePixelRatio,
        ),
      ),
    };
  }
}

/// What a [CrosshairLayer] shows: the slot, its x, and the y and value of the
/// horizontal line if there is one.
typedef _Reading = ({TickMark tickMark, double x, double? y, double? value});
