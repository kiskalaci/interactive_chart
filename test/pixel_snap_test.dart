// What is drawn lands on physical pixels, so edges are crisp and nothing
// shimmers or changes width while panning.
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/painting/pixel_snap.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";

import "support/chart_harness.dart";

const _ratios = [1.0, 1.25, 1.5, 2.0, 2.625, 3.0];

/// Whether a value is a whole number of physical pixels.
Matcher _onPixel(double dpr) => predicate<double>(
  (v) => (v * dpr - (v * dpr).round()).abs() < 1e-5,
  "is on a physical pixel at $dpr",
);

/// The drawn wicks and bodies in viewport coordinates, by candle index.
Map<int, (Rect, Rect)> _drawnCandles(WidgetTester tester) {
  final element = find
      .byWidgetPredicate((w) => w is CustomPaint && w.painter is CandlePainter)
      .evaluate()
      .single;
  final painter = (element.widget as CustomPaint).painter! as CandlePainter;
  final shift = Offset(
    element
        .findAncestorWidgetOfExactType<Transform>()!
        .transform
        .getTranslation()
        .x,
    0,
  );
  return {
    for (final c in painter.candles)
      c.index: switch (painter.snapped(c)) {
        (final wick, final body) => (wick.shift(shift), body.shift(shift)),
      },
  };
}

void main() {
  group("snapToPixel", () {
    test("rounds to the nearest physical pixel, halves up", () {
      expect(snapToPixel(10.4, 1), 10);
      expect(snapToPixel(10.5, 1), 11);
      expect(snapToPixel(10.3, 2), 10.5);
      expect(snapToPixel(-0.5, 1), 0);
    });

    test("a tie goes the same way after rounding errors", () {
      expect(snapToPixel(10.5 - 1e-12, 1), snapToPixel(10.5 + 1e-12, 1));
    });

    test("leaves the value alone without a usable ratio", () {
      expect(snapToPixel(1.23, 0), 1.23);
      expect(snapToPixel(double.infinity, 2), double.infinity);
    });
  });

  test("columns next to each other neither overlap nor leave a seam", () {
    for (final dpr in _ratios) {
      Rect column(int i) => snapRectEdges(Rect.fromLTWH(i + 0.3, 2, 1, 5), dpr);
      for (var i = 0; i < 50; i++) {
        expect(column(i).right, closeTo(column(i + 1).left, 1e-9));
      }
    }
  });

  test("a flat shape still gets a pixel, an empty one stays empty", () {
    for (final dpr in _ratios) {
      final flat = snapRectEdges(const Rect.fromLTWH(0, 5.1, 1, 0.01), dpr);
      expect(flat.height, closeTo(1 / dpr, 1e-9));
      expect(snapRectEdges(const Rect.fromLTWH(0, 5.1, 1, 0), dpr).height, 0);
    }
  });

  for (final dpr in _ratios) {
    testWidgets("candles are crisp and keep their spacing on a pan at $dpr", (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = dpr
        ..physicalSize = const Size(800, 600) * dpr;
      addTearDown(tester.view.reset);
      final h = ChartHarness<int>(
        timeOf: minuteTime,
        slotExtent: 7.3,
        valueAxis: null,
        timeAxis: null,
        layers: () => [
          CandleLayer<int>(
            openOf: (i) => 10,
            highOf: (i) => 14.0 + i % 3,
            lowOf: (i) => 6,
            closeOf: (i) => 12,
          ),
        ],
      );
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      h.ctx.jumpTo(3000);
      await tester.pump();

      /// How far apart neighbouring wicks are, by index.
      final spacing = <int, double>{};
      var compared = 0;
      for (var step = 0; step < 60; step++) {
        final drawn = _drawnCandles(tester);
        final widths = <double>{};
        for (final MapEntry(key: i, value: (wick, body)) in drawn.entries) {
          expect(wick.left, _onPixel(dpr));
          expect(wick.top, _onPixel(dpr));
          expect(body.left, _onPixel(dpr));
          expect(body.right, _onPixel(dpr));
          expect(body.center.dx, closeTo(wick.center.dx, 1e-6));
          // Within a pixel of where the slot really is.
          expect(body.center.dx, closeTo(h.ctx.xOf(i), 1 / dpr + 1e-6));
          widths.add((body.width * dpr).roundToDouble());
          if (drawn[i + 1] case (final next, _)) {
            final gap = next.left - wick.left;
            if (spacing[i] case final before?) {
              compared++;
              expect(gap, closeTo(before, 1e-6), reason: "candle $i");
            }
            spacing[i] = gap;
          }
        }
        expect(widths, hasLength(1));
        // Past the painted margin now and then, so it is painted afresh.
        h.ctx.panBy(step.isEven ? 3.37 : 17.9);
        await tester.pump();
      }
      expect(compared, greaterThan(1000));
    });
  }
}
