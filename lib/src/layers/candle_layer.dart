import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layers/ohlc_series_layer.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";

/// R-LAYER-4: body from open/close, wick from low/high, up/down colours,
/// configurable body-to-slot width ratio and minimum body width, and
/// degrades to a 1px line when `slotExtent < 2`.
///
/// `onTap` and `onHover` report the candle under the pointer, each candle
/// answering for its whole slot column. Without either callback the layer
/// takes no pointer events.
///
/// Zoomed out past a pixel per slot (a `minSlotExtent` below 1), the candles
/// of each pixel column are merged into one: first open, highest high, lowest
/// low, last close. A tap or hover still reports the slot under the pointer.
class CandleLayer<T> extends OhlcSeriesLayer<T, CandleShape> {
  const CandleLayer({
    required super.openOf,
    required super.highOf,
    required super.lowOf,
    required super.closeOf,
    this.colorOf,
    this.colorOfStem,
    this.bodyWidthRatio,
    this.minBodyWidth,
    super.onTap,
    super.onHover,
  });

  /// The colour of a datum's candle body. Null (the default) takes the
  /// theme's resolver, or its up colour for a datum that closed at or above its
  /// open and its down colour otherwise.
  ///
  /// Zoomed out past a pixel per slot, where one candle stands for several,
  /// it is asked for the last of them. The default colours such a candle by
  /// its first open and last close.
  final Color Function(T datum)? colorOf;

  /// The colour of a datum's stem: the wick, the thin line from its low to its
  /// high. Null (the default) takes the theme's.
  ///
  /// Like [colorOf], it is asked for the last datum of a candle that stands
  /// for several.
  final Color Function(T datum)? colorOfStem;

  /// Null takes the theme's.
  final double? bodyWidthRatio;

  /// Null takes the theme's.
  final double? minBodyWidth;

  @override
  CandleShape shapeFor({
    required InteractiveChartContext ctx,
    required OhlcItem<T> item,
  }) {
    final theme = ctx.theme.candle;
    final bodyWidth = ctx.slotExtent < 2
        ? 1.0
        : math.max<double>(
            minBodyWidth ?? theme.minBodyWidth,
            ctx.slotExtent * (bodyWidthRatio ?? theme.bodyWidthRatio),
          );
    final values = (
      open: item.open,
      high: item.high,
      low: item.low,
      close: item.close,
    );
    final yHigh = ctx.yOf(item.high);
    final yOpen = ctx.yOf(item.open);
    final yClose = ctx.yOf(item.close);
    return CandleShape(
      index: item.index,
      lastIndex: item.lastIndex,
      color:
          colorOf?.call(item.datum) ??
          theme.colorResolver?.call(values) ??
          (item.close >= item.open ? theme.upColor : theme.downColor),
      stemColor:
          colorOfStem?.call(item.datum) ??
          theme.stemColorResolver?.call(values) ??
          theme.stemColor,
      wick: Rect.fromLTWH(
        item.x - theme.wickWidth / 2,
        yHigh,
        theme.wickWidth,
        math.max(0, ctx.yOf(item.low) - yHigh),
      ),
      body: Rect.fromLTWH(
        item.x - bodyWidth / 2,
        math.min(yOpen, yClose),
        bodyWidth,
        math.max(1, (yOpen - yClose).abs()),
      ),
    );
  }

  @override
  CustomPainter painterFor({
    required List<CandleShape> shapes,
    required double devicePixelRatio,
  }) => CandlePainter(candles: shapes, devicePixelRatio: devicePixelRatio);
}
