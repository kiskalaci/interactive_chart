import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/buffered_layer.dart";
import "package:interactive_chart/src/painting/item_hit_region.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/painting/up_down_color.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";

/// R-LAYER-4: body from open/close, wick from low/high, up/down colours,
/// configurable body-to-slot width ratio and minimum body width, and
/// degrades to a 1px line when `slotExtent < 2`.
///
/// All candles are painted in one picture ([CandlePainter]), so the cost of a
/// frame does not depend on a widget per candle. [onTap] and [onHover] still
/// report the candle under the pointer: one hit region over the layer looks
/// it up in the painted geometry, each candle answering for its whole slot
/// column. Without either callback the layer takes no pointer events.
///
/// The candles are computed for a margin of slots beyond each edge of the
/// view and painted once; a pan that stays within that margin moves the
/// painted picture instead of painting it again (see [BufferedLayer]).
///
/// Zoomed out past a pixel per slot (a `minSlotExtent` below 1), the candles
/// of each pixel column are merged into one: first open, highest high, lowest
/// low, last close. A tap or hover still reports the slot under the pointer.
class CandleLayer<T> extends ChartLayer<T> {
  const CandleLayer({
    required this.openOf,
    required this.highOf,
    required this.lowOf,
    required this.closeOf,
    this.colorOf,
    this.colorOfStem,
    this.bodyWidthRatio = 0.7,
    this.minBodyWidth = 1,
    this.onTap,
    this.onHover,
  });

  final double Function(T datum) openOf;
  final double Function(T datum) highOf;
  final double Function(T datum) lowOf;
  final double Function(T datum) closeOf;

  /// The colour of a datum's candle body. Null (the default) is green when
  /// it closed at or above its open and red otherwise.
  ///
  /// Zoomed out past a pixel per slot, where one candle stands for several,
  /// it is asked for the last of them. The default colours such a candle by
  /// its first open and last close.
  final Color Function(T datum)? colorOf;

  /// The colour of a datum's stem: the wick, the thin line from its low to its
  /// high. Null (the default) is grey.
  ///
  /// Like [colorOf], it is asked for the last datum of a candle that stands
  /// for several.
  final Color Function(T datum)? colorOfStem;

  final double bodyWidthRatio;
  final double minBodyWidth;

  /// Fires when the candle at `index` is tapped.
  final void Function(int index)? onTap;

  /// Fires with the hovered candle's index on enter, and `null` on exit.
  final void Function(int? index)? onHover;

