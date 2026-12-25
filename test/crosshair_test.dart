// Test plan section 9: crosshair and readouts (TC-CROSS-*). TC-CROSS-06 is in
// test/known_gaps_test.dart. See docs/poc_notes.md.
import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";

import "support/chart_harness.dart";
import "support/crosshair_labels.dart";
import "support/variants.dart";

const _lineColor = Color(0xFF111AAA);
const _badgeColor = Color(0xFF222BBB);

final _chartFinder = find.byType(InteractiveChart<int>);

CrosshairLayer<int> _crosshair({bool withValue = true}) => CrosshairLayer<int>(
  valueOf: withValue ? (i) => 100.0 + i % 20 : null,
  lineColor: _lineColor,
  rightBuilder: valueLabel(background: _badgeColor),
  bottomBuilder: timeLabel(background: _badgeColor),
);

ChartHarness<int> _chart({
  bool crosshairEnabled = true,
  ChartAnchor anchor = ChartAnchor.left,
  CrosshairLayer<int>? crosshair,
  DateTime Function(int)? timeOf,
}) => ChartHarness<int>(
  timeOf: timeOf ?? minuteTime,
  anchor: anchor,
  crosshairEnabled: crosshairEnabled,
  valueAxis: null,
  timeAxis: null,
  layers: () => [
    LineLayer<int>(valueOf: (i) => 100.0 + i % 20),
    crosshair ?? _crosshair(),
  ],
);

Future<ChartHarness<int>> _pump(
  WidgetTester tester, {
  int count = 400,
  bool crosshairEnabled = true,
  ChartAnchor anchor = ChartAnchor.left,
  CrosshairLayer<int>? crosshair,
  DateTime Function(int)? timeOf,
}) async {
  final h = _chart(
    crosshairEnabled: crosshairEnabled,
    anchor: anchor,
    crosshair: crosshair,
    timeOf: timeOf,
  );
  await tester.pumpWidget(h.app(intSeries(0, count)));
  await tester.pumpAndSettle();
  return h;
}

Finder get _lines => find.byWidgetPredicate(
  (w) => w is ColoredBox && w.color == _lineColor,
  description: "crosshair line",
);

Finder get _badges => find.byWidgetPredicate(
  (w) => w is CrosshairBadge && w.background == _badgeColor,
  description: "crosshair badge",
);

List<String> _badgeTexts(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: _badges, matching: find.byType(Text)),
  ))
    t.data!,
];

Future<TestGesture> _hover(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: at);
  await mouse.moveTo(at + const Offset(0.5, 0));
  await tester.pump();
  return mouse;
}

Offset _slotPoint(WidgetTester tester, ChartHarness<int> h, int i) =>
    tester.getTopLeft(_chartFinder) + Offset(h.ctx.xOf(i), 100);

