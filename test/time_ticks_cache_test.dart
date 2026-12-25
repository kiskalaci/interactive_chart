// Zooming reselects the time marks, but must not map the whole series through
// `timeOf` or weigh it again: that cost grew with the data length and made a
// pinch drop frames (see docs/poc_notes.md).
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/time_axis/time_tick_cache.dart";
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

  test("a new timeOf closure on every call is not a change", () {
    // Callers often write the closure inline, so it is new on each build.
    var calls = 0;
    final cache = TimeTickCache<int>();
    final data = intSeries(0, 1000);
    List<TickMark> marks() => cache.marksFor(
      data: data,
      timeOf: (i) {
        calls++;
        return minuteTime(i);
      },
      slotExtent: 8,
      projectedSlotCount: 20,
    );
    final first = marks();
    final afterFirst = calls;
    expect(marks(), same(first));
    expect(calls, afterFirst);
  });

  test("the slot gap decides the marks", () {
    final times = [for (var i = 0; i < 3000; i++) minuteTime(i * 7)];
    List<int> marksAt(double extent) => [
      for (final m in buildTickMarks(
        times: times,
        realCount: 2900,
        slotExtent: extent,
      ))
        m.index,
    ];
    final byGap = <int, List<int>>{};
    var shared = 0;
    for (var extent = 0.5; extent < 64; extent *= 1.05) {
      final gap = tickIndexGap(extent);
      final marks = marksAt(extent);
      if (byGap[gap] case final seen?) {
        shared++;
        expect(marks, seen, reason: "extent $extent, gap $gap");
      }
      byGap[gap] = marks;
    }
    expect(shared, greaterThan(20));
  });

  testWidgets("zooming back reuses the marks, and new times drop them", (
    tester,
  ) async {
    useLargeSurface(tester);
    final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
    await tester.pumpWidget(h.app(intSeries(0, 2000)));
    await tester.pumpAndSettle();
    Future<List<TickMark>> marksAt(double extent) async {
      h.ctx.setSlotExtentAndScroll(extent, h.ctx.scrollOffset);
      await tester.pump();
      return h.ctx.timeTicks;
    }

    final at30 = await marksAt(30);
    // Another zoom bucket, but still two slots between marks.
    expect(tickIndexGap(50), tickIndexGap(30));
    expect(await marksAt(50), same(at30));
    expect(await marksAt(8), isNot(same(at30)));
    expect(await marksAt(30), same(at30));

    // A new list with the same times, as a live price update delivers.
    await tester.pumpWidget(h.app(intSeries(0, 2000)));
    await marksAt(8);
    expect(await marksAt(30), same(at30));

    // The same length, a day later.
    await tester.pumpWidget(
      h.app([for (var i = 0; i < 2000; i++) i + 24 * 60]),
    );
    await marksAt(8);
    final later = await marksAt(30);
    expect(later, isNot(same(at30)));
    expect(later.first.time, isNot(at30.first.time));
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

  testWidgets("a series of the same length gets its own marks at once", (
    tester,
  ) async {
    useLargeSurface(tester);
    List<(int, DateTime)> marksOf(ChartHarness<int> h) => [
      for (final m in h.ctx.timeTicks) (m.index, m.time),
    ];
    Future<List<(int, DateTime)>> fresh(List<int> data) async {
      final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      return marksOf(h);
    }

    final minutes = intSeries(0, 300);
    final days = [for (var i = 0; i < 300; i++) i * 24 * 60];
    // Starts at the same time as the minutes, so only the end differs.
    expect(days.first, minutes.first);
    final expectedDays = await fresh(days);
    final moved = intSeries(1, 301);
    final expectedMoved = await fresh(moved);
    await tester.pumpWidget(const SizedBox());

    // Another interval, without a zoom in between.
    final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
    await tester.pumpWidget(h.app(minutes));
    await tester.pumpAndSettle();
    await tester.pumpWidget(h.app(days));
    await tester.pumpAndSettle();
    expect(marksOf(h), expectedDays);

    // A window that moves on by a bar, in one list that is changed in place.
    final window = intSeries(0, 300);
    await tester.pumpWidget(h.app(window));
    await tester.pumpAndSettle();
    window
      ..removeAt(0)
      ..add(300);
    await tester.pumpWidget(h.app(window));
    await tester.pumpAndSettle();
    expect(marksOf(h), expectedMoved);
  });

  group("other times in the middle, between the same first and last", () {
    /// 300 one-minute bars with a break of ten hours after bar [at].
    List<int> withBreakAfter(int at) => [
      for (var i = 0; i < at; i++) i,
      for (var i = at; i < 300; i++) i + 600,
    ];
    final before = withBreakAfter(100);
    final after = withBreakAfter(200);

    List<(int, DateTime)> marksOf(ChartHarness<int> h) => [
      for (final m in h.ctx.timeTicks) (m.index, m.time),
    ];
    Future<List<(int, DateTime)>> fresh(
      WidgetTester tester,
      List<int> data,
    ) async {
      final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
      await tester.pumpWidget(h.app(data));
      await tester.pumpAndSettle();
      final marks = marksOf(h);
      await tester.pumpWidget(const SizedBox());
      return marks;
    }

    for (final (name, target) in [
      ("of the same length", after),
      ("with bars added", [...after, 900, 901]),
    ]) {
      testWidgets("$name, in a new list", (tester) async {
        useLargeSurface(tester);
        final expected = await fresh(tester, target);
        final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
        await tester.pumpWidget(h.app(before));
        await tester.pumpAndSettle();
        expect(marksOf(h), isNot(expected));
        await tester.pumpWidget(h.app(target));
        await tester.pumpAndSettle();
        expect(marksOf(h), expected);
      });

      testWidgets("$name, in the same list", (tester) async {
        useLargeSurface(tester);
        final expected = await fresh(tester, target);
        final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
        final data = [...before];
        await tester.pumpWidget(h.app(data));
        await tester.pumpAndSettle();
        data
          ..clear()
          ..addAll(target);
        await tester.pumpWidget(h.app(data));
        await tester.pumpAndSettle();
        expect(marksOf(h), expected);
      });
    }
  });

  test("a live price reads the times of replaced bars only", () {
    var calls = 0;
    var data = [for (var i = 0; i < 5000; i++) (at: minuteTime(i), price: 1)];
    final cache = TimeTickCache<({DateTime at, int price})>();
    var revision = 0;
    List<TickMark> marks() => cache.marksFor(
      data: data,
      timeOf: (bar) {
        calls++;
        return bar.at;
      },
      dataRevision: revision++,
      slotExtent: 8,
      projectedSlotCount: 20,
    );
    final first = marks();
    for (var price = 2; price < 6; price++) {
      calls = 0;
      data = [...data]..[4999] = (at: minuteTime(4999), price: price);
      expect(marks(), same(first));
      expect(calls, lessThanOrEqualTo(2));
    }
  });

  test("a live price as a new list looks at the ends of the series only", () {
    var calls = 0;
    final cache = TimeTickCache<int>();
    List<TickMark> marks(int revision) => cache.marksFor(
      data: intSeries(0, 5000),
      timeOf: (i) {
        calls++;
        return minuteTime(i);
      },
      dataRevision: revision,
      slotExtent: 8,
      projectedSlotCount: 20,
    );
    final first = marks(0);
    calls = 0;
    expect(marks(1), same(first));
    expect(calls, lessThanOrEqualTo(2));
  });

  testWidgets("the marks come back when emptied data is filled again", (
    tester,
  ) async {
    useLargeSurface(tester);
    final h = ChartHarness<int>(timeOf: minuteTime, layers: () => const []);
    await tester.pumpWidget(h.app(intSeries(0, 300)));
    await tester.pumpAndSettle();
    final before = h.ctx.timeTicks.map((m) => m.index).toList();
    expect(before, isNotEmpty);

    // Cleared and loaded again at the same zoom and length, as an app does
    // when it switches to another symbol.
    await tester.pumpWidget(h.app(const []));
    await tester.pumpAndSettle();
    expect(h.ctx.timeTicks, isEmpty);
    await tester.pumpWidget(h.app(intSeries(0, 300)));
    await tester.pumpAndSettle();
    expect(h.ctx.timeTicks.map((m) => m.index), before);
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
