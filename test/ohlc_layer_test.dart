// OHLC bars (TC-OHLC-*). See docs/poc_notes.md.
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";
import "package:interactive_chart/src/painting/up_down_color.dart";

import "support/chart_harness.dart";
import "support/painted.dart";
import "support/variants.dart";

const _up = Color(0xFF00AA00);
const _down = Color(0xFFAA0000);

final _chartFinder = find.byType(InteractiveChart<int>);

OhlcLayer<int> _bars({
  double Function(int)? open,
  double Function(int)? close,
  double Function(int)? high,
  double Function(int)? low,
  Color Function(int)? colorOfStem,
  void Function(int)? onTap,
  void Function(int?)? onHover,
}) => OhlcLayer<int>(
  openOf: open ?? (i) => 10,
  closeOf: close ?? (i) => 30,
  highOf: high ?? (i) => 40,
  lowOf: low ?? (i) => 0,
  colorOfStem: colorOfStem,
  onTap: onTap,
  onHover: onHover,
);

Future<ChartHarness<int>> _pump(
  WidgetTester tester,
  OhlcLayer<int> layer, {
  int count = 10,
  double slotExtent = 41,
}) async {
  final h = ChartHarness<int>(
    timeOf: minuteTime,
    slotExtent: slotExtent,
    minSlotExtent: 0.02,
    valueAxis: null,
    timeAxis: null,
    layers: () => [layer],
  );
  await tester.pumpWidget(h.app(intSeries(0, count)));
  await tester.pumpAndSettle();
  return h;
}

OhlcShape _shape({
  double x = 10.5,
  double high = 10,
  double low = 50,
  double open = 40,
  double close = 20,
  double width = 9,
}) => OhlcShape(
  index: 0,
  color: _up,
  wick: Rect.fromLTRB(x - 0.5, high, x + 0.5, low),
  openY: open,
  closeY: close,
  width: width,
);

