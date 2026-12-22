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
        candidates: TickCandidates.of(times, realCount: 2900),
      );
      expect(
        [for (final m in b) (m.index, m.weight, m.projected)],
        [for (final m in a) (m.index, m.weight, m.projected)],
      );
    }
  });

  test("candidates extended bar by bar equal candidates built at once", () {
    final all = [for (var i = 0; i < 2500; i++) minuteTime(i * 3 + 900)];
    final grown = TickCandidates(all.sublist(0, 800))
      ..setProjected(projectTimes(all.sublist(0, 800), 64));
    for (var end = 801; end <= all.length; end += 37) {
      grown
        ..appendReal(all.sublist(grown.realCount, end))
        ..setProjected(projectTimes(grown.real, 64));
      final whole = TickCandidates(all.sublist(0, end))
        ..setProjected(projectTimes(all.sublist(0, end), 64));
      for (final extent in [0.5, 4.0, 25.0]) {
        List<(int, Object, bool, DateTime)> marks(TickCandidates c) => [
          for (final m in buildTickMarks(slotExtent: extent, candidates: c))
            (m.index, m.weight, m.projected, m.time),
        ];
        expect(marks(grown), marks(whole), reason: "end=$end extent=$extent");
      }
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

  group("appending bars", () {
    /// The marks as a comparable list.
    List<(int, Object, bool, DateTime)> marksOf(ChartHarness<int> h) => [
      for (final m in h.ctx.timeTicks) (m.index, m.weight, m.projected, m.time),
    ];

    testWidgets("does not call timeOf for the existing series again", (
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
      );
      var count = 20000;
      await tester.pumpWidget(h.app(intSeries(0, count)));
      await tester.pumpAndSettle();

      // A live feed: a new bar every few updates, a new list each time.
      final before = calls;
      for (var i = 0; i < 25; i++) {
        count++;
        await tester.pumpWidget(h.app(intSeries(0, count)));
        await tester.pump();
      }
      // Each append may look at the new bar, the ends of the old series and
      // a handful of bisection steps, but nowhere near the 20000 existing
      // bars: 25 appends of a full remap would be half a million calls.
      expect(calls - before, lessThan(25 * 60));
    });

    testWidgets("gives the marks of a chart mounted on the final data", (
      tester,
    ) async {
      useLargeSurface(tester);
      // Start just before the series crosses a day, an hour and a minute
      // boundary, so appended bars bring heavier marks.
      const start = 24 * 60 - 130;
      final live = ChartHarness<int>(
        timeOf: minuteTime,
        layers: () => const [],
      );
      var count = 3000;
      await tester.pumpWidget(live.app(intSeries(start, start + count)));
      await tester.pumpAndSettle();
      for (var i = 0; i < 400; i++) {
        count++;
        await tester.pumpWidget(live.app(intSeries(start, start + count)));
        await tester.pump();
      }

      final fresh = ChartHarness<int>(
        timeOf: minuteTime,
        layers: () => const [],
      );
      await tester.pumpWidget(fresh.app(intSeries(start, start + count)));
      await tester.pumpAndSettle();
      // The same zoom, so the same selection.
      live.ctx.setSlotExtentAndScroll(
        fresh.ctx.slotExtent,
        live.ctx.scrollOffset,
      );
      await tester.pumpAndSettle();

      expect(marksOf(live), marksOf(fresh));
    });

    testWidgets("an edit of the newest bar in place keeps the marks", (
      tester,
    ) async {
      useLargeSurface(tester);
      final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      final before = marksOf(h);
      // Same length, same times: only the newest datum "changed".
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      expect(marksOf(h), before);
    });

    testWidgets("a series that is not an append is rebuilt", (tester) async {
      useLargeSurface(tester);
      final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
      await tester.pumpWidget(h.app(intSeries(0, 3000)));
      await tester.pumpAndSettle();
      // Longer, but starting a day later: not the old series plus more.
      await tester.pumpWidget(h.app(intSeries(24 * 60, 24 * 60 + 3500)));
      await tester.pumpAndSettle();
      final fresh = ChartHarness<int>(
        timeOf: minuteTime,
        layers: () => const [],
      );
      await tester.pumpWidget(fresh.app(intSeries(24 * 60, 24 * 60 + 3500)));
      await tester.pumpAndSettle();
      expect(marksOf(h).first.$4, marksOf(fresh).first.$4);
    });
  });
}
