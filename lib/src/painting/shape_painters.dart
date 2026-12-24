import "dart:math" as math;

import "package:flutter/foundation.dart" show kIsWeb;
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/painting/line_mesh.dart";
import "package:interactive_chart/src/painting/pixel_snap.dart";

/// The geometry of what a layer paints for one datum, in the layer's
/// coordinates.
@immutable
abstract class SeriesShape {
  const SeriesShape({required this.index, required this.wick, int? lastIndex})
    : lastIndex = lastIndex ?? index;

  /// The datum's index, or the first one's when zoomed out so far that one
  /// shape stands for several.
  final int index;

  /// The last datum the shape stands for: [index] unless zoomed out past a
  /// pixel per slot.
  final int lastIndex;

  /// The 1 px line from high to low.
  final Rect wick;
}

/// One painted candle.
class CandleShape extends SeriesShape {
  const CandleShape({
    required super.index,
    required this.color,
    required this.stemColor,
    required super.wick,
    required this.body,
    super.lastIndex,
  });

  /// The colour of the body.
  final Color color;

  /// The colour of the wick.
  final Color stemColor;

  /// Open to close: at least 1 px tall, and 1 px wide on a very thin slot.
  final Rect body;
}

/// One painted OHLC bar. Its stem is the [wick].
class OhlcShape extends SeriesShape {
  const OhlcShape({
    required super.index,
    required this.color,
    required super.wick,
    required this.openY,
    required this.closeY,
    required this.width,
    super.lastIndex,
  });

  /// The colour of the stem and both ticks.
  final Color color;

  /// The y of the tick to the left of the stem.
  final double openY;

  /// The y of the tick to the right of the stem.
  final double closeY;

  /// From the end of one tick to the end of the other. The stem's own width
  /// when there is no room for ticks.
  final double width;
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

/// Paints [bars]: a stem with a tick to the left at the open and one to the
/// right at the close, in one picture.
///
/// They are drawn on physical pixels ([devicePixelRatio]): stems and ticks of a
/// zoom level are all equally thick, and both ticks equally long. [bars] keep
/// their exact geometry.
class OhlcPainter extends CustomPainter {
  const OhlcPainter({required this.bars, this.devicePixelRatio = 1});

  final List<OhlcShape> bars;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    for (final bar in bars) {
      fill.color = bar.color;
      final (stem, open, close) = snapped(bar);
      canvas.drawRect(stem, fill);
      if (open.width > 0) {
        canvas
          ..drawRect(open, fill)
          ..drawRect(close, fill);
      }
    }
  }

  /// The stem, open tick and close tick of [bar] as they are drawn. The ticks
  /// have no width when there is no room for a whole pixel. They touch the
  /// stem without overlapping it, so a translucent colour stays even.
  (Rect, Rect, Rect) snapped(OhlcShape bar) {
    final dpr = devicePixelRatio;
    final linePx = math.max(1, (bar.wick.width * dpr).floor());
    final tickPx = math.max(0, ((bar.width * dpr).floor() - linePx) ~/ 2);
    final line = linePx / dpr;
    final tick = tickPx / dpr;
    // Bars without ticks can touch: snap their shared edges.
    final stem = bar.width <= bar.wick.width
        ? snapRectEdges(bar.wick, dpr)
        : snapRectCentred(bar.wick, devicePixelRatio: dpr, widthPx: linePx);
    final openTop = snapToPixel(bar.openY - line / 2, dpr);
    final closeTop = snapToPixel(bar.closeY - line / 2, dpr);
    return (
      // Long enough to meet a tick at its very end, and for a flat bar to show.
      Rect.fromLTRB(
        stem.left,
        math.min(stem.top, math.min(openTop, closeTop)),
        stem.right,
        math.max(stem.bottom, math.max(openTop, closeTop) + line),
      ),
      Rect.fromLTWH(stem.left - tick, openTop, tick, line),
      Rect.fromLTWH(stem.right, closeTop, tick, line),
    );
  }

  /// Painting only: a layer's taps and hovers go through its hit region.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(OhlcPainter old) =>
      !identical(old.bars, bars) || old.devicePixelRatio != devicePixelRatio;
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
///
/// In a browser, a line that [isDense] is drawn as a mesh instead
/// ([drawLineMesh]). There, a path with several points per pixel takes most of
/// the frame. Elsewhere it does not, and making the mesh costs more than it
/// saves (measured on macOS). A translucent line is always a path, as the
/// parts of a mesh overlap.
class LinePainter extends CustomPainter {
  const LinePainter({
    required this.runs,
    required this.color,
    required this.strokeWidth,
    this.isDense = false,
    this.devicePixelRatio = 1,
    this.meshIfDense = kIsWeb,
  });

  final List<List<Offset>> runs;
  final Color color;
  final double strokeWidth;

  /// Whether the points are so close together that the shape of the turns
  /// between them does not show.
  final bool isDense;
  final double devicePixelRatio;

  /// Whether to draw a dense line as a mesh. For tests, which do not run in a
  /// browser.
  final bool meshIfDense;

  @override
  void paint(Canvas canvas, Size size) {
    if (meshIfDense && isDense && color.a == 1) {
      for (final run in runs) {
        drawLineMesh(
          canvas,
          run,
          color: color,
          strokeWidth: strokeWidth,
          devicePixelRatio: devicePixelRatio,
        );
      }
      return;
    }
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
      old.strokeWidth != strokeWidth ||
      old.isDense != isDense ||
      old.meshIfDense != meshIfDense ||
      old.devicePixelRatio != devicePixelRatio;
}

/// Paints a dashed line along the longer side of its box, on physical pixels
/// ([devicePixelRatio]).
class DashedLinePainter extends CustomPainter {
  const DashedLinePainter({
    required this.color,
    required this.dashLength,
    required this.dashGap,
    this.devicePixelRatio = 1,
  });

  final Color color;
  final double dashLength;
  final double dashGap;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    for (final dash in dashes(size)) {
      canvas.drawRect(dash, fill);
    }
  }

  /// The dashes of a line filling [size], as they are drawn.
  List<Rect> dashes(Size size) {
    final horizontal = size.width >= size.height;
    final length = horizontal ? size.width : size.height;
    final rects = <Rect>[];
    // A dash of no length would never reach the end.
    final step = math.max(1 / devicePixelRatio, dashLength + dashGap);
    for (var from = 0.0; from < length; from += step) {
      final to = math.min(length, from + dashLength);
      rects.add(
        snapRectEdges(
          horizontal
              ? Rect.fromLTRB(from, 0, to, size.height)
              : Rect.fromLTRB(0, from, size.width, to),
          devicePixelRatio,
        ),
      );
    }
    return rects;
  }

  /// Painting only, like the other painters here.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(DashedLinePainter old) =>
      old.color != color ||
      old.dashLength != dashLength ||
      old.dashGap != dashGap ||
      old.devicePixelRatio != devicePixelRatio;
}
