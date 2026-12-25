// A flat series of very large values in a whole chart: the space around it, the
// ticks and the labels all come close to what a double can tell apart.
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/value_axis/value_axis_gutter.dart";
import "package:interactive_chart/src/value_axis/value_ticks.dart";

import "support/chart_harness.dart";
import "support/variants.dart";

final _chartFinder = find.byType(InteractiveChart<int>);

Future<ChartHarness<int>> _pump(WidgetTester tester, double value) async {
  double valueOf(int _) => value;
  final h = ChartHarness<int>(
    timeOf: minuteTime,
    layers: () => [
      const GridLayer<int>(),
      CandleLayer<int>(
        openOf: valueOf,
        highOf: valueOf,
        lowOf: valueOf,
        closeOf: valueOf,
      ),
      LineLayer<int>(valueOf: valueOf),
      HistogramLayer<int>(valueOf: valueOf),
      PriceTagLayer<int>(valueOf: valueOf),
      CrosshairLayer<int>(valueOf: valueOf),
    ],
  );
  await tester.pumpWidget(h.app(intSeries(0, 200)));
  await tester.pumpAndSettle();
  return h;
}

void main() {
  for (final value in [9007199254740993.0, 2e18, -2e18]) {
    testWidgets("a flat series at $value has labels and zooms", (tester) async {
      final h = await _pump(tester, value);
      expect(h.ctx.valueTicks.length, greaterThan(2));
      expect(
        h.ctx.yOf(value),
        inExclusiveRange(0, h.ctx.viewportHeight),
        reason: "the line is in view",
      );
      final labels = find.descendant(
        of: find.byType(ValueAxisGutter<int>),
        matching: find.textContaining("000"),
      );
      expect(labels, findsAtLeastNWidgets(3));

      final span = h.ctx.valueMax - h.ctx.valueMin;
      final axis = tester.getCenter(find.byType(ValueAxisGutter<int>));
      final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(axis);
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 200)));
      await tester.pumpAndSettle();
      expect(h.ctx.valueMax - h.ctx.valueMin, greaterThan(span));
    });
  }

  for (final value in [1e100, -1e300, double.maxFinite]) {
    testWidgets("a flat series at $value can be used", (tester) async {
      final h = await _pump(tester, value);
      // Near the left: labels of a hundred digits leave little room for bars.
      final at = tester.getTopLeft(_chartFinder) + const Offset(20, 100);
      expect(h.ctx.viewportWidth, greaterThan(20));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(h.controller.highlightedIndex, isNotNull);
      await tester.dragFrom(at, const Offset(30, 90));
      await tester.pumpAndSettle();
      h.ctx
        ..zoomValueExtent(4, value)
        ..zoomValueExtent(0.1, value);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(h.ctx.valueMin.isNaN || h.ctx.valueMax.isNaN, isFalse);
    });
  }

  test("ticks of a very large range are at round values", () {
    for (final (max, step) in [(1e19, 2e18), (1e20, 2e19), (1e300, 2e299)]) {
      final ticks = niceValueTicks(0, max);
      expect(ticks, hasLength(6), reason: "$max");
      for (final (i, tick) in ticks.indexed) {
        expect(tick, closeTo(i * step, step * 1e-9), reason: "$max");
      }
      expect(valueDecimals(ticks), 2);
    }
  });
}
