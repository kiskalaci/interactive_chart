// TC-SCALE-03: while autoscale is on, the other series stay above the strip a
// histogram (or any layer with a reservedBottomFraction) keeps at the bottom.
// See docs/poc_notes.md.
import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/chart_context.dart";

import "support/chart_harness.dart";
import "support/painted.dart";
import "support/variants.dart";

const _strip = 0.25;
const _color = Color(0xFF00AA00);

final _chartFinder = find.byType(InteractiveChart<int>);

double _close(int i) => 100.0 + (i * 7) % 23 + i / 10;
double _low(int i) => _close(i) - 3;
double _high(int i) => _close(i) + 2;

HistogramLayer<int> _volume([double fraction = _strip]) =>
    HistogramLayer<int>(valueOf: (i) => 1000.0 + i, heightFraction: fraction);

/// Keeps its strip, but has no bars to draw in it: whatever is painted there
/// comes from another layer.
HistogramLayer<int> _emptyVolume() =>
    HistogramLayer<int>(valueOf: (_) => 0, heightFraction: _strip);

CandleLayer<int> _candles({double Function(int)? low}) => CandleLayer<int>(
  openOf: (i) => _close(i) - 1,
  closeOf: _close,
  highOf: _high,
  lowOf: low ?? _low,
  colorOf: (_) => _color,
);

/// A flat line, shaded evenly down to where its fill ends.
LineLayer<int> _shadedLine({bool contributesToExtent = true}) => LineLayer<int>(
  valueOf: (_) => 100,
  color: _color,
  fill: true,
  fillTopOpacity: 1,
  fillBottomOpacity: 1,
  contributesToExtent: contributesToExtent,
);

/// Reserves a strip without being a histogram.
class _ReservingLayer extends ChartLayer<int> {
  const _ReservingLayer(this.reservedBottomFraction);

  @override
  final double reservedBottomFraction;

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<int> data,
  }) => const SizedBox.shrink();
}

/// No axes, so the viewport equals the widget.
ChartHarness<int> _bare(
  List<ChartLayer<int>> Function() layers, {
  double slotExtent = 8,
}) => ChartHarness<int>(
  timeOf: minuteTime,
  slotExtent: slotExtent,
  minSlotExtent: 0.02,
  valueAxis: null,
  timeAxis: null,
  layers: layers,
);

Future<void> _show(
  WidgetTester tester,
  ChartHarness<int> h, {
  int count = 500,
  double? height,
}) async {
  await tester.pumpWidget(h.app(intSeries(0, count), height: height));
  await tester.pumpAndSettle();
}

(double, double) _extent(ChartHarness<int> h) =>
    (h.ctx.valueMin, h.ctx.valueMax);

/// The visible candles fill the room above the strip exactly: the lowest wick
/// ends one padding above it, the highest one padding below the top.
void _expectFitted(
  ChartHarness<int> h, {
  double Function(int) low = _low,
  double fraction = _strip,
}) {
  final (s, e) = h.controller.visibleRange;
  expect(e, greaterThan(s));
  final stripTop = h.ctx.viewportHeight * (1 - fraction);
  final pad = stripTop * 0.05 / 1.1;
  final lowest = [for (var i = s; i < e; i++) low(i)].reduce(math.min);
  final highest = [for (var i = s; i < e; i++) _high(i)].reduce(math.max);
  expect(h.ctx.yOf(lowest), closeTo(stripTop - pad, 1e-6));
  expect(h.ctx.yOf(highest), closeTo(pad, 1e-6));
}

/// How opaque the chart is at slot 5, [fraction] of the way down the viewport.
Future<double> _alphaAt(
  WidgetTester tester,
  ChartHarness<int> h,
  double fraction,
) async {
  final at = Offset(h.ctx.xOf(5), h.ctx.viewportHeight * fraction);
  return (await colorAt(tester, tester.getTopLeft(_chartFinder) + at)).a;
}