void main() {
  testWidgets("TC-OHLC-01 stem from low to high, open left, close right", (
    tester,
  ) async {
    final h = await _pump(
      tester,
      _bars(colorOfStem: (i) => i.isEven ? _up : _down),
      count: 2,
    );
    final bars = paintedOhlcBars(tester);
    expect([for (final b in bars) b.index], [0, 1]);
    for (final b in bars) {
      expect(b.wick.center.dx, closeTo(h.ctx.xOf(b.index), 1e-9));
      expect(b.wick.top, closeTo(h.ctx.yOf(40), 1e-9));
      expect(b.wick.bottom, closeTo(h.ctx.yOf(0), 1e-9));
      expect(b.openY, closeTo(h.ctx.yOf(10), 1e-9));
      expect(b.closeY, closeTo(h.ctx.yOf(30), 1e-9));
      expect(b.width, closeTo(41 * 0.7, 1e-9));
    }

    final origin = tester.getTopLeft(_chartFinder);
    Offset at(int i, double value, {double dx = 0}) =>
        origin + Offset(h.ctx.xOf(i) + dx, h.ctx.yOf(value));
    // The screenshot has one pixel per logical pixel, and a tick sits on the
    // screen's physical ones, so it can cover part of a pixel only.
    Future<void> expectTick(Offset point, Color color) async {
      final c = await colorAt(tester, point);
      expect(c.a, greaterThan(0.2));
      expect(c.g > c.r, color == _up);
    }

    for (final (i, color) in [(0, _up), (1, _down)]) {
      expect(await colorAt(tester, at(i, 36)), color); // stem
      expect(await colorAt(tester, at(i, 20)), color); // no body, still stem
      await expectTick(at(i, 10, dx: -8), color); // open
      await expectTick(at(i, 30, dx: 8), color); // close
      expect((await colorAt(tester, at(i, 10, dx: 8))).a, 0);
      expect((await colorAt(tester, at(i, 30, dx: -8))).a, 0);
      expect((await colorAt(tester, at(i, 20, dx: 8))).a, 0);
    }
  });

  testWidgets("TC-OHLC-02 grey by default, up or down", (tester) async {
    await _pump(tester, _bars(close: (i) => i.isEven ? 30 : 5));
    expect(
      {for (final b in paintedOhlcBars(tester)) b.color},
      {defaultStemColor},
    );
  });

  testWidgets("TC-OHLC-03 a bar with any non-finite value is skipped", (
    tester,
  ) async {
    await _pump(
      tester,
      _bars(
        open: (i) => i == 2 ? double.nan : 10,
        close: (i) => i == 3 ? double.infinity : 30,
        high: (i) => i == 4 ? double.nan : 40,
        low: (i) => i == 5 ? double.negativeInfinity : 0,
      ),
      slotExtent: 8,
    );
    expect(tester.takeException(), isNull);
    expect(
      [for (final b in paintedOhlcBars(tester)) b.index],
      [0, 1, 6, 7, 8, 9],
    );
  });

  test("the low and high feed autoscale", () {
    expect(_bars().extentFor(data: [0, 1], start: 0, end: 2), (0, 40));
  });

  testWidgets("TC-OHLC-04 tap reports the index; hover enter and exit", (
    tester,
  ) async {
    final taps = <int>[];
    final hovers = <int?>[];
    final h = await _pump(
      tester,
      _bars(onTap: taps.add, onHover: hovers.add),
      slotExtent: 20,
    );
    final origin = tester.getTopLeft(_chartFinder);
    Offset slot(int i) =>
        origin + Offset(h.ctx.xOf(i) + 6, h.ctx.viewportHeight / 2);
    await tester.tapAt(slot(4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(taps, [4]);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: slot(2));
    await tester.pump();
    expect(hovers, [2]);
    await mouse.removePointer();
    await tester.pump();
    expect(hovers, [2, null]);
  });

  testWidgets("TC-OHLC-05 below a pixel per slot, a column is one bar", (
    tester,
  ) async {
    await _pump(
      tester,
      _bars(
        open: (i) => 10.0 + i % 4,
        close: (i) => 20.0 + i % 4,
        high: (i) => 30.0 + i % 4,
        low: (i) => 5.0 - i % 4,
        colorOfStem: (i) => Color(0xFF000000 + i),
      ),
      count: 400,
      slotExtent: 0.25,
    );
    final bars = paintedOhlcBars(tester);
    expect(bars, hasLength(100));
    for (final (column, b) in bars.indexed) {
      expect((b.index, b.lastIndex), (column * 4, column * 4 + 3));
      expect(b.color, Color(0xFF000000 + b.lastIndex));
      expect(b.width, 1);
      // Every column spans the same low to high, so the same height.
      expect(b.wick.height, closeTo(bars.first.wick.height, 1e-9));
    }
  });

  group("TC-OHLC-06 on physical pixels", () {
    for (final dpr in [1.0, 1.5, 2.0, 2.75, 3.0]) {
      test("at $dpr", () {
        final painter = OhlcPainter(bars: const [], devicePixelRatio: dpr);
        void expectWhole(double v) =>
            expect(v * dpr, closeTo((v * dpr).roundToDouble(), 1e-6));

        final widths = <double>{};
        for (var step = 0; step < 40; step++) {
          final (stem, open, close) = painter.snapped(
            _shape(x: 10.5 + step * 0.13, open: 50, close: 10),
          );
          for (final r in [stem, open, close]) {
            [r.left, r.top, r.right, r.bottom].forEach(expectWhole);
          }
          // The ticks touch the stem, and it reaches both of them.
          expect(open.right, closeTo(stem.left, 1e-9));
          expect(close.left, closeTo(stem.right, 1e-9));
          expect(open.width, closeTo(close.width, 1e-9));
          expect(stem.top, lessThanOrEqualTo(close.top + 1e-9));
          expect(stem.bottom, greaterThanOrEqualTo(open.bottom - 1e-9));
          widths.add((open.width * dpr).roundToDouble());
        }
        expect(widths, hasLength(1));
        expect(widths.single, greaterThan(0));

        // No room for ticks: only the stem. A flat bar is still visible.
        final (flat, none, _) = painter.snapped(
          _shape(high: 20, low: 20, open: 20, width: 1),
        );
        expect(none.width, 0);
        expect(flat.height, greaterThanOrEqualTo(1 / dpr - 1e-9));
      });
    }
  });
}
