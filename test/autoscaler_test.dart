// Autoscaler: when the layers are asked for their extents, and what the value
// extent becomes. How it looks in a chart is covered by value_scale_test.dart.
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/value_axis/autoscaler.dart";

import "support/chart_harness.dart";

class _RangeLayer extends ChartLayer<int> {
  _RangeLayer(this.range, {this.reservedBottomFraction = 0});

  final ValueRange? range;
  int asked = 0;

  @override
  final double reservedBottomFraction;

  @override
  ValueRange? extentFor({
    required List<int> data,
    required int start,
    required int end,
  }) {
    asked++;
    return range;
  }

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<int> data,
  }) => const SizedBox.shrink();
}

void main() {
  final data = intSeries(0, 500);
  late InteractiveChartContext ctx;
  late Autoscaler<int> autoscaler;

  setUp(() {
    ctx = InteractiveChartContext(initialAnchor: ChartAnchor.left)
      ..setViewportSize(400, 200)
      ..setSlotCount(data.length);
    autoscaler = Autoscaler<int>();
  });
  tearDown(() => ctx.dispose());

  void update(List<ChartLayer<int>> layers) =>
      autoscaler.update(ctx: ctx, data: data, layers: layers);

  test("asks the layers only when something changed", () {
    final layer = _RangeLayer((10, 20));
    update([layer]);
    expect(layer.asked, 1);
    update([layer]);
    expect(layer.asked, 1, reason: "nothing changed");

    ctx.panBy(80);
    update([layer]);
    expect(layer.asked, 2, reason: "other data came into view");

    autoscaler.markDirty();
    update([layer]);
    expect(layer.asked, 3, reason: "the data may have changed in place");
  });

  test("leaves a manual extent alone until it is switched back on", () {
    final layer = _RangeLayer((10, 20));
    update([layer]);
    final automatic = (ctx.valueMin, ctx.valueMax);
    ctx.zoomValueExtent(0.5, 15);
    final manual = (ctx.valueMin, ctx.valueMax);
    update([layer]);
    expect((ctx.valueMin, ctx.valueMax), manual);
    expect(layer.asked, 1);

    ctx.setAutoscale(true);
    update([layer]);
    expect((ctx.valueMin, ctx.valueMax), automatic);
  });

  test("covers every layer, with a margin", () {
    update([_RangeLayer((10, 20)), _RangeLayer(null), _RangeLayer((5, 15))]);
    expect(ctx.valueMin, closeTo(5 - 0.75, 1e-9));
    expect(ctx.valueMax, closeTo(20 + 0.75, 1e-9));
  });

  test("gives a flat series and an empty chart a usable extent", () {
    update([_RangeLayer((7, 7))]);
    expect(ctx.valueMin, lessThan(7));
    expect(ctx.valueMax, greaterThan(7));

    autoscaler.markDirty();
    update([]);
    expect(ctx.valueMin, lessThan(ctx.valueMax));
  });

  test("leaves room around a flat series, however large", () {
    for (final size in [0.0, 1e-300, 7.0, 1e9, 1e16, 2e18, 1e100, 1.7e308]) {
      for (final value in [size, -size]) {
        autoscaler.markDirty();
        update([_RangeLayer((value, value))]);
        expect(ctx.valueMin, lessThan(value), reason: "$value");
        expect(ctx.valueMax, greaterThan(value), reason: "$value");
        expect(ctx.valueMax.isFinite, isTrue, reason: "$value");
      }
    }
    // The largest double has none, but must not end up at infinity.
    autoscaler.markDirty();
    update([_RangeLayer((double.maxFinite, double.maxFinite))]);
    expect((ctx.valueMin, ctx.valueMax), (double.maxFinite, double.maxFinite));
  });

  test("keeps the tallest reserved strip free, unless autoscale is off", () {
    final layers = [
      _RangeLayer((0, 100)),
      _RangeLayer(null, reservedBottomFraction: 0.1),
      _RangeLayer(null, reservedBottomFraction: 0.2),
      _RangeLayer(null, reservedBottomFraction: 1),
    ];
    update(layers);
    expect(ctx.reservedBottomFraction, 0.2);
    // The lowest value with its margin sits on top of the strip.
    expect(ctx.yOf(-5), closeTo(200 * 0.8, 1e-9));

    ctx.setAutoscale(false);
    update(layers);
    expect(ctx.reservedBottomFraction, 0);
  });
}
