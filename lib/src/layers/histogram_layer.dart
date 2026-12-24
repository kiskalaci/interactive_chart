import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/buffered_layer.dart";
import "package:interactive_chart/src/painting/column_blocks.dart";
import "package:interactive_chart/src/painting/item_hit_region.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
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
    this.color = const Color(0x803B82F6),
    this.colorOf,
    this.heightFraction = 0.22,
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

  /// How tall the strip is, as a fraction of the viewport's height. Autoscale
  /// keeps that much free, whether or not there are bars in view, so the other
  /// series do not jump while panning.
  final double heightFraction;
  final void Function(int index)? onTap;
  final void Function(int? index)? onHover;

  @override
  double get reservedBottomFraction => heightFraction;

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
  /// Below a pixel per slot, one 1 px bar per pixel column of content, as tall
  /// as the tallest bar in it, standing for all of them.
  _Bars _bars({
    required InteractiveChartContext ctx,
    required List<T> data,
    required int start,
    required int end,
    required double barWidth,
    required double stripHeight,
    required double localMax,
    required double bottom,
  }) {
    final rects = <Rect>[];
    final indices = <int>[];
    final lastIndices = <int>[];
    final colorOf = this.colorOf;
    final colors = colorOf == null ? null : <Color>[];

    void add(_Bar? bar, {required double left}) {
      if (bar == null) {
        return;
      }
      final barHeight = stripHeight * (bar.value / localMax);
      rects.add(Rect.fromLTWH(left, bottom - barHeight, barWidth, barHeight));
      indices.add(bar.first);
      lastIndices.add(bar.last);
      if (colorOf != null) {
        colors?.add(colorOf(data[bar.tallest]));
      }
    }

    if (ctx.slotExtent < 1) {
      final columns = ctx
          .cached(
            (this, #columns),
            () => ColumnBlocks<_Bar>(
              slotCount: data.length,
              summarize: (a, b) => _barOf(data: data, start: a, end: b),
            ),
          )
          .over(start: start, end: end, slotExtent: ctx.slotExtent);
      for (final bar in columns) {
        final column = ((bar?.first ?? 0) * ctx.slotExtent).floor();
        add(bar, left: column - ctx.snappedScrollOffset);
      }
    } else {
      for (var i = start; i < end && i < data.length; i++) {
        add(
          _barOf(data: data, start: i, end: i + 1),
          left: ctx.xOf(i) - barWidth / 2,
        );
      }
    }
    return (
      rects: rects,
      indices: indices,
      lastIndices: lastIndices,
      colors: colors,
    );
  }

  /// The data in `[start, end)` as one bar, or null if none can be drawn.
  _Bar? _barOf({required List<T> data, required int start, required int end}) {
    var first = -1, last = -1, tallest = -1;
    var value = 0.0;
    for (var i = start; i < end; i++) {
      final v = valueOf(data[i]);
      if (v.isNaN || v.isInfinite || v <= 0) {
        continue;
      }
      if (first < 0) {
        first = i;
      }
      if (v > value) {
        value = v;
        tallest = i;
      }
      last = i;
    }
    return first < 0
        ? null
        : _Bar(first: first, last: last, tallest: tallest, value: value);
  }
}

/// A bar that stands for the data from index [first] to [last]: as tall as the
/// one at [tallest], whose value is [value].
class _Bar {
  const _Bar({
    required this.first,
    required this.last,
    required this.tallest,
    required this.value,
  });

  final int first;
  final int last;
  final int tallest;
  final double value;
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
