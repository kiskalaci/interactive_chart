// ChartAnimations.latest: a live tick that updates the newest datum in place
// moves the last candle and line point to the new value instead of jumping,
// and PriceTagLayer can flash on a move.
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/painting/latest_tween.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";

import "support/chart_harness.dart";
import "support/painted.dart";
import "support/variants.dart";

const _live = ChartAnimations(latest: Duration(milliseconds: 200));

void main() {
  group("LatestTween", () {
    Widget app(
      int index,
      double target,
      Duration? duration,
      List<double> log,
    ) => Directionality(
      textDirection: TextDirection.ltr,
      child: LatestTween<double>(
        index: index,
        target: target,
        duration: duration,
        lerp: LatestTween.lerpDouble,
        builder: (context, value) {
          log.add(value);
          return Text("$value");
        },
      ),
    );

    testWidgets("a changed target moves there over the duration", (
      tester,
    ) async {
      final log = <double>[];
      const d = Duration(milliseconds: 200);
      await tester.pumpWidget(app(5, 10, d, log));
      expect(log.last, 10); // the first value shows at once
      await tester.pumpWidget(app(5, 20, d, log));
      expect(log.last, 10);
      await tester.pump(const Duration(milliseconds: 100));
      expect(log.last, inExclusiveRange(10, 20));
      final mid = log.last;
      await tester.pump(const Duration(milliseconds: 50));
      expect(log.last, greaterThan(mid));
      await tester.pumpAndSettle();
      expect(log.last, 20);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets("a new target mid-way starts from where it is", (tester) async {
      final log = <double>[];
      const d = Duration(milliseconds: 200);
      await tester.pumpWidget(app(5, 0, d, log));
      await tester.pumpWidget(app(5, 100, d, log));
      await tester.pump(const Duration(milliseconds: 100));
      final mid = log.last;
      await tester.pumpWidget(app(5, 0, d, log));
      expect(log.last, closeTo(mid, 1e-9));
      await tester.pumpAndSettle();
      expect(log.last, 0);
    });

    testWidgets("a different datum, no duration or a NaN show at once", (
      tester,
    ) async {
      final log = <double>[];
      const d = Duration(milliseconds: 200);
      await tester.pumpWidget(app(5, 10, d, log));
      await tester.pumpWidget(app(6, 20, d, log)); // a new bar
      expect(log.last, 20);
      await tester.pumpWidget(app(6, 30, null, log)); // no duration
      expect(log.last, 30);
      await tester.pumpWidget(app(6, double.nan, d, log));
      expect(log.last.isNaN, isTrue);
      await tester.pumpWidget(app(6, 40, d, log)); // from NaN
      expect(log.last, 40);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    test("lerpDouble does not blend through non-finite values", () {
      expect(LatestTween.lerpDouble(0, 10, 0.5), 5);
      expect(LatestTween.lerpDouble(double.nan, 10, 0.5), 10);
      expect(LatestTween.lerpDouble(0, double.infinity, 0.5), double.infinity);
    });
  });

  group("LineLayer", () {
    ChartHarness<int> harness(
      List<double> values, {
      ChartAnimations animations = _live,
      Widget Function(BuildContext, int, int)? marker,
    }) => ChartHarness<int>(
      timeOf: minuteTime,
      anchor: ChartAnchor.right,
      animations: animations,
      valueAxis: null,
      timeAxis: null,
      layers: () => [
        LineLayer<int>(valueOf: (i) => values[i], latestPointBuilder: marker),
      ],
    );

    /// The value the last painted point stands at.
    double lastValue(WidgetTester tester, ChartHarness<int> h) =>
        h.ctx.valueOfViewportY(paintedLineRuns(tester).last.last.dy);

    testWidgets("the last point moves to the new value, the rest stay", (
      tester,
    ) async {
      final values = [for (var i = 0; i < 50; i++) 10.0 + i % 4];
      final h = harness(values);
      final data = intSeries(0, 50);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      final oldLast = values.last;
      final before = paintedLineRuns(tester).last;

      values[49] = oldLast + 20;
      await tester.pumpWidget(h.app(data));
      expect(lastValue(tester, h), closeTo(oldLast, 1e-6));
      await tester.pump(const Duration(milliseconds: 100));
      expect(lastValue(tester, h), inExclusiveRange(oldLast, oldLast + 20));
      // Every other point is where it was, in value terms.
      final during = paintedLineRuns(tester).last;
      for (var k = 0; k < during.length - 1; k++) {
        expect(
          h.ctx.valueOfViewportY(during[k].dy),
          closeTo(values[50 - during.length + k], 1e-6),
        );
      }
      expect(during.length, before.length);
      await tester.pumpAndSettle();
      expect(lastValue(tester, h), closeTo(oldLast + 20, 1e-6));
    });

    testWidgets("a new bar is not animated", (tester) async {
      final values = [for (var i = 0; i < 51; i++) 10.0 + (i == 50 ? 30 : 0)];
      final h = harness(values);
      await tester.pumpWidget(h.app(intSeries(0, 50)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(h.app(intSeries(0, 51)));
      h.controller.jumpToLatest();
      await tester.pump();
      expect(lastValue(tester, h), closeTo(40, 1e-6));
    });

    testWidgets("without ChartAnimations.latest it jumps", (tester) async {
      final values = [for (var i = 0; i < 50; i++) 10.0];
      final h = harness(values, animations: ChartAnimations.none);
      final data = intSeries(0, 50);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      values[49] = 50;
      await tester.pumpWidget(h.app(data));
      expect(lastValue(tester, h), closeTo(50, 1e-6));
    });

    testWidgets("the latest-point marker follows the animated point", (
      tester,
    ) async {
      final values = [for (var i = 0; i < 50; i++) 10.0];
      final h = harness(
        values,
        marker: (c, d, i) => const SizedBox.square(key: Key("m"), dimension: 6),
      );
      final data = intSeries(0, 50);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      values[49] = 40;
      await tester.pumpWidget(h.app(data));
      await tester.pump(const Duration(milliseconds: 80));
      final origin = tester.getTopLeft(find.byType(InteractiveChart<int>));
      final y = tester.getCenter(find.byKey(const Key("m"))).dy - origin.dy;
      final point = paintedLineRuns(tester).last.last.dy;
      expect(y, closeTo(point, 0.01));
      expect(h.ctx.valueOfViewportY(y), inExclusiveRange(10, 40));
      await tester.pumpAndSettle();
    });

    testWidgets("a gap value shows at once", (tester) async {
      final values = [for (var i = 0; i < 50; i++) 10.0];
      final h = harness(values);
      final data = intSeries(0, 50);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      final before = paintedLineRuns(tester).last.length;
      values[49] = double.nan;
      await tester.pumpWidget(h.app(data));
      expect(paintedLineRuns(tester).last.length, before - 1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group("CandleLayer", () {
    testWidgets("the last candle's close, high and low move to the new "
        "values", (tester) async {
      var close = 12.0;
      var high = 14.0;
      var low = 8.0;
      final h = ChartHarness<int>(
        timeOf: minuteTime,
        anchor: ChartAnchor.right,
        animations: _live,
        slotExtent: 12,
        valueAxis: null,
        timeAxis: null,
        layers: () => [
          CandleLayer<int>(
            openOf: (i) => 10,
            highOf: (i) => i == 29 ? high : 14,
            lowOf: (i) => i == 29 ? low : 8,
            closeOf: (i) => i == 29 ? close : 12,
          ),
        ],
      );
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      CandleShape last() => paintedCandles(tester).last;
      expect(last().index, 29);

      close = 20;
      high = 22;
      low = 5;
      await tester.pumpWidget(h.app(data));
      // At the start it is still where it was.
      expect(h.ctx.valueOfViewportY(last().wick.top), closeTo(14, 1e-6));
      await tester.pump(const Duration(milliseconds: 100));
      final midHigh = h.ctx.valueOfViewportY(last().wick.top);
      final midLow = h.ctx.valueOfViewportY(last().wick.bottom);
      expect(midHigh, inExclusiveRange(14, 22));
      expect(midLow, inExclusiveRange(5, 8));
      // The others stay.
      final first = paintedCandles(tester).first;
      expect(h.ctx.valueOfViewportY(first.wick.top), closeTo(14, 1e-6));
      await tester.pumpAndSettle();
      expect(h.ctx.valueOfViewportY(last().wick.top), closeTo(22, 1e-6));
      expect(h.ctx.valueOfViewportY(last().wick.bottom), closeTo(5, 1e-6));
      expect(h.ctx.valueOfViewportY(last().body.top), closeTo(20, 1e-6));
    });

    testWidgets("without ChartAnimations.latest it jumps", (tester) async {
      var close = 12.0;
      final h = ChartHarness<int>(
        timeOf: minuteTime,
        anchor: ChartAnchor.right,
        valueAxis: null,
        timeAxis: null,
        layers: () => [
          CandleLayer<int>(
            openOf: (i) => 10,
            highOf: (i) => i == 29 ? close + 1 : 14,
            lowOf: (i) => 8,
            closeOf: (i) => i == 29 ? close : 12,
          ),
        ],
      );
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      close = 30;
      await tester.pumpWidget(h.app(data));
      final last = paintedCandles(tester).last;
      expect(h.ctx.valueOfViewportY(last.wick.top), closeTo(31, 1e-6));
    });
  });

  group("PriceTagLayer flash", () {
    const rest = Color(0xFF223344);
    const up = Color(0xFF00CC00);
    const down = Color(0xFFCC0000);

    Color tagColor(WidgetTester tester, String text) => tester
        .widget<Container>(
          find
              .ancestor(of: find.text(text), matching: find.byType(Container))
              .first,
        )
        .color!;

    ChartHarness<int> harness(
      List<double> values, {
      Color? flashUp = up,
      Color? flashDown = down,
    }) => ChartHarness<int>(
      timeOf: minuteTime,
      anchor: ChartAnchor.right,
      layers: () => [
        PriceTagLayer<int>(
          valueOf: (i) => values[i],
          tagColor: rest,
          flashUpColor: flashUp,
          flashDownColor: flashDown,
          flashDuration: const Duration(milliseconds: 400),
        ),
      ],
    );

    testWidgets("flashes the up colour on a rise and fades to rest", (
      tester,
    ) async {
      final values = [for (var i = 0; i < 30; i++) 10.0];
      final h = harness(values);
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      expect(tagColor(tester, "10.00"), rest, reason: "no flash on first show");

      values[29] = 11;
      await tester.pumpWidget(h.app(data));
      expect(tagColor(tester, "11.00"), up);
      await tester.pump(const Duration(milliseconds: 200));
      final mid = tagColor(tester, "11.00");
      expect(mid, isNot(up));
      expect(mid, isNot(rest));
      await tester.pumpAndSettle();
      expect(tagColor(tester, "11.00"), rest);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets("flashes the down colour on a fall", (tester) async {
      final values = [for (var i = 0; i < 30; i++) 10.0];
      final h = harness(values);
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      values[29] = 9;
      await tester.pumpWidget(h.app(data));
      expect(tagColor(tester, "9.00"), down);
      await tester.pumpAndSettle();
      expect(tagColor(tester, "9.00"), rest);
    });

    testWidgets("an unchanged value does not flash again", (tester) async {
      final values = [for (var i = 0; i < 30; i++) 10.0];
      final h = harness(values);
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      await tester.pumpWidget(h.app(data));
      expect(tagColor(tester, "10.00"), rest);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets("only one colour set: the other way keeps the rest colour", (
      tester,
    ) async {
      final values = [for (var i = 0; i < 30; i++) 10.0];
      final h = harness(values, flashDown: null);
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      values[29] = 9;
      await tester.pumpWidget(h.app(data));
      expect(tagColor(tester, "9.00"), rest);
      values[29] = 12;
      await tester.pumpWidget(h.app(data));
      expect(tagColor(tester, "12.00"), up);
      await tester.pumpAndSettle();
    });

    testWidgets("it does not flash unless asked to", (tester) async {
      final values = [for (var i = 0; i < 30; i++) 10.0];
      final h = harness(values, flashUp: null, flashDown: null);
      final data = intSeries(0, 30);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      values[29] = 11;
      await tester.pumpWidget(h.app(data));
      expect(tagColor(tester, "11.00"), rest);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