void main() {
  group("autoscale fits the series above the strip", () {
    testWidgets("at the start and after a pan", (tester) async {
      final h = _bare(() => [_volume(), _candles()]);
      await _show(tester, h);
      _expectFitted(h);
      h.ctx.jumpTo(1600);
      await tester.pumpAndSettle();
      _expectFitted(h);
    });

    testWidgets("when a live tick makes a new low", (tester) async {
      const last = 39;
      var lastLow = _low(last);
      double low(int i) => i == last ? lastLow : _low(i);
      final h = _bare(() => [_volume(), _candles(low: low)]);
      await _show(tester, h, count: last + 1);
      expect(h.controller.visibleRange.$2, last + 1);
      _expectFitted(h, low: low);

      final before = h.ctx.valueMin;
      lastLow = 60;
      await _show(tester, h, count: last + 1);
      expect(h.ctx.valueMin, lessThan(before));
      _expectFitted(h, low: low);
    });

    testWidgets("zoomed far out, with merged candles", (tester) async {
      final h = _bare(() => [_volume(), _candles()], slotExtent: 0.05);
      await _show(tester, h, count: 60000);
      final (s, e) = h.controller.visibleRange;
      // Wide enough that extents are combined from cached blocks.
      expect(e - s, greaterThan(4096));
      _expectFitted(h);
      final stripTop = h.ctx.viewportHeight * (1 - _strip);
      final visible = paintedCandles(tester).where((c) => c.lastIndex < e);
      expect(visible, isNotEmpty);
      for (final c in visible) {
        expect(c.lastIndex, greaterThan(c.index));
        expect(c.wick.bottom, lessThan(stripTop));
      }
    });

    testWidgets("when the chart's height changes", (tester) async {
      final h = _bare(() => [_volume(), _candles()]);
      for (final height in [400.0, 250.0, 520.0]) {
        await _show(tester, h, height: height);
        expect(h.ctx.viewportHeight, height);
        _expectFitted(h);
      }
    });

    testWidgets("for a custom layer that reserves a strip", (tester) async {
      final h = _bare(() => [const _ReservingLayer(0.4), _candles()]);
      await _show(tester, h);
      _expectFitted(h, fraction: 0.4);
    });

    testWidgets("the tallest strip counts; one of the full height does not", (
      tester,
    ) async {
      var layers = <ChartLayer<int>>[];
      final h = _bare(() => layers);
      Future<(double, double)> extentWith(List<double> fractions) async {
        layers = [for (final f in fractions) _volume(f), _candles()];
        await _show(tester, h);
        return _extent(h);
      }

      final plain = await extentWith([]);
      final quarter = await extentWith([0.25]);
      expect(quarter.$2, plain.$2);
      expect(quarter.$1, lessThan(plain.$1));
      expect(await extentWith([0.1, 0.25]), quarter);
      expect(await extentWith([1]), plain);
      // Removing the histogram gives the room back.
      expect(await extentWith([]), plain);
    });
  });

  group("edge cases", () {
    testWidgets("equal prices sit in the middle of the room left", (
      tester,
    ) async {
      final h = _bare(() => [_volume(), LineLayer<int>(valueOf: (_) => 100)]);
      await _show(tester, h);
      expect(
        h.ctx.yOf(100),
        closeTo(h.ctx.viewportHeight * (1 - _strip) / 2, 1e-6),
      );
    });

    testWidgets("a histogram on its own leaves the default range", (
      tester,
    ) async {
      final h = _bare(() => [_volume()]);
      await _show(tester, h);
      expect(h.ctx.valueMin, closeTo(-0.05, 1e-9));
      expect(h.ctx.valueMax, closeTo(1.05, 1e-9));
    });

    testWidgets("a strip without height reserves nothing", (tester) async {
      final h = _bare(() => [_volume(0), _candles()]);
      await _show(tester, h);
      expect(tester.takeException(), isNull);
      _expectFitted(h, fraction: 0);
    });
  });

  group("nothing is painted over the strip", () {
    final series = <String, ChartLayer<int> Function()>{
      "candles": _candles,
      "OHLC bars": () => OhlcLayer<int>(
        openOf: (i) => _close(i) - 1,
        closeOf: _close,
        highOf: _high,
        lowOf: _low,
        colorOfStem: (_) => _color,
      ),
      "a shaded line": () => const LineLayer<int>(
        valueOf: _close,
        color: _color,
        fill: true,
        fillBottomOpacity: 1,
      ),
    };
    for (final MapEntry(key: name, value: layer) in series.entries) {
      testWidgets("by $name", (tester) async {
        final h = _bare(() => [_emptyVolume(), layer()]);
        await _show(tester, h);
        final chart = tester.getRect(_chartFinder);
        final stripTop = chart.top + chart.height * (1 - _strip);
        // A pixel of slack for the edge the shading ends on.
        final strip = Rect.fromLTRB(
          chart.left,
          stripTop + 1,
          chart.right,
          chart.bottom,
        );
        final above = Rect.fromLTRB(
          chart.left,
          chart.top,
          chart.right,
          stripTop,
        );
        expect(await paintedPixelsIn(tester, strip), 0);
        expect(await paintedPixelsIn(tester, above), greaterThan(0));
      });
    }
  });

  group("autoscale off", () {
    testWidgets("switching it off leaves the extent as it was", (tester) async {
      final h = _bare(() => [_volume(), _candles()]);
      await _show(tester, h);
      final before = _extent(h);
      h.controller.setAutoscale(false);
      await tester.pumpAndSettle();
      expect(_extent(h), before);
      // Nor does a rebuild with new data move it.
      await _show(tester, h, count: 501);
      expect(_extent(h), before);
    });

    testWidgets("a manual extent ignores the strip until autoscale is back", (
      tester,
    ) async {
      var showVolume = false;
      final h = _bare(() => [if (showVolume) _volume(), _candles()]);
      await _show(tester, h);
      h.controller.setAutoscale(false);
      h.ctx.setValueExtent(90, 140);
      showVolume = true;
      await _show(tester, h);
      expect(_extent(h), (90, 140));

      h.controller.setAutoscale(true);
      await tester.pumpAndSettle();
      _expectFitted(h);
    });

    testWidgets("a line is then shaded to the bottom", (tester) async {
      final h = _bare(() => [_emptyVolume(), _shadedLine()]);
      await _show(tester, h);
      expect(await _alphaAt(tester, h, 0.74), 1);
      expect(await _alphaAt(tester, h, 0.77), 0);
      h.controller.setAutoscale(false);
      await tester.pumpAndSettle();
      expect(await _alphaAt(tester, h, 0.77), 1);
    });

    final gestures = <String, Future<void> Function(WidgetTester, Rect, Size)>{
      "dragging the value axis": (tester, chart, viewport) => tester.dragFrom(
        Offset(
          (chart.left + viewport.width + chart.right) / 2,
          chart.top + viewport.height / 2,
        ),
        const Offset(0, 40),
      ),
      "panning vertically": (tester, chart, viewport) => tester.dragFrom(
        chart.topLeft + viewport.center(Offset.zero),
        const Offset(0, 60),
      ),
    };
    for (final MapEntry(key: name, value: drag) in gestures.entries) {
      testWidgets("$name gives up the strip", (tester) async {
        final h = ChartHarness<int>(
          timeOf: minuteTime,
          crosshairEnabled: false,
          layers: () => [_emptyVolume(), _shadedLine()],
        );
        await _show(tester, h);
        expect(h.ctx.reservedBottomFraction, _strip);
        expect(await _alphaAt(tester, h, 0.9), 0);

        await drag(
          tester,
          tester.getRect(_chartFinder),
          Size(h.ctx.viewportWidth, h.ctx.viewportHeight),
        );
        await tester.pumpAndSettle();
        expect(h.controller.autoscale, isFalse);
        expect(h.ctx.reservedBottomFraction, 0);
        expect(await _alphaAt(tester, h, 0.9), 1);
      });
    }
  });

  testWidgets("a line that opted out of autoscale is shaded to the bottom", (
    tester,
  ) async {
    final h = _bare(
      () => [
        _emptyVolume(),
        LineLayer<int>(valueOf: (_) => 100),
        _shadedLine(contributesToExtent: false),
      ],
    );
    await _show(tester, h);
    expect(h.ctx.reservedBottomFraction, _strip);
    expect(await _alphaAt(tester, h, 0.9), 1);
  });
}
