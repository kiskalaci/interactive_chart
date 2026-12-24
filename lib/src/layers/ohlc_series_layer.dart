import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/buffered_layer.dart";
import "package:interactive_chart/src/painting/column_blocks.dart";
import "package:interactive_chart/src/painting/item_hit_region.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";

/// What one shape of an [OhlcSeriesLayer] stands for: a datum, or when zoomed
/// out past a pixel per slot, every datum of a pixel column. Its values are
/// then the first open, the highest high, the lowest low and the last close,
/// and [datum] is the last one.
class OhlcItem<T> {
  const OhlcItem({
    required this.index,
    required this.lastIndex,
    required this.datum,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });

  final int index;
  final int lastIndex;
  final T datum;
  final double open;
  final double high;
  final double low;
  final double close;
}

/// What `CandleLayer` and `OhlcLayer` share: everything but the look of a
/// shape. A subclass turns an [OhlcItem] into a shape ([shapeFor]) and paints
/// a list of them ([painterFor]).
///
/// All shapes are painted in one picture, so the cost of a frame does not
/// depend on a widget per datum. [onTap] and [onHover] still report the datum
/// under the pointer: one hit region over the layer looks it up in the painted
/// geometry, each shape answering for its whole slot column. Without either
/// callback the layer takes no pointer events.
///
/// The shapes are computed for a margin of slots beyond each edge of the view
/// and painted once; a pan that stays within that margin moves the painted
/// picture instead of painting it again (see [BufferedLayer]).
abstract class OhlcSeriesLayer<T, S extends SeriesShape> extends ChartLayer<T> {
  const OhlcSeriesLayer({
    required this.openOf,
    required this.highOf,
    required this.lowOf,
    required this.closeOf,
    this.onTap,
    this.onHover,
  });

  final double Function(T datum) openOf;
  final double Function(T datum) highOf;
  final double Function(T datum) lowOf;
  final double Function(T datum) closeOf;

  /// Fires when the datum at `index` is tapped.
  final void Function(int index)? onTap;

  /// Fires with the hovered datum's index on enter, and `null` on exit.
  final void Function(int? index)? onHover;

  /// The shape of [item], in viewport coordinates, centred on [x].
  S shapeFor({
    required InteractiveChartContext ctx,
    required OhlcItem<T> item,
    required double x,
  });

  /// Paints [shapes], on physical pixels.
  CustomPainter painterFor({
    required List<S> shapes,
    required double devicePixelRatio,
  });

  @override
  ValueRange? extentFor({
    required List<T> data,
    required int start,
    required int end,
  }) {
    double? lo, hi;
    for (var i = start; i < end; i++) {
      final l = lowOf(data[i]);
      final h = highOf(data[i]);
      if (!l.isFinite || !h.isFinite) {
        continue;
      }
      lo = lo == null ? l : math.min(lo, l);
      hi = hi == null ? h : math.max(hi, h);
    }
    if (lo == null || hi == null) {
      return null;
    }
    return (lo, hi);
  }

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final interactive = onTap != null || onHover != null;
    // A hit column is a slot wide, or a pixel when one shape stands for the
    // slots of a whole pixel column.
    final columnWidth = math.max<double>(1, ctx.slotExtent);
    return BufferedLayer<_Content<S>>(
      ctx: ctx,
      cacheKey: (
        this,
        ctx.dataRevision,
        ctx.slotExtent,
        ctx.valueMin,
        ctx.valueMax,
        size.height,
      ),
      compute: (start, end) {
        final shapes = _shapes(ctx: ctx, data: data, start: start, end: end);
        return (
          shapes: shapes,
          // Each shape answers for its whole slot column, top to bottom.
          columns: interactive
              ? [
                  for (final s in shapes)
                    Rect.fromLTWH(
                      s.wick.center.dx - columnWidth / 2,
                      0,
                      columnWidth,
                      size.height,
                    ),
                ]
              : const <Rect>[],
        );
      },
      paintersOf: (content) => [
        (
          key: null,
          painter: painterFor(
            shapes: content.shapes,
            devicePixelRatio: ctx.devicePixelRatio,
          ),
        ),
      ],
      overlay: interactive
          ? (content, shift) => ItemHitRegion(
              resolve: (p) => switch (topmostRectAt(
                rects: content.columns,
                point: p.translate(-shift, 0),
                maxWidth: columnWidth,
              )) {
                final k? => _indexIn(ctx: ctx, shape: content.shapes[k], p: p),
                null => null,
              },
              onTap: onTap,
              onHover: onHover,
            )
          : null,
    );
  }

  /// The datum under [p] (viewport coordinates) within [shape]: the shape's
  /// own, or when it stands for several, the slot under the pointer.
  static int _indexIn({
    required InteractiveChartContext ctx,
    required SeriesShape shape,
    required Offset p,
  }) => shape.lastIndex == shape.index
      ? shape.index
      : ctx.indexAtViewportX(p.dx).clamp(shape.index, shape.lastIndex);

  /// The shapes of the data in `[start, end)`, in viewport coordinates at the
  /// current scroll offset. A datum with any non-finite field is left out.
  ///
  /// Below a pixel per slot (level of detail), one shape per pixel column of
  /// content, standing for every datum in it. Columns are counted in content
  /// pixels, so they do not shift while panning. Drawing each datum there
  /// would cost as much and only overdraw.
  List<S> _shapes({
    required InteractiveChartContext ctx,
    required List<T> data,
    required int start,
    required int end,
  }) {
    if (ctx.slotExtent < 1) {
      final columns = ctx
          .cached(
            (this, #columns),
            () => ColumnBlocks<OhlcItem<T>>(
              slotCount: data.length,
              summarize: (a, b) => _itemOf(data: data, start: a, end: b),
            ),
          )
          .over(start: start, end: end, slotExtent: ctx.slotExtent);
      return [
        for (final item in columns)
          if (item != null)
            shapeFor(
              ctx: ctx,
              item: item,
              x:
                  (item.index * ctx.slotExtent).floor() -
                  ctx.snappedScrollOffset +
                  0.5,
            ),
      ];
    }
    return [
      for (var i = start; i < end && i < data.length; i++)
        if (_itemOf(data: data, start: i, end: i + 1) case final item?)
          shapeFor(ctx: ctx, item: item, x: ctx.xOf(i)),
    ];
  }

  /// The data in `[start, end)` as one item, or null if none can be drawn.
  OhlcItem<T>? _itemOf({
    required List<T> data,
    required int start,
    required int end,
  }) {
    var first = -1, last = -1;
    var o = 0.0, h = 0.0, l = 0.0, c = 0.0;
    for (var i = start; i < end; i++) {
      final datum = data[i];
      final open = openOf(datum);
      final high = highOf(datum);
      final low = lowOf(datum);
      final close = closeOf(datum);
      if (!open.isFinite ||
          !high.isFinite ||
          !low.isFinite ||
          !close.isFinite) {
        continue;
      }
      if (first < 0) {
        first = i;
        o = open;
        h = high;
        l = low;
      } else {
        h = math.max(h, high);
        l = math.min(l, low);
      }
      last = i;
      c = close;
    }
    return first < 0
        ? null
        : OhlcItem(
            index: first,
            lastIndex: last,
            datum: data[last],
            open: o,
            high: h,
            low: l,
            close: c,
          );
  }
}

/// An [OhlcSeriesLayer]'s computed content: the shapes, and their hit columns
/// when the layer has callbacks.
typedef _Content<S> = ({List<S> shapes, List<Rect> columns});
