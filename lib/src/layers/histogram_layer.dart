import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/buffered_layer.dart";
import "package:interactive_chart/src/painting/item_hit_region.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";
import "package:interactive_chart/src/value_axis/block_extents.dart";

/// A non-negative magnitude series (volume) drawn in its own bottom strip of
/// the viewport, scaled to its own visible max. Opts out of autoscale by
/// default (R-SCALE-9) — a volume histogram must not compress the price
/// scale). A true stacked sub-pane (R-LAYOUT-4) is out of scope for this POC;
/// this is a fixed-fraction overlay strip instead. The bars are painted in
/// one picture; [onTap] and [onHover] report the bar under the pointer
/// through one hit region over the layer. A bar of zero or less is not drawn.
/// Like `CandleLayer`, the bars are computed for a margin beyond the view, so
/// a pan within it moves the painted bars instead of painting them again.
/// Zoomed out past a pixel per slot, each pixel column gets one bar as tall
/// as the tallest bar in it, in that bar's colour.
class HistogramLayer<T> extends ChartLayer<T> {
  const HistogramLayer({
    required this.valueOf,
    this.color = const Color(0x803B82F6),
    this.colorOf,
    this.heightFraction = 0.22,
    this.contributesToExtent = false,
    this.onTap,
    this.onHover,
  }) : assert(
         color != null || colorOf != null,
         "without a color, the bars need a colorOf",
       );

  final double Function(T datum) valueOf;

  /// Colour of the stripe along the top of the strip, drawn at 30 % opacity,
  /// and of every bar when [colorOf] is null. Pass null to leave the stripe
  /// out; the bars then need a [colorOf].
  final Color? color;

  /// The colour of a datum's bar, e.g. `upDownColor` for green and red volume
  /// bars. Null (the default) paints every bar in [color].
  final Color Function(T datum)? colorOf;
  final double heightFraction;

  /// Whether autoscale makes room for the bars' values on the value axis: the
  /// visible range then includes 0 and the tallest visible bar's value.
  ///
  /// False by default, because a histogram usually has another unit than the
  /// axis: volumes in the thousands would squash prices around 100 into a flat
  /// line. Set it to true when the values belong on the axis, for example when
  /// the histogram is the chart's only series.
  ///
  /// It only affects the axis. The bars are always scaled to the tallest
  /// visible one and drawn in the bottom strip, so their height does not line
  /// up with the axis labels either way.
  final bool contributesToExtent;
  final void Function(int index)? onTap;
  final void Function(int? index)? onHover;

  @override
  ValueRange? extentFor({
    required List<T> data,
    required int start,
    required int end,
  }) {
    if (!contributesToExtent) {
      return null;
    }
    final hi = _rangeOf(data: data, start: start, end: end)?.$2;
    return hi == null ? null : (0, hi);
  }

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

    final stripHeight = size.height * heightFraction;
    final stripTop = size.height - stripHeight;
    final barWidth = math.max(1, ctx.slotExtent * 0.7).toDouble();
    final columns = ctx.slotExtent < 1;

    final interactive = onTap != null || onHover != null;
    final color = this.color;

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
                  // Only read without a colorOf, and then it is not null.
                  color: color ?? const Color(0x00000000),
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
        if (color != null)
          Positioned(
            left: 0,
            top: ctx.snap(stripTop),
            width: size.width,
            height: 1,
            child: ColoredBox(color: color.withValues(alpha: 0.3)),
          ),
      ],
    );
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
    final colorOf = this.colorOf;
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
        colors?.add(colorOf(data[colorIndex]));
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
