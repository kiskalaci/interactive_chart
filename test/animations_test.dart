// Animations (ChartAnimations): smooth autoscale, momentum pan, animated
// jump to the newest data, and the reveal on first show. Off by default.
import "dart:async";

import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";

import "support/chart_harness.dart";
import "support/variants.dart";

final _chartFinder = find.byType(InteractiveChart<int>);

const _smooth = ChartAnimations(
  autoscale: Duration(milliseconds: 300),
  fling: true,
  reveal: Duration(milliseconds: 400),
);

ChartHarness<int> _harness({
  required List<double> values,
  ChartAnimations animations = ChartAnimations.none,
  ChartAnchor anchor = ChartAnchor.left,
}) => ChartHarness<int>(
  timeOf: minuteTime,
  anchor: anchor,
  animations: animations,
  valueAxis: null,
  timeAxis: null,
  layers: () => [LineLayer<int>(valueOf: (i) => values[i])],
);

void main() {
  group("ChartAnimations", () {
    test("none is the default and smooth turns everything on", () {
      expect(ChartAnimations.none, ChartAnimations.none);
      // An equal instance built separately.
      // ignore: use_named_constants
      expect(ChartAnimations.none, const ChartAnimations());
      expect(ChartAnimations.none.autoscale, isNull);
      expect(ChartAnimations.none.fling, isFalse);
      expect(ChartAnimations.none.reveal, isNull);
      expect(ChartAnimations.none.latest, isNull);
      expect(ChartAnimations.smooth.autoscale, isNotNull);
      expect(ChartAnimations.smooth.fling, isTrue);
      expect(ChartAnimations.smooth.reveal, isNotNull);
      expect(ChartAnimations.smooth.latest, isNotNull);
      // ignore: use_named_constants
      const rebuilt = ChartAnimations(
        autoscale: Duration(milliseconds: 250),
        fling: true,
        reveal: Duration(milliseconds: 700),
        latest: Duration(milliseconds: 250),
      );
      expect(rebuilt, ChartAnimations.smooth);
      expect(rebuilt.hashCode, ChartAnimations.smooth.hashCode);
      expect(rebuilt, isNot(ChartAnimations.none));
    });
  });

  group("smooth autoscale", () {
    /// Rising values, so a pan to the right brings higher values into view.
    final values = [for (var i = 0; i < 400; i++) 100.0 + i];

    testWidgets("the first layout snaps to the data", (tester) async {
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 400)));
      await tester.pump();
      final visibleMax = 100.0 + h.ctx.visibleEnd - 1;
      expect(h.ctx.valueMax, greaterThanOrEqualTo(visibleMax));
      expect(h.ctx.valueMax, lessThan(visibleMax + 100));
      await tester.pumpAndSettle();
    });

    testWidgets("a pan that changes the extent eases to the new one", (
      tester,
    ) async {
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      final before = (h.ctx.valueMin, h.ctx.valueMax);

      h.ctx.panBy(h.ctx.viewportWidth * 0.6);
      await tester.pump(); // the target is set; the extent has not moved yet
      await tester.pump(const Duration(milliseconds: 100));
      final mid = (h.ctx.valueMin, h.ctx.valueMax);
      expect(mid.$2, greaterThan(before.$2), reason: "moving up");

      await tester.pumpAndSettle();
      final after = (h.ctx.valueMin, h.ctx.valueMax);
      expect(after.$2, greaterThan(mid.$2), reason: "still short of the end");
      // The settled extent is exactly what autoscale snaps to.
      final snap = _harness(values: values);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(snap.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      snap.ctx.jumpTo(h.ctx.scrollOffset);
      await tester.pumpAndSettle();
      expect(after.$1, closeTo(snap.ctx.valueMin, 1e-9));
      expect(after.$2, closeTo(snap.ctx.valueMax, 1e-9));
    });

    testWidgets("it takes about the configured duration", (tester) async {
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      h.ctx.panBy(h.ctx.viewportWidth * 0.6);
      await tester.pump();
      final start = h.ctx.valueMax;
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 300));
      final late = h.ctx.valueMax;
      await tester.pumpAndSettle();
      final end = h.ctx.valueMax;
      // 300 ms in, it has covered most of the distance, not all.
      expect((late - start) / (end - start), inInclusiveRange(0.85, 0.999));
    });

    testWidgets("with no animation it snaps at once", (tester) async {
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      final before = h.ctx.valueMax;
      h.ctx.panBy(h.ctx.viewportWidth * 0.6);
      await tester.pump();
      final after = h.ctx.valueMax;
      expect(after, greaterThan(before));
      await tester.pump(const Duration(milliseconds: 400));
      expect(h.ctx.valueMax, after);
    });

    testWidgets("a live tick eases and a new target mid-way turns around", (
      tester,
    ) async {
      final live = [for (var i = 0; i < 50; i++) 10.0];
      final h = _harness(
        animations: _smooth,
        values: live,
        anchor: ChartAnchor.right,
      );
      final data = intSeries(0, 50);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      final flat = h.ctx.valueMax;

      live[49] = 100;
      await tester.pumpWidget(h.app(data));
      await tester.pump(const Duration(milliseconds: 100));
      final rising = h.ctx.valueMax;
      expect(rising, greaterThan(flat));
      expect(rising, lessThan(100));

      live[49] = 10; // back down before it got there
      await tester.pumpWidget(h.app(data));
      await tester.pump(const Duration(milliseconds: 60));
      expect(h.ctx.valueMax, lessThan(rising + 30));
      await tester.pumpAndSettle();
      expect(h.ctx.valueMax, closeTo(flat, 1e-6));
    });

    testWidgets("turning autoscale off stops the animation where it is", (
      tester,
    ) async {
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      h.ctx.panBy(h.ctx.viewportWidth * 0.6);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      h.controller.setAutoscale(false);
      await tester.pump();
      final frozen = (h.ctx.valueMin, h.ctx.valueMax);
      await tester.pump(const Duration(milliseconds: 500));
      expect((h.ctx.valueMin, h.ctx.valueMax), frozen);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets("it does not call the range callbacks on every frame", (
      tester,
    ) async {
      var calls = 0;
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(
        MaterialApp(
          home: InteractiveChart<int>(
            data: intSeries(0, 400),
            timeOf: minuteTime,
            initialAnchor: ChartAnchor.left,
            animations: _smooth,
            controller: h.controller,
            onVisibleRangeChanged: (_, _) => calls++,
            layers: [
              LineLayer<int>(valueOf: (i) => values[i]),
              ContextProbe<int>((c) => h.ctx = c),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      h.ctx.panBy(h.ctx.viewportWidth * 0.6);
      await tester.pump();
      final afterPan = calls;
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(calls, afterPan);
    });
  });

  group("momentum pan", () {
    testWidgets("a fast drag keeps gliding after release, then stops", (
      tester,
    ) async {
      final values = List<double>.filled(3000, 10);
      final h = _harness(
        animations: _smooth,
        values: values,
        anchor: ChartAnchor.right,
      );
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      final start = h.ctx.scrollOffset;

      final gesture = await tester.startGesture(tester.getCenter(_chartFinder));
      for (var k = 0; k < 8; k++) {
        await gesture.moveBy(
          const Offset(30, 0),
          timeStamp: Duration(milliseconds: 16 * (k + 1)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      final atRelease = h.ctx.scrollOffset;
      await gesture.up();
      await tester.pump();
      expect(atRelease, lessThan(start)); // dragged right: content moved
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.ctx.scrollOffset, lessThan(atRelease), reason: "gliding");
      await tester.pumpAndSettle();
      final settled = h.ctx.scrollOffset;
      expect(settled, lessThan(atRelease - 100));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets("without it a release stops the chart where it is", (
      tester,
    ) async {
      final values = List<double>.filled(3000, 10);
      final h = _harness(
        animations: const ChartAnimations(
          autoscale: Duration(milliseconds: 100),
        ),
        values: values,
        anchor: ChartAnchor.right,
      );
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(_chartFinder));
      for (var k = 0; k < 8; k++) {
        await gesture.moveBy(
          const Offset(30, 0),
          timeStamp: Duration(milliseconds: 16 * (k + 1)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      final atRelease = h.ctx.scrollOffset;
      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, atRelease);
    });

    testWidgets("a mouse drag does not fling", (tester) async {
      final values = List<double>.filled(3000, 10);
      final h = _harness(
        animations: _smooth,
        values: values,
        anchor: ChartAnchor.right,
      );
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(_chartFinder),
        kind: PointerDeviceKind.mouse,
      );
      for (var k = 0; k < 8; k++) {
        await gesture.moveBy(
          const Offset(30, 0),
          timeStamp: Duration(milliseconds: 16 * (k + 1)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      final atRelease = h.ctx.scrollOffset;
      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, atRelease);
    });

    testWidgets("a touch while gliding stops it", (tester) async {
      final values = List<double>.filled(3000, 10);
      final h = _harness(
        animations: _smooth,
        values: values,
        anchor: ChartAnchor.right,
      );
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(_chartFinder));
      for (var k = 0; k < 8; k++) {
        await gesture.moveBy(
          const Offset(30, 0),
          timeStamp: Duration(milliseconds: 16 * (k + 1)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
      final tap = await tester.startGesture(tester.getCenter(_chartFinder));
      final held = h.ctx.scrollOffset;
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.ctx.scrollOffset, held);
      await tap.up();
      await tester.pumpAndSettle();
    });

    testWidgets("dragging the crosshair does not fling the chart", (
      tester,
    ) async {
      final values = List<double>.filled(3000, 10);
      final h = _harness(
        animations: _smooth,
        values: values,
        anchor: ChartAnchor.right,
      );
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      final start = h.ctx.scrollOffset;
      final gesture = await tester.startGesture(tester.getCenter(_chartFinder));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(h.controller.highlightedIndex, isNotNull);
      for (var k = 0; k < 8; k++) {
        await gesture.moveBy(
          const Offset(30, 0),
          timeStamp: Duration(milliseconds: 600 + 16 * (k + 1)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, start);
    });

    testWidgets("it stops at the edge without errors", (tester) async {
      final values = List<double>.filled(400, 10);
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      // Fling hard to the left edge of the data (offset 0 at the start).
      h.ctx.panBy(500);
      await tester.pump();
      final gesture = await tester.startGesture(tester.getCenter(_chartFinder));
      for (var k = 0; k < 6; k++) {
        await gesture.moveBy(
          const Offset(80, 0),
          timeStamp: Duration(milliseconds: 16 * (k + 1)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group("animateToLatest", () {
    testWidgets("glides to the newest data and stays against the edge", (
      tester,
    ) async {
      final values = List<double>.filled(2000, 10);
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      final latest = h.ctx.contentExtent - h.ctx.viewportWidth;
      expect(h.ctx.scrollOffset, 0);

      var done = false;
      unawaited(
        h.controller
            .animateToLatest(duration: const Duration(milliseconds: 400))
            .then((_) => done = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.ctx.scrollOffset, inExclusiveRange(0, latest));
      expect(done, isFalse);
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(h.ctx.scrollOffset, closeTo(latest, 1e-6));

      // Pinned: a narrower viewport keeps the newest bar at the edge.
      await tester.pumpWidget(h.app(intSeries(0, 2000), width: 300));
      await tester.pumpAndSettle();
      expect(
        h.ctx.scrollOffset,
        closeTo(h.ctx.contentExtent - h.ctx.viewportWidth, 1e-6),
      );
    });

    testWidgets("a touch interrupts it where it is, with no pin", (
      tester,
    ) async {
      final values = List<double>.filled(2000, 10);
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      var done = false;
      unawaited(
        h.controller
            .animateToLatest(duration: const Duration(seconds: 1))
            .then((_) => done = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final gesture = await tester.startGesture(tester.getCenter(_chartFinder));
      final held = h.ctx.scrollOffset;
      await tester.pump(const Duration(milliseconds: 600));
      expect(h.ctx.scrollOffset, held);
      expect(done, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, held);
    });

    testWidgets("a second call replaces the first", (tester) async {
      final values = List<double>.filled(2000, 10);
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      final first = h.controller.animateToLatest(
        duration: const Duration(seconds: 1),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final second = h.controller.animateToLatest(
        duration: const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      await first;
      await second;
      expect(
        h.ctx.scrollOffset,
        closeTo(h.ctx.contentExtent - h.ctx.viewportWidth, 1e-6),
      );
    });

    testWidgets("a zero duration jumps, and an unattached controller is a "
        "no-op", (tester) async {
      final values = List<double>.filled(2000, 10);
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      await h.controller.animateToLatest(duration: Duration.zero);
      expect(
        h.ctx.scrollOffset,
        closeTo(h.ctx.contentExtent - h.ctx.viewportWidth, 1e-6),
      );
      await InteractiveChartController().animateToLatest();
    });

    testWidgets("jumpToStart goes to the oldest data", (tester) async {
      final values = List<double>.filled(2000, 10);
      final h = _harness(values: values, anchor: ChartAnchor.right);
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, greaterThan(0));
      h.controller.jumpToStart();
      await tester.pump();
      expect(h.ctx.scrollOffset, 0);
      expect(h.controller.visibleRange.$1, 0);
      InteractiveChartController().jumpToStart(); // unattached: a no-op
    });

    testWidgets("disposing the chart mid-glide is harmless", (tester) async {
      final values = List<double>.filled(2000, 10);
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 2000)));
      await tester.pumpAndSettle();
      final glide = h.controller.animateToLatest(
        duration: const Duration(seconds: 1),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await glide;
      expect(tester.takeException(), isNull);
    });
  });

  group("reveal", () {
    /// How much of the viewport is revealed, 0 to 1.
    double revealed(WidgetTester tester) {
      final clips = tester
          .widgetList<ClipRect>(
            find.descendant(of: _chartFinder, matching: find.byType(ClipRect)),
          )
          .where((c) => c.clipper != null);
      if (clips.isEmpty) {
        return 1;
      }
      return clips.single.clipper!.getClip(const Size(100, 50)).width / 100;
    }

    testWidgets("sweeps in from the left, then clips no more", (tester) async {
      final values = List<double>.filled(100, 10);
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 100)));
      expect(revealed(tester), 0);
      await tester.pump(const Duration(milliseconds: 100));
      final early = revealed(tester);
      await tester.pump(const Duration(milliseconds: 100));
      final later = revealed(tester);
      expect(early, inExclusiveRange(0, 1));
      expect(later, greaterThan(early));
      await tester.pumpAndSettle();
      expect(revealed(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets("not at all without a duration", (tester) async {
      final values = List<double>.filled(100, 10);
      final h = _harness(values: values);
      await tester.pumpWidget(h.app(intSeries(0, 100)));
      expect(revealed(tester), 1);
    });

    testWidgets("new data afterwards does not replay it", (tester) async {
      final values = List<double>.filled(101, 10);
      final h = _harness(animations: _smooth, values: values);
      await tester.pumpWidget(h.app(intSeries(0, 100)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(h.app(intSeries(0, 101)));
      await tester.pump();
      expect(revealed(tester), 1);
    });
  });
}
