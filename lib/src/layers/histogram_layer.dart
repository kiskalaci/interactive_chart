import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/buffered_layer.dart";
import "package:interactive_chart/src/painting/item_hit_region.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/theme/interactive_chart_theme_data.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";
import "package:interactive_chart/src/value_axis/block_extents.dart";

/// A non-negative magnitude series (volume) drawn in its own bottom strip of
/// the viewport, scaled to its own visible max. Its values never affect
/// autoscale (R-SCALE-9), but its strip does: while autoscale is on, the other
/// series are scaled to stay above it. A true stacked sub-pane (R-LAYOUT-4) is
/// out of scope for this POC. The bars are painted in
/// one picture; [onTap] and [onHover] report the bar under the pointer
/// through one hit region over the layer. A bar of zero or less is not drawn.
/// Like `CandleLayer`, the bars are computed for a margin beyond the view, so
/// a pan within it moves the painted bars instead of painting them again.
/// Zoomed out past a pixel per slot, each pixel column gets one bar as tall
/// as the tallest bar in it, in that bar's colour.
class HistogramLayer<T> extends ChartLayer<T> {
  const HistogramLayer({
    required this.valueOf,
    this.color,
    this.colorOf,
    this.isUp,
    this.heightFraction,
    this.showStripe,
    this.onTap,
    this.onHover,
  });

  final double Function(T datum) valueOf;

  /// Colour of the stripe along the top of the strip, and of every bar when
  /// neither [colorOf] nor [isUp] is given. Null takes the theme's.
  final Color? color;

  /// The colour of a datum's bar. Null (the default) takes [isUp], then
  /// [color], then the theme's resolver and colour.
  final Color Function(T datum)? colorOf;

  /// Whether a datum went up, to paint its bar in the theme's up or down
  /// colour, e.g. green and red volume bars.
  final bool Function(T datum)? isUp;

  /// How tall the strip is, as a fraction of the viewport's height. Autoscale
  /// keeps that much free, whether or not there are bars in view, so the other
  /// series do not jump while panning. Null takes the theme's.
  final double? heightFraction;

  /// Whether a line is drawn along the top of the strip. Null takes the
  /// theme's.
  final bool? showStripe;
  final void Function(int index)? onTap;
  final void Function(int? index)? onHover;

  @override
  double reservedBottomFractionFor(InteractiveChartThemeData theme) =>
      heightFraction ?? theme.histogram.heightFraction;

  /// The lowest and highest finite value in `[start, end)`.
  ValueRange? _rangeOf({
    required List<T> data,
    required int start,
    required int end,
  }) {
    double? lo, hi;
    for (var i = start; i < end; i++) {
      final v = valueOf(data[i]);
      if (v.isNaN || v.isInfinite) {
        continue;
      }
      lo = lo == null ? v : math.min(lo, v);
      hi = hi == null ? v : math.max(hi, v);
    }
    return lo == null || hi == null ? null : (lo, hi);
  }

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    // Cached per block, so a wide zoomed-out view does not rescan every bar
    // on each frame.
    final visible = ctx
        .cached((
          this,
          #histogramRange,
        ), () => BlockExtents((a, b) => _rangeOf(data: data, start: a, end: b)))
        .over(ctx.visibleStart, math.min(ctx.visibleEnd, data.length));
    final localMax = math.max<double>(0, visible?.$2 ?? 0);
    if (localMax <= 0) {
      return const SizedBox.shrink();
    }

    final theme = ctx.theme.histogram;
    final stripHeight = size.height * reservedBottomFractionFor(ctx.theme);
    final stripTop = size.height - stripHeight;
    final barWidth = math.max<double>(
      theme.minBarWidth,
      ctx.slotExtent * theme.barWidthRatio,
    );
    final columns = ctx.slotExtent < 1;

    final interactive = onTap != null || onHover != null;
    final color = this.color ?? theme.color;

