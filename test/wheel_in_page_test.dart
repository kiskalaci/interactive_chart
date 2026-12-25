// Test plan section 4, TC-GEST-16: the wheel over a chart that is on a page
// that scrolls. See docs/poc_notes.md.
import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/time_axis/time_axis_gutter.dart";
import "package:interactive_chart/src/value_axis/value_axis_gutter.dart";

import "support/chart_harness.dart";
import "support/variants.dart";

final _chartFinder = find.byType(InteractiveChart<int>);

/// A chart at the top of a page much taller than the screen.
class _Page {
  _Page({
    this.panEnabled = true,
    this.zoomEnabled = true,
    this.extraLayers = const [],
  });

  final bool panEnabled;
  final bool zoomEnabled;
  final List<ChartLayer<int>> extraLayers;

  final controller = InteractiveChartController();
  late InteractiveChartContext ctx;
  final scroll = ScrollController();

  Future<void> pump(WidgetTester tester) async {
    addTearDown(scroll.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              SizedBox(
                height: 220,
                child: InteractiveChart<int>(
                  data: intSeries(0, 1000),
                  timeOf: minuteTime,
                  initialAnchor: ChartAnchor.left,
                  panEnabled: panEnabled,
                  zoomEnabled: zoomEnabled,
                  valueAxis: const ValueAxisConfig(),
                  timeAxis: const TimeAxisConfig(),
                  controller: controller,
                  layers: [
                    LineLayer<int>(valueOf: (i) => 100.0 + i % 11),
                    ...extraLayers,
                    ContextProbe<int>((c) => ctx = c),
                  ],
                ),
              ),
              const SizedBox(height: 5000),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _wheel(WidgetTester tester, Offset at, Offset delta) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
  await tester.sendEventToBinding(pointer.scroll(delta));
  await tester.pumpAndSettle();
}

void main() {
  group("TC-GEST-16 the wheel on a page that scrolls", () {
    testWidgets("over the chart it zooms, and the page stays", (tester) async {
      final page = _Page();
      await page.pump(tester);
      await _wheel(tester, tester.getCenter(_chartFinder), const Offset(0, 90));
      expect(page.ctx.slotExtent, lessThan(8));
      expect(page.scroll.offset, 0);
    });

    testWidgets("at the zoom limit the page still stays", (tester) async {
      final page = _Page();
      await page.pump(tester);
      final at = tester.getCenter(_chartFinder);
      await _wheel(tester, at, const Offset(0, 5000));
      expect(page.ctx.slotExtent, page.ctx.minSlotExtent);
      await _wheel(tester, at, const Offset(0, 90));
      expect(page.scroll.offset, 0);
    });

    testWidgets("over the time axis it zooms, and the page stays", (
      tester,
    ) async {
      final page = _Page();
      await page.pump(tester);
      final at = tester.getCenter(find.byType(TimeAxisGutter<int>));
      await _wheel(tester, at, const Offset(0, 90));
      expect(page.ctx.slotExtent, lessThan(8));
      expect(page.scroll.offset, 0);
    });

    testWidgets("over the value axis it zooms, and the page stays", (
      tester,
    ) async {
      final page = _Page();
      await page.pump(tester);
      final at = tester.getCenter(find.byType(ValueAxisGutter<int>));
      final span = page.ctx.valueMax - page.ctx.valueMin;

      // A sideways scroll means nothing there, so it changes nothing.
      await _wheel(tester, at, const Offset(90, 0));
      expect(page.controller.autoscale, isTrue);

      await _wheel(tester, at, const Offset(0, 90));
      expect(page.ctx.valueMax - page.ctx.valueMin, greaterThan(span));
      expect(page.scroll.offset, 0);
    });

    testWidgets("beside the chart it scrolls the page", (tester) async {
      final page = _Page();
      await page.pump(tester);
      final below = tester.getBottomLeft(_chartFinder) + const Offset(20, 20);
      await _wheel(tester, below, const Offset(0, 90));
      expect(page.scroll.offset, 90);
      expect(page.ctx.slotExtent, 8);
    });

    testWidgets("a chart that only pans has it until its end", (tester) async {
      final page = _Page(zoomEnabled: false);
      await page.pump(tester);
      final at = tester.getCenter(_chartFinder);
      await _wheel(tester, at, const Offset(0, 90));
      expect(page.ctx.scrollOffset, closeTo(90, 0.001));
      expect(page.scroll.offset, 0);

      await _wheel(tester, at, const Offset(0, 1000000));
      expect(page.ctx.scrollOffset, page.ctx.maxScrollOffset);
      expect(page.scroll.offset, 0);
      await _wheel(tester, at, const Offset(0, 60));
      expect(page.scroll.offset, 60);
    });

    testWidgets("a chart that does neither leaves it to the page", (
      tester,
    ) async {
      final page = _Page(panEnabled: false, zoomEnabled: false);
      await page.pump(tester);
      await _wheel(tester, tester.getCenter(_chartFinder), const Offset(0, 90));
      expect(page.scroll.offset, 90);
      expect(page.ctx.scrollOffset, 0);
      expect(page.ctx.slotExtent, 8);
    });

    testWidgets("a layer that scrolls has it before the chart", (tester) async {
      final inner = ScrollController();
      addTearDown(inner.dispose);
      final page = _Page(extraLayers: [_ScrollingLayer(inner)]);
      await page.pump(tester);
      await _wheel(tester, tester.getCenter(_chartFinder), const Offset(0, 90));
      expect(inner.offset, 90);
      expect(page.ctx.slotExtent, 8);
      expect(page.scroll.offset, 0);
    });
  });
}

/// A caller's own layer with a list in it, such as a legend.
class _ScrollingLayer extends ChartLayer<int> {
  _ScrollingLayer(this._controller);

  final ScrollController _controller;

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<int> data,
  }) => SingleChildScrollView(
    controller: _controller,
    child: const SizedBox(height: 2000, width: double.infinity),
  );
}
