import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layers/ohlc_series_layer.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/painting/up_down_color.dart";

/// OHLC bars: a thin stem from low to high, with a tick to the left at the
/// open and one to the right at the close. The whole bar has one colour
/// ([colorOfStem]).
///
/// The ticks shrink with the slots, and are left out once they would be less
/// than a physical pixel wide, and always below 2 px per slot.
///
/// `onTap` and `onHover` report the bar under the pointer, each bar answering
/// for its whole slot column. Without either callback the layer takes no
/// pointer events.
///
/// Zoomed out past a pixel per slot (a `minSlotExtent` below 1), the bars of
/// each pixel column are merged into one, from their lowest low to their
/// highest high. A tap or hover still reports the slot under the pointer.
class OhlcLayer<T> extends OhlcSeriesLayer<T, OhlcShape> {
  const OhlcLayer({
    required super.openOf,
    required super.highOf,
    required super.lowOf,
    required super.closeOf,
    this.colorOfStem,
    this.barWidthRatio = 0.7,
    super.onTap,
    super.onHover,
  });

  /// The colour of a datum's bar, the stem and both ticks. Null (the default)
  /// is grey.
  ///
  /// Zoomed out past a pixel per slot, where one bar stands for several, it is
  /// asked for the last of them.
  final Color Function(T datum)? colorOfStem;

  /// How wide a bar is, from the end of one tick to the end of the other, as a
  /// fraction of its slot.
  final double barWidthRatio;

  @override
  OhlcShape shapeFor({
    required InteractiveChartContext ctx,
    required OhlcItem<T> item,
    required double x,
  }) {
    final yHigh = ctx.yOf(item.high);
    return OhlcShape(
      index: item.index,
      lastIndex: item.lastIndex,
      color: colorOfStem?.call(item.datum) ?? defaultStemColor,
      wick: Rect.fromLTWH(
        x - 0.5,
        yHigh,
        1,
        math.max(0, ctx.yOf(item.low) - yHigh),
      ),
      openY: ctx.yOf(item.open),
      closeY: ctx.yOf(item.close),
      width: ctx.slotExtent < 2
          ? 1
          : math.max(1, ctx.slotExtent * barWidthRatio),
    );
  }

  @override
  CustomPainter painterFor({
    required List<OhlcShape> shapes,
    required double devicePixelRatio,
  }) => OhlcPainter(bars: shapes, devicePixelRatio: devicePixelRatio);
}