void main() {
  group("TC-CROSS-01 hover over a real slot", () {
    testWidgets("lines, value badge and time badge", (tester) async {
      final h = await _pump(tester);
      final origin = tester.getTopLeft(_chartFinder);
      await _hover(tester, _slotPoint(tester, h, 12));

      expect(h.controller.highlightedIndex, 12);
      // A vertical and a horizontal line.
      expect(_lines, findsNWidgets(2));
      final rects = [for (var i = 0; i < 2; i++) tester.getRect(_lines.at(i))];
      final vertical = rects.firstWhere((r) => r.width == 1);
      final horizontal = rects.firstWhere((r) => r.height == 1);
      expect(
        vertical.left - origin.dx,
        closeTo(h.ctx.snap(h.ctx.xOf(12)), 1e-6),
      );
      expect(vertical.height, h.ctx.viewportHeight);
      expect(
        horizontal.top - origin.dy,
        closeTo(h.ctx.snap(h.ctx.yOf(112)), 1e-6),
      );
      expect(horizontal.width, h.ctx.viewportWidth);

      // Value badge with two decimals, then the time badge.
      final texts = _badgeTexts(tester);
      expect(texts, hasLength(2));
      expect(texts, contains("112.00"));
    });

    testWidgets("the readout moves with the pointer", (tester) async {
      final h = await _pump(tester);
      final mouse = await _hover(tester, _slotPoint(tester, h, 5));
      expect(h.controller.highlightedIndex, 5);
      await mouse.moveTo(_slotPoint(tester, h, 30));
      await tester.pump();
      expect(h.controller.highlightedIndex, 30);
      expect(_badgeTexts(tester), contains("110.00")); // 100 + 30 % 20
    });

    testWidgets("it snaps to the slot centre, not the pointer", (tester) async {
      final h = await _pump(tester);
      final origin = tester.getTopLeft(_chartFinder);
      // Anywhere inside slot 9 (x from 72 to 80).
      await _hover(tester, origin + const Offset(73, 100));
      final vertical = [
        for (var i = 0; i < 2; i++) tester.getRect(_lines.at(i)),
      ].firstWhere((r) => r.width == 1);
      expect(vertical.left - origin.dx, closeTo(h.ctx.xOf(9), 1e-6));
    });
  });

  group("time badge precision (R-TIME-16)", () {
    testWidgets("minute bars show the time of day, not just the date", (
      tester,
    ) async {
      DateTime morning(int i) =>
          DateTime(2024, 1, 1, 9).add(Duration(minutes: i));
      final h = await _pump(tester, timeOf: morning);
      await _hover(tester, _slotPoint(tester, h, 12)); // 09:12
      final time = _badgeTexts(tester).firstWhere((t) => t.contains("-"));
      expect(time, contains("2024-01-01"));
      expect(time, contains("09:12"));
    });

    testWidgets("second bars show seconds", (tester) async {
      DateTime t(int i) =>
          DateTime(2024, 3, 5, 9, 30).add(Duration(seconds: 10 * i));
      final h = await _pump(tester, timeOf: t);
      await _hover(tester, _slotPoint(tester, h, 7)); // 09:31:10
      final time = _badgeTexts(tester).firstWhere((x) => x.contains("-"));
      expect(time, contains("09:31:10"));
    });

    testWidgets("daily bars show the date only", (tester) async {
      DateTime t(int i) => DateTime(2024, 3, 5).add(Duration(days: i));
      final h = await _pump(tester, timeOf: t);
      await _hover(tester, _slotPoint(tester, h, 3));
      final time = _badgeTexts(tester).firstWhere((x) => x.contains("-"));
      expect(time, "2024-03-08");
    });
  });

  testWidgets("TC-CROSS-02 pointer exit clears the crosshair", (tester) async {
    final h = await _pump(tester);
    final mouse = await _hover(tester, _slotPoint(tester, h, 12));
    expect(h.controller.highlightedIndex, 12);
    expect(_lines, findsNWidgets(2));

    await mouse.moveTo(
      tester.getBottomRight(_chartFinder) + const Offset(40, 40),
    );
    await tester.pump();
    expect(h.controller.highlightedIndex, isNull);
    expect(_lines, findsNothing);
    expect(_badges, findsNothing);
  });

  group("touch", () {
    testWidgets(
      "TC-CROSS-03 long-press drag follows the finger, release clears",
      (tester) async {
        final h = await _pump(tester);
        final start = _slotPoint(tester, h, 10);
        final finger = await tester.startGesture(start);
        await tester.pump(const Duration(milliseconds: 600)); // long press
        expect(h.controller.highlightedIndex, 10);

        await finger.moveTo(_slotPoint(tester, h, 25));
        await tester.pump();
        expect(h.controller.highlightedIndex, 25);
        expect(_lines, findsNWidgets(2));
        // The chart did not pan underneath the finger.
        expect(h.ctx.scrollOffset, 0);

        await finger.up();
        await tester.pump();
        expect(h.controller.highlightedIndex, isNull);
        expect(_lines, findsNothing);
      },
    );

    testWidgets("TC-CROSS-04 a tap places the crosshair at that slot", (
      tester,
    ) async {
      final h = await _pump(tester);
      await tester.tapAt(_slotPoint(tester, h, 18));
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.controller.highlightedIndex, 18);

      // It stays until something else moves it (there is no pointer exit on
      // touch), and a second tap moves it.
      await tester.tapAt(_slotPoint(tester, h, 40));
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.controller.highlightedIndex, 40);
    });

    testWidgets("TC-CROSS-03b long press and tap work on empty space", (
      tester,
    ) async {
      final h = await _pump(tester);
      final origin = tester.getTopLeft(_chartFinder);
      // Bottom of the viewport: no line, candle or other element is drawn
      // there, so only a pointer-level handler can see the touch.
      final empty = origin + Offset(h.ctx.xOf(14), h.ctx.viewportHeight - 4);

      await tester.tapAt(empty);
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.controller.highlightedIndex, 14);

      final finger = await tester.startGesture(
        origin + Offset(h.ctx.xOf(30), h.ctx.viewportHeight - 4),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(h.controller.highlightedIndex, 30);
      await finger.up();
      await tester.pump();
      expect(h.controller.highlightedIndex, isNull);
    });

    testWidgets("a drag pans the chart and shows no crosshair", (tester) async {
      final h = await _pump(tester);
      await tester.drag(_chartFinder, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, greaterThan(150));
      expect(h.controller.highlightedIndex, isNull);
    });
  });

  group("TC-CROSS-05 hover over a projected slot (R-TIME-29)", () {
    testWidgets("time badge only, with the projected time", (tester) async {
      final h = await _pump(tester, anchor: ChartAnchor.right);
      // Far right of the viewport: past the newest bar, in the overscroll.
      final origin = tester.getTopLeft(_chartFinder);
      await _hover(tester, origin + Offset(h.ctx.viewportWidth - 40, 100));

      final index = h.controller.highlightedIndex!;
      expect(index, greaterThanOrEqualTo(400));
      expect(h.ctx.highlightedProjectedTime, isNotNull);

      // Only the vertical line: no horizontal line and no value badge.
      expect(_lines, findsOneWidget);
      expect(tester.getRect(_lines).width, 1);
      final texts = _badgeTexts(tester);
      expect(texts, hasLength(1));
      // The projected time continues the 1-minute cadence.
      expect(
        texts.single,
        contains(minuteTime(index).minute.toString().padLeft(2, "0")),
      );
    });

    testWidgets("moving back onto a real slot restores the value readout", (
      tester,
    ) async {
      final h = await _pump(tester, anchor: ChartAnchor.right);
      final origin = tester.getTopLeft(_chartFinder);
      final mouse = await _hover(
        tester,
        origin + Offset(h.ctx.viewportWidth - 40, 100),
      );
      expect(_badgeTexts(tester), hasLength(1));

      await mouse.moveTo(origin + Offset(h.ctx.xOf(390), 100));
      await tester.pump();
      expect(h.ctx.highlightedProjectedTime, isNull);
      expect(_badgeTexts(tester), hasLength(2));
      expect(_lines, findsNWidgets(2));
    });
  });

  group("TC-CROSS-07 crosshairEnabled: false", () {
    testWidgets("hover, tap and long-press do nothing", (tester) async {
      final h = await _pump(tester, crosshairEnabled: false);
      final at = _slotPoint(tester, h, 12);

      await _hover(tester, at);
      expect(h.controller.highlightedIndex, isNull);

      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.controller.highlightedIndex, isNull);

      final finger = await tester.startGesture(at);
      await tester.pump(const Duration(milliseconds: 700));
      await finger.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(h.controller.highlightedIndex, isNull);
      await finger.up();

      expect(_lines, findsNothing);
      expect(_badges, findsNothing);
    });

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets("switched off while it shows, ${kind.name}", (tester) async {
        final reported = <int?>[];
        Widget app({required bool enabled, int count = 400}) => MaterialApp(
          home: InteractiveChart<int>(
            data: intSeries(0, count),
            timeOf: minuteTime,
            initialAnchor: ChartAnchor.left,
            crosshairEnabled: enabled,
            onIndexHighlighted: reported.add,
            layers: [_crosshair()],
          ),
        );
        await tester.pumpWidget(app(enabled: true));
        await tester.pumpAndSettle();
        final at = tester.getCenter(_chartFinder);
        if (kind == PointerDeviceKind.touch) {
          await tester.tapAt(at);
        } else {
          await _hover(tester, at);
        }
        await tester.pumpAndSettle();
        expect(_lines, findsNWidgets(2));
        expect(reported.last, isNotNull);

        await tester.pumpWidget(app(enabled: false));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_lines, findsNothing);
        expect(_badges, findsNothing);
        expect(reported.last, isNull);

        // It does not come back by itself either.
        await tester.pumpWidget(app(enabled: true));
        await tester.pumpAndSettle();
        await tester.pumpWidget(app(enabled: true, count: 410));
        await tester.pumpAndSettle();
        expect(_lines, findsNothing);
      });
    }

    testWidgets("switched off during a touch, the touch still pans", (
      tester,
    ) async {
      final on = _chart();
      final off = _chart(crosshairEnabled: false);
      await tester.pumpWidget(on.app(intSeries(0, 400)));
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(tester.getCenter(_chartFinder));
      await tester.pumpWidget(off.app(intSeries(0, 400)));
      await tester.pump(const Duration(milliseconds: 700));
      await finger.moveBy(const Offset(-60, 0));
      await finger.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(off.ctx.scrollOffset, closeTo(120, 1));
      expect(_lines, findsNothing);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets("panning and zooming still work", (tester) async {
      final h = await _pump(tester, crosshairEnabled: false);
      await tester.drag(_chartFinder, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, closeTo(200, 2));
    });
  });

  group("TC-CROSS-08 a crosshair without valueOf or builders", () {
    testWidgets("neither: just the vertical line", (tester) async {
      final h = await _pump(
        tester,
        crosshair: const CrosshairLayer<int>(lineColor: _lineColor),
      );
      await _hover(tester, _slotPoint(tester, h, 12));
      expect(tester.takeException(), isNull);
      expect(_lines, findsOneWidget);
      expect(find.byType(CrosshairBadge), findsNothing);
    });

    testWidgets("no valueOf: no horizontal line or value badge", (
      tester,
    ) async {
      final h = await _pump(tester, crosshair: _crosshair(withValue: false));
      await _hover(tester, _slotPoint(tester, h, 12));
      expect(_lines, findsOneWidget);
      expect(_badgeTexts(tester), hasLength(1)); // the time badge
    });
  });

  testWidgets("a finger replaced during a pinch brings up no crosshair", (
    tester,
  ) async {
    final h = await _pump(tester);
    final centre = tester.getCenter(_chartFinder);
    final first = await tester.startGesture(centre, pointer: 11);
    final second = await tester.startGesture(
      centre + const Offset(80, 0),
      pointer: 12,
    );
    await second.up();
    final third = await tester.startGesture(
      centre + const Offset(90, 0),
      pointer: 13,
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(h.controller.highlightedIndex, isNull);
    await first.up();
    await third.up();
    await tester.pumpAndSettle();
    expect(h.controller.highlightedIndex, isNull);

    // With every finger lifted, a touch places it again.
    await tester.tapAt(_slotPoint(tester, h, 12));
    await tester.pumpAndSettle();
    expect(h.controller.highlightedIndex, 12);
  });

  group("the highlighted slot when the data changes", () {
    late List<int?> reported;
    Widget app(int count) => MaterialApp(
      home: InteractiveChart<int>(
        data: intSeries(0, count),
        timeOf: minuteTime,
        initialAnchor: ChartAnchor.left,
        onIndexHighlighted: reported.add,
        layers: [_crosshair()],
      ),
    );
    setUp(() => reported = []);

    testWidgets("its bar is removed: no index past the data", (tester) async {
      await tester.pumpWidget(app(400));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(_chartFinder));
      await tester.pumpAndSettle();
      expect(reported.last, greaterThan(10));

      reported.clear();
      await tester.pumpWidget(app(10));
      await tester.pumpAndSettle();
      expect(reported, isNotEmpty);
      expect(reported.toSet(), {null});
      expect(_lines, findsNothing);
    });

    testWidgets("its bar is still there: it stays", (tester) async {
      await tester.pumpWidget(app(400));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(_chartFinder) + const Offset(60, 9));
      await tester.pumpAndSettle();
      final index = reported.last!;
      await tester.pumpWidget(app(index + 1));
      await tester.pumpAndSettle();
      expect(reported.last, index);
      expect(_lines, findsNWidgets(2));
    });

    testWidgets("a new bar fills the empty slot it is on", (tester) async {
      await tester.pumpWidget(app(10));
      await tester.pumpAndSettle();
      // Slots are 8 px wide: the third one after the newest bar.
      await _hover(
        tester,
        tester.getTopLeft(_chartFinder) + const Offset(12 * 8 + 4, 100),
      );
      expect(reported.last, isNull);
      expect(_lines, findsOneWidget);

      await tester.pumpWidget(app(13));
      await tester.pumpAndSettle();
      expect(reported.last, 12);
      expect(_lines, findsNWidgets(2));
    });
  });

  group("older bars loaded in front of the highlighted one", () {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets("the crosshair stays on its bar, ${kind.name}", (
        tester,
      ) async {
        final h = _chart();
        var data = intSeries(1000, 1400);
        await tester.pumpWidget(h.app(data));
        await tester.pumpAndSettle();
        final at = tester.getTopLeft(_chartFinder) + Offset(h.ctx.xOf(12), 100);
        if (kind == PointerDeviceKind.touch) {
          await tester.tapAt(at);
        } else {
          final mouse = await tester.createGesture(kind: kind);
          await mouse.addPointer(location: Offset.zero);
          addTearDown(mouse.removePointer);
          await mouse.moveTo(at);
        }
        await tester.pumpAndSettle();
        final bar = data[h.controller.highlightedIndex!];
        expect(bar, 1012);
        final lines = [
          for (final e in _lines.evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        expect(lines, hasLength(2));

        // What a caller that shows the highlighted bar gets to know.
        final reported = <int?>[];
        void report() => reported.add(h.controller.highlightedIndex);
        h.controller.addListener(report);
        data = [...intSeries(900, 1000), ...data];
        await tester.pumpWidget(h.app(data));
        await tester.pumpAndSettle();
        h.controller.removeListener(report);

        expect(data[h.controller.highlightedIndex!], bar);
        expect(reported, isNotEmpty);
        expect(reported.toSet(), {112});
        expect([
          for (final e in _lines.evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ], lines);
      });
    }

    testWidgets("newer bars leave the highlight alone", (tester) async {
      final h = await _pump(tester);
      await tester.tapAt(
        tester.getTopLeft(_chartFinder) + Offset(h.ctx.xOf(12), 100),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(h.app(intSeries(0, 410)));
      await tester.pumpAndSettle();
      expect(h.controller.highlightedIndex, 12);
    });
  });

  testWidgets("TC-CROSS-09 the very first pixel highlights the first slot", (
    tester,
  ) async {
    // The index < 0 branch cannot be reached through the viewport (the
    // scroll offset is never negative), so the leftmost pixel is slot 0.
    final h = await _pump(tester);
    await _hover(
      tester,
      tester.getTopLeft(_chartFinder) + const Offset(0.2, 100),
    );
    expect(h.controller.highlightedIndex, 0);
  });

  group("TC-CROSS-10 badges stay inside the viewport", () {
    Future<void> expectInside(WidgetTester tester) async {
      final chart = tester.getRect(_chartFinder);
      expect(_badges, findsWidgets);
      for (var i = 0; i < tester.widgetList(_badges).length; i++) {
        final r = tester.getRect(_badges.at(i));
        expect(
          r.left,
          greaterThanOrEqualTo(chart.left - 0.01),
          reason: "badge $i left",
        );
        expect(
          r.right,
          lessThanOrEqualTo(chart.right + 0.01),
          reason: "badge $i right",
        );
        expect(
          r.top,
          greaterThanOrEqualTo(chart.top - 0.01),
          reason: "badge $i top",
        );
        expect(
          r.bottom,
          lessThanOrEqualTo(chart.bottom + 0.01),
          reason: "badge $i bottom",
        );
      }
    }

    testWidgets("at the left edge", (tester) async {
      final h = await _pump(tester);
      await _hover(tester, _slotPoint(tester, h, 0));
      await expectInside(tester);
    });

    testWidgets("at the right edge", (tester) async {
      final h = await _pump(tester, anchor: ChartAnchor.right);
      final origin = tester.getTopLeft(_chartFinder);
      await _hover(tester, origin + Offset(h.ctx.viewportWidth - 3, 100));
      await expectInside(tester);
    });

    testWidgets("in the middle", (tester) async {
      final h = await _pump(tester);
      await _hover(tester, _slotPoint(tester, h, 40));
      await expectInside(tester);
    });

    testWidgets("with the value near the top and bottom of the extent", (
      tester,
    ) async {
      final h = await _pump(tester);
      // Make the highest and lowest visible points sit on the viewport edge.
      h.controller.setAutoscale(false);
      h.ctx.setValueExtent(100, 119);
      await tester.pumpAndSettle();
      final mouse = await _hover(tester, _slotPoint(tester, h, 19)); // 119: top
      await expectInside(tester);
      await mouse.moveTo(_slotPoint(tester, h, 20)); // value 100: very bottom
      await tester.pump();
      await expectInside(tester);
    });
  });
}
