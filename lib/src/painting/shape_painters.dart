import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/painting/pixel_snap.dart";

/// The geometry of one painted candle, in the layer's coordinates.
@immutable
class CandleShape {
  const CandleShape({
    required this.index,
    required this.color,
    required this.stemColor,
    required this.wick,
    required this.body,
    int? lastIndex,
  }) : lastIndex = lastIndex ?? index;

  /// The datum's index, or the first one's when zoomed out so far that one
  /// candle stands for several.
  final int index;

  /// The last datum the candle stands for: [index] unless zoomed out past a
  /// pixel per slot.
  final int lastIndex;

  /// The colour of the body.
  final Color color;

  /// The colour of the wick.
  final Color stemColor;

  /// The 1 px line from high to low.
  final Rect wick;

  /// Open to close: at least 1 px tall, and 1 px wide on a very thin slot.
  final Rect body;
}

/// Paints [candles]: every wick and body as a rectangle in its own
/// colour, in one picture instead of a widget per candle.
///
/// They are drawn on physical pixels ([devicePixelRatio]): every wick and every
/// body of a zoom level is equally wide, and a wick sits exactly in the middle
/// of its body. [candles] keep their exact geometry.
class CandlePainter extends CustomPainter {
  const CandlePainter({required this.candles, this.devicePixelRatio = 1});

  final List<CandleShape> candles;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    for (final candle in candles) {
      final (wick, body) = snapped(candle);
      canvas
        ..drawRect(wick, fill..color = candle.stemColor)
        ..drawRect(body, fill..color = candle.color);
    }
  }

  /// The wick and body of [candle] as they are drawn.
  (Rect, Rect) snapped(CandleShape candle) {
    final dpr = devicePixelRatio;
    if (candle.body.width <= candle.wick.width) {
      // Thin candles and pixel columns can touch: snap their shared edges.
      return (snapRectEdges(candle.wick, dpr), snapRectEdges(candle.body, dpr));
    }
    final wickPx = math.max(1, (candle.wick.width * dpr).floor());
    var bodyPx = math.max(wickPx, (candle.body.width * dpr).floor());
    if (bodyPx.isOdd != wickPx.isOdd) {
      bodyPx--; // or the wick could not be in the middle
    }
    final wick = snapRectCentred(
      candle.wick,
      devicePixelRatio: dpr,
      widthPx: wickPx,
    );
    final body = snapRectCentred(
      candle.body,
      devicePixelRatio: dpr,
      widthPx: bodyPx,
    );
    final left = wick.left - (bodyPx - wickPx) / 2 / dpr;
    return (wick, Rect.fromLTWH(left, body.top, bodyPx / dpr, body.height));
  }

  /// Painting only: a layer's taps and hovers go through its hit region.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(CandlePainter old) =>
      !identical(old.candles, candles) ||
      old.devicePixelRatio != devicePixelRatio;
}

/// Paints [bars] as rectangles of one [color], or each in its own of [colors],
/// in one picture, on physical pixels ([devicePixelRatio]) and all equally
/// wide. [bars] keep their exact geometry.
class BarPainter extends CustomPainter {
  const BarPainter({
    required this.bars,
    required this.color,
    this.colors,
    this.devicePixelRatio = 1,
  });

  final List<Rect> bars;

  /// The colour of every bar when [colors] is null.
  final Color color;

  /// The colour of each of [bars], in the same order.
  final List<Color>? colors;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final colors = this.colors;
    for (final (k, bar) in bars.indexed) {
      if (colors != null) {
        fill.color = colors[k];
      }
      canvas.drawRect(snapped(bar), fill);
    }
  }

  /// [bar] as it is drawn.
  Rect snapped(Rect bar) => bar.width <= 1
      // Bars a pixel wide can touch: snap their shared edges.
      ? snapRectEdges(bar, devicePixelRatio)
      : snapRectCentred(
          bar,
          devicePixelRatio: devicePixelRatio,
          widthPx: math.max(1, (bar.width * devicePixelRatio).floor()),
        );

  /// Painting only: a layer's taps and hovers go through its hit region.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(BarPainter old) =>
      !identical(old.bars, bars) ||
      !identical(old.colors, colors) ||
      old.color != color ||
      old.devicePixelRatio != devicePixelRatio;
}

/// Strokes each run of [runs] as one connected line: a polyline with round
/// joins, so sharp turns have no notches or gaps. A run needs at least two
/// points to draw anything; separate runs are not joined, which is how a gap
/// in the data shows.
class LinePainter extends CustomPainter {
  const LinePainter({
    required this.runs,
    required this.color,
    required this.strokeWidth,
  });

  final List<List<Offset>> runs;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (final run in runs) {
      if (run.length < 2) {
        continue;
      }
      path.moveTo(run.first.dx, run.first.dy);
      for (var i = 1; i < run.length; i++) {
        path.lineTo(run[i].dx, run[i].dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Painting only: a layer's taps and hovers go through its hit region.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(LinePainter old) =>
      !identical(old.runs, runs) ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}
