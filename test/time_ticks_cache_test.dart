// Zooming reselects the time marks, but must not map the whole series through
// `timeOf` or weigh it again: that cost grew with the data length and made a
// pinch drop frames (see docs/poc_notes.md).
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

import "support/chart_harness.dart";

void main() {
  testWidgets("zooming does not call timeOf for the series again", (
    tester,
  ) async {
    useLargeSurface(tester);
    var calls = 0;
    final h = ChartHarness<int>(
      timeOf: (i) {
        calls++;
        return minuteTime(i);
      },
      layers: () => const [],
      anchor: ChartAnchor.right,
    );
    final data = intSeries(0, 5000);
    await tester.pumpWidget(h.app(data));
    await tester.pumpAndSettle();
    final afterMount = calls;
    expect(afterMount, greaterThan(0));

    var steps = 0;
    final ticksSeen = <int>{};
    for (var extent = 4.0; extent <= 48; extent *= 1.12) {
      h.ctx.setSlotExtentAndScroll(extent, h.ctx.scrollOffset);
      await tester.pump();
      ticksSeen.add(h.ctx.timeTicks.length);
      steps++;
    }
    expect(steps, greaterThan(20));
    // The zoom really changed which marks are selected...
    expect(ticksSeen.length, greaterThan(1));
    // ...without a single further look at the data's times.
    expect(calls, afterMount);
  });

  test("marks from precomputed candidates equal marks computed in place", () {
    final times = [for (var i = 0; i < 3000; i++) minuteTime(i * 7)];
    for (final extent in [0.5, 3.0, 8.0, 40.0]) {
      final a = buildTickMarks(
        times: times,
        realCount: 2900,
        slotExtent: extent,
      );
      final b = buildTickMarks(
        times: times,
        realCount: 2900,
        slotExtent: extent,
        candidates: TickCandidates.of(times),
      );
      expect(
        [for (final m in b) (m.index, m.weight, m.projected)],
        [for (final m in a) (m.index, m.weight, m.projected)],
      );
    }
  });

  testWidgets("new data of the same length is picked up on the next zoom", (
    tester,
  ) async {
    useLargeSurface(tester);
    final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
    await tester.pumpWidget(h.app(intSeries(0, 2000)));
    await tester.pumpAndSettle();
    final before = h.ctx.timeTicks.map((m) => m.time).toList();

    // Same length, every time moved a day later: a new list instance.
    await tester.pumpWidget(
      h.app([for (var i = 0; i < 2000; i++) i + 24 * 60]),
    );
    h.ctx.setSlotExtentAndScroll(30, h.ctx.scrollOffset);
    await tester.pumpAndSettle();
    h.ctx.setSlotExtentAndScroll(8, h.ctx.scrollOffset);
    await tester.pumpAndSettle();
    final after = h.ctx.timeTicks.map((m) => m.time).toList();
    expect(after.first, isNot(before.first));
  });
}