  static bool isGap(double v) => v.isNaN || v.isInfinite;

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
      if (isGap(l) || isGap(h)) {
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
    final slotExtent = ctx.slotExtent;
    // A hit column is a slot wide, or a pixel when one candle stands for the
    // slots of a whole pixel column.
    final columnWidth = math.max<double>(1, slotExtent);
    return BufferedLayer<_Candles>(
      ctx: ctx,
      cacheKey: (
        this,
        ctx.dataRevision,
        slotExtent,
        ctx.valueMin,
        ctx.valueMax,
        size.height,
      ),
      compute: (start, end) {
        final effectiveShapes = slotExtent < 1
            ? columnShapes(ctx: ctx, data: data, start: start, end: end)
            : shapes(ctx: ctx, data: data, start: start, end: end);
        return (
          shapes: effectiveShapes,
          // Each candle answers for its whole slot column, top to bottom.
          columns: interactive
              ? [
                  for (final c in effectiveShapes)
                    Rect.fromLTWH(
                      c.wick.center.dx - columnWidth / 2,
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
          painter: CandlePainter(
            candles: content.shapes,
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
                final k? => _indexIn(ctx: ctx, candle: content.shapes[k], p: p),
                null => null,
              },
              onTap: onTap,
              onHover: onHover,
            )
          : null,
    );
  }

  Color _stemColorFor(T datum) => colorOfStem?.call(datum) ?? defaultStemColor;

  /// The colour of the body of [datum], drawn from [open] to [close].
  Color _colorFor(T datum, {required double open, required double close}) =>
      colorOf?.call(datum) ??
      (close >= open ? defaultUpColor : defaultDownColor);

  /// The datum under [p] (viewport coordinates) within [candle]: the candle's
  /// own, or when it stands for several, the slot under the pointer.
  static int _indexIn({
    required InteractiveChartContext ctx,
    required CandleShape candle,
    required Offset p,
  }) => candle.lastIndex == candle.index
      ? candle.index
      : ctx.indexAtViewportX(p.dx).clamp(candle.index, candle.lastIndex);

  /// Below a pixel per slot (level of detail), one candle per pixel
  /// column of content, standing for every candle in it: the first open, the
  /// highest high, the lowest low and the last close, and coloured by those
  /// unless [colorOf] is set.
  /// Columns are counted in content pixels, so they do not shift while
  /// panning. Drawing each candle there would cost as much and only overdraw.
  List<CandleShape> columnShapes({
    required InteractiveChartContext ctx,
    required List<T> data,
    required int start,
    required int end,
  }) {
    final candles = <CandleShape>[];
    int? column;
    var first = 0, last = 0;
    var o = 0.0, h = 0.0, l = 0.0, c = 0.0;

    void flush() {
      final col = column;
      if (col == null) {
        return;
      }
      final left = col - ctx.snappedScrollOffset;
      final yHigh = ctx.yOf(h);
      final yOpen = ctx.yOf(o);
      final yClose = ctx.yOf(c);
      candles.add(
        CandleShape(
          index: first,
          lastIndex: last,
          color: _colorFor(data[last], open: o, close: c),
          stemColor: _stemColorFor(data[last]),
          wick: Rect.fromLTWH(left, yHigh, 1, math.max(0, ctx.yOf(l) - yHigh)),
          body: Rect.fromLTWH(
            left,
            math.min(yOpen, yClose),
            1,
            math.max(1, (yOpen - yClose).abs()),
          ),
        ),
      );
    }

    for (var i = start; i < end && i < data.length; i++) {
      final datum = data[i];
      final open = openOf(datum);
      final high = highOf(datum);
      final low = lowOf(datum);
      final close = closeOf(datum);
      if (isGap(open) || isGap(high) || isGap(low) || isGap(close)) {
        continue;
      }
      final col = (i * ctx.slotExtent).floor();
      if (col != column) {
        flush();
        column = col;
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
    flush();
    return candles;
  }

  /// The geometry of the candles in `[start, end)`, in viewport coordinates
  /// at the current scroll offset. A candle with any non-finite field is left
  /// out.
  List<CandleShape> shapes({
    required InteractiveChartContext ctx,
    required List<T> data,
    required int start,
    required int end,
  }) {
    final bodyWidth = math.max(minBodyWidth, ctx.slotExtent * bodyWidthRatio);
    final thin = ctx.slotExtent < 2;
    final candles = <CandleShape>[];

    for (var i = start; i < end && i < data.length; i++) {
      final datum = data[i];
      final o = openOf(datum);
      final h = highOf(datum);
      final l = lowOf(datum);
      final c = closeOf(datum);
      if (isGap(o) || isGap(h) || isGap(l) || isGap(c)) {
        continue;
      }

      final x = ctx.xOf(i);
      final yHigh = ctx.yOf(h);
      final yLow = ctx.yOf(l);
      final yOpen = ctx.yOf(o);
      final yClose = ctx.yOf(c);
      final top = math.min(yOpen, yClose);
      final bottom = math.max(math.max(yOpen, yClose), top + 1);

      candles.add(
        CandleShape(
          index: i,
          color: _colorFor(datum, open: o, close: c),
          stemColor: _stemColorFor(datum),
          wick: Rect.fromLTWH(x - 0.5, yHigh, 1, math.max(0, yLow - yHigh)),
          body: thin
              ? Rect.fromLTWH(
                  x - 0.5,
                  top,
                  1,
                  math.max(1, (yOpen - yClose).abs()),
                )
              : Rect.fromLTWH(x - bodyWidth / 2, top, bodyWidth, bottom - top),
        ),
      );
    }
    return candles;
  }
}

/// A [CandleLayer]'s computed content: the candles, and their hit columns
/// when the layer has callbacks.
typedef _Candles = ({List<CandleShape> shapes, List<Rect> columns});
