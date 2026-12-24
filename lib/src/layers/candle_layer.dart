import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layers/ohlc_series_layer.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/painting/up_down_color.dart";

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
    this.bodyWidthRatio = 0.7,
    this.minBodyWidth = 1,
    super.onTap,
    super.onHover,
  });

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

  @override
  CandleShape shapeFor({
    required InteractiveChartContext ctx,
    required OhlcItem<T> item,
    required double x,
  }) {
    final bodyWidth = ctx.slotExtent < 2
        ? 1.0
        : math.max<double>(minBodyWidth, ctx.slotExtent * bodyWidthRatio);
    final yHigh = ctx.yOf(item.high);
    final yOpen = ctx.yOf(item.open);
    final yClose = ctx.yOf(item.close);
    return CandleShape(
      index: item.index,
      lastIndex: item.lastIndex,
      color:
          colorOf?.call(item.datum) ??
          (item.close >= item.open ? defaultUpColor : defaultDownColor),
      stemColor: colorOfStem?.call(item.datum) ?? defaultStemColor,
      wick: Rect.fromLTWH(
        x - 0.5,
        yHigh,
        1,
        math.max(0, ctx.yOf(item.low) - yHigh),
      ),
      body: Rect.fromLTWH(
        x - bodyWidth / 2,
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