    return Stack(
      children: [
        Positioned.fill(
          child: BufferedLayer<_Bars>(
            ctx: ctx,
            // The bars are scaled to the visible maximum, so it is part of
            // the key: a pan that changes it recomputes them.
            cacheKey: (
              this,
              ctx.dataRevision,
              ctx.slotExtent,
              localMax,
              size.height,
            ),
            compute: (start, end) => _bars(
              ctx: ctx,
              data: data,
              start: start,
              end: end,
              barWidth: barWidth,
              stripHeight: stripHeight,
              localMax: localMax,
              bottom: size.height,
              columns: columns,
            ),
            paintersOf: (content) => [
              (
                key: null,
                painter: BarPainter(
                  bars: content.rects,
                  color: color,
                  colors: content.colors,
                  devicePixelRatio: ctx.devicePixelRatio,
                ),
              ),
            ],
            overlay: interactive
                ? (content, shift) => ItemHitRegion(
                    resolve: (p) => switch (topmostRectAt(
                      rects: content.rects,
                      point: p.translate(-shift, 0),
                      maxWidth: barWidth,
                    )) {
                      final k? =>
                        content.lastIndices[k] == content.indices[k]
                            ? content.indices[k]
                            : ctx
                                  .indexAtViewportX(p.dx)
                                  .clamp(
                                    content.indices[k],
                                    content.lastIndices[k],
                                  ),
                      null => null,
                    },
                    onTap: onTap,
                    onHover: onHover,
                  )
                : null,
          ),
        ),
        // A stripe, so the strip reads as its own region.
        if (showStripe ?? theme.showStripe)
          Positioned(
            left: 0,
            top: ctx.snap(stripTop),
            width: size.width,
            height: theme.stripeWidth,
            child: ColoredBox(
              color: color.withValues(alpha: theme.stripeOpacity),
            ),
          ),
      ],
    );
  }

  /// The colour of each bar, or null when they all have the same one.
  Color Function(T datum, double value)? _barColor(
    InteractiveChartContext ctx,
  ) {
    final theme = ctx.theme.histogram;
    final colorOf = this.colorOf;
    if (colorOf != null) {
      return (datum, _) => colorOf(datum);
    }
    final isUp = this.isUp;
    if (isUp != null) {
      return (datum, _) => isUp(datum) ? theme.upColor : theme.downColor;
    }
    final resolver = theme.colorResolver;
    return color != null || resolver == null
        ? null
        : (_, value) => resolver(value);
  }

  /// The bars of `[start, end)`, in viewport coordinates at the current
  /// scroll offset. A bar of zero or less, or not a number, is left out.
  ///
  /// With [columns] (below a pixel per slot), one 1 px bar per pixel column of
  /// content, as tall as the tallest bar in it, standing for all of them.
  _Bars _bars({
    required InteractiveChartContext ctx,
    required List<T> data,
    required int start,
    required int end,
    required double barWidth,
    required double stripHeight,
    required double localMax,
    required double bottom,
    required bool columns,
  }) {
    final rects = <Rect>[];
    final indices = <int>[];
    final lastIndices = <int>[];
    final colorOf = _barColor(ctx);
    final colors = colorOf == null ? null : <Color>[];
    int? column;
    var tallest = 0.0;
    var tallestIndex = 0;

    void add({
      required double left,
      required double width,
      required double v,
      required int colorIndex,
      required int first,
      required int last,
    }) {
      final barHeight = stripHeight * (v / localMax);
      rects.add(Rect.fromLTWH(left, bottom - barHeight, width, barHeight));
      indices.add(first);
      lastIndices.add(last);
      if (colorOf != null) {
        colors?.add(colorOf(data[colorIndex], v));
      }
    }

    var first = 0, last = 0;
    for (var i = start; i < end && i < data.length; i++) {
      final v = valueOf(data[i]);
      if (v.isNaN || v.isInfinite || v <= 0) {
        continue;
      }
      if (!columns) {
        add(
          left: ctx.xOf(i) - barWidth / 2,
          width: barWidth,
          v: v,
          colorIndex: i,
          first: i,
          last: i,
        );
        continue;
      }
      final col = (i * ctx.slotExtent).floor();
      if (col != column) {
        if (column != null) {
          add(
            left: column - ctx.snappedScrollOffset,
            width: 1,
            v: tallest,
            colorIndex: tallestIndex,
            first: first,
            last: last,
          );
        }
        column = col;
        first = i;
        tallest = v;
        tallestIndex = i;
      } else if (v > tallest) {
        tallest = v;
        tallestIndex = i;
      }
      last = i;
    }
    if (column != null) {
      add(
        left: column - ctx.snappedScrollOffset,
        width: 1,
        v: tallest,
        colorIndex: tallestIndex,
        first: first,
        last: last,
      );
    }
    return (
      rects: rects,
      indices: indices,
      lastIndices: lastIndices,
      colors: colors,
    );
  }
}

/// A [HistogramLayer]'s computed content: the bars, and the first and last
/// index each stands for (the same unless zoomed out past a pixel per slot),
/// and their colours when the layer has a resolver.
typedef _Bars = ({
  List<Rect> rects,
  List<int> indices,
  List<int> lastIndices,
  List<Color>? colors,
});
