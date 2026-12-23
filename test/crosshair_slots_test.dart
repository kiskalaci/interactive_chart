// TC-CROSS-11..15: snap modes, axis labels, slot builders and dashed lines.
// See docs/poc_notes.md.
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";

import "support/chart_harness.dart";
import "support/crosshair_labels.dart";
import "support/variants.dart";

const _lineColor = Color(0xFF111AAA);

final _chartFinder = find.byType(InteractiveChart<int>);

double _value(int i) => 100.0 + i % 20;

Finder get _lines => find.byWidgetPredicate(
  (w) => w is ColoredBox && w.color == _lineColor,
  description: "crosshair line",
);

CrosshairSlotBuilder _marker(String name, [List<(TickMark, double?)>? log]) =>
    (context, tickMark, value) {
      log?.add((tickMark, value));
      return SizedBox.square(key: ValueKey(name), dimension: 10);
    };

CrosshairLayer<int> _crosshair({
  CrosshairSnapTo snapTo = CrosshairSnapTo.snap,
  CrosshairSlotBuilder? left,
  CrosshairSlotBuilder? right,
  CrosshairSlotBuilder? top,
  CrosshairSlotBuilder? bottom,
  CrosshairLineStyle lineStyle = CrosshairLineStyle.solid,
}) => CrosshairLayer<int>(
  valueOf: _value,
  snapTo: snapTo,
  lineColor: _lineColor,
  lineStyle: lineStyle,
  leftBuilder: left,
  rightBuilder: right,
  topBuilder: top,
  bottomBuilder: bottom,
);

Future<ChartHarness<int>> _pump(
  WidgetTester tester,
  CrosshairLayer<int> crosshair, {
  ValueAxisConfig? valueAxis = const ValueAxisConfig(),
  TimeAxisConfig? timeAxis = const TimeAxisConfig(),
  int count = 400,
}) async {
  final h = ChartHarness<int>(
    timeOf: minuteTime,
    valueAxis: valueAxis,
    timeAxis: timeAxis,
    layers: () => [const LineLayer<int>(valueOf: _value), crosshair],
  );
  await tester.pumpWidget(h.app(intSeries(0, count)));
  await tester.pumpAndSettle();
  return h;
}

/// A crosshair with the value and time labels on whichever side the axes are.
CrosshairLayer<int> _labelled() => _crosshair(
  left: valueLabel(),
  right: valueLabel(),
  top: timeLabel(),
  bottom: timeLabel(),
);

/// The viewport's top-left corner on screen.
Offset _origin(
  WidgetTester tester, {
  required ChartHarness<int> h,
  ValueAxisConfig? valueAxis = const ValueAxisConfig(),
  TimeAxisConfig? timeAxis = const TimeAxisConfig(),
}) {
  final chart = tester.getRect(_chartFinder);
  return Offset(
    valueAxis?.placement == ValueAxisPlacement.left
        ? chart.right - h.ctx.viewportWidth
        : chart.left,
    timeAxis?.placement == TimeAxisPlacement.top
        ? chart.bottom - h.ctx.viewportHeight
        : chart.top,
  );
}

Future<TestGesture> _hover(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: at);
  await mouse.moveTo(at + const Offset(0.5, 0));
  await tester.pump();
  return mouse;
}

Rect _horizontal(WidgetTester tester) => [
  for (var i = 0; i < tester.widgetList(_lines).length; i++)
    tester.getRect(_lines.at(i)),
].firstWhere((r) => r.height == 1);

void main() {
  group("TC-CROSS-11 free", () {
    testWidgets("the horizontal line follows the pointer within a slot", (
      tester,
    ) async {
      final values = <(TickMark, double?)>[];
      final h = await _pump(
        tester,
        _crosshair(snapTo: CrosshairSnapTo.free, left: _marker("l", values)),
      );
      final origin = _origin(tester, h: h);
      final x = h.ctx.xOf(12);
      final mouse = await _hover(tester, origin + Offset(x, 40));
      expect(
        _horizontal(tester).top - origin.dy,
        closeTo(h.ctx.snap(40), 1e-6),
      );
      expect(values.last.$2, closeTo(h.ctx.valueOfViewportY(40), 1e-6));

      await mouse.moveTo(origin + Offset(x, 90));
      await tester.pump();
      expect(
        _horizontal(tester).top - origin.dy,
        closeTo(h.ctx.snap(90), 1e-6),
      );
      expect(values.last.$2, closeTo(h.ctx.valueOfViewportY(90), 1e-6));
      expect(h.controller.highlightedIndex, 12);
    });

    testWidgets("it shows a value right of the newest datum; snap does not", (
      tester,
    ) async {
      for (final snapTo in CrosshairSnapTo.values) {
        final values = <(TickMark, double?)>[];
        final h = await _pump(
          tester,
          _crosshair(snapTo: snapTo, bottom: _marker("b", values)),
          count: 10,
        );
        final origin = _origin(tester, h: h);
        final mouse = await _hover(tester, origin + Offset(h.ctx.xOf(15), 40));
        final (tick, value) = values.last;
        expect((tick.index, tick.projected), (15, true));
        expect(tick.time, minuteTime(15));
        final free = snapTo == CrosshairSnapTo.free;
        expect(value == null, !free);
        expect(_lines, findsNWidgets(free ? 2 : 1));
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group("TC-CROSS-12 labels on the axes", () {
    for (final side in ValueAxisPlacement.values) {
      for (final edge in TimeAxisPlacement.values) {
        testWidgets("value ${side.name}, time ${edge.name}", (tester) async {
          final valueAxis = ValueAxisConfig(placement: side);
          final timeAxis = TimeAxisConfig(placement: edge);
          final h = await _pump(
            tester,
            _crosshair(
              left: side == ValueAxisPlacement.left ? valueLabel() : null,
              right: side == ValueAxisPlacement.right ? valueLabel() : null,
              top: edge == TimeAxisPlacement.top ? timeLabel() : null,
              bottom: edge == TimeAxisPlacement.bottom ? timeLabel() : null,
            ),
            valueAxis: valueAxis,
            timeAxis: timeAxis,
          );
          final origin = _origin(
            tester,
            h: h,
            valueAxis: valueAxis,
            timeAxis: timeAxis,
          );
          final viewport =
              origin & Size(h.ctx.viewportWidth, h.ctx.viewportHeight);
          await _hover(tester, origin + Offset(h.ctx.xOf(12), 40));

          final badges = find.byType(CrosshairBadge);
          expect(badges, findsNWidgets(2));
          for (var i = 0; i < 2; i++) {
            expect(
              viewport.deflate(0.5).overlaps(tester.getRect(badges.at(i))),
              isFalse,
            );
          }
          final value = tester.getRect(
            find.widgetWithText(CrosshairBadge, "112.00"),
          );
          expect(value.center.dy - origin.dy, closeTo(h.ctx.yOf(112), 1));
        });
      }
    }

    testWidgets("without axes they stay in the viewport", (tester) async {
      final h = await _pump(
        tester,
        _crosshair(right: valueLabel(), bottom: timeLabel()),
        valueAxis: null,
        timeAxis: null,
      );
      final chart = tester.getRect(_chartFinder);
      await _hover(tester, chart.topLeft + Offset(h.ctx.xOf(12), 40));
      final badges = find.byType(CrosshairBadge);
      expect(badges, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        expect(chart.contains(tester.getCenter(badges.at(i))), isTrue);
      }
    });
  });

  group("TC-CROSS-13 slot builders", () {
    testWidgets("each gets the tick mark and value, and its place", (
      tester,
    ) async {
      final log = <(TickMark, double?)>[];
      final h = await _pump(
        tester,
        _crosshair(
          left: _marker("l", log),
          right: _marker("r", log),
          top: _marker("t", log),
          bottom: _marker("b", log),
        ),
      );
      final origin = _origin(tester, h: h);
      final x = h.ctx.xOf(12);
      final y = h.ctx.yOf(112);
      await _hover(tester, origin + Offset(x, 40));

      expect(log, hasLength(4));
      for (final (tick, value) in log) {
        expect((tick.index, tick.time, value), (12, minuteTime(12), 112));
      }
      Offset at(String name) =>
          tester.getCenter(find.byKey(ValueKey(name))) - origin;
      final size = Size(h.ctx.viewportWidth, h.ctx.viewportHeight);
      expect(at("l").dx, closeTo(5, 1e-6));
      expect(at("l").dy, closeTo(y, 1e-6));
      expect(at("t").dx, closeTo(x, 1e-6));
      expect(at("t").dy, closeTo(5, 1e-6));
      // On the axes: right of and below the viewport.
      expect(at("r").dx, greaterThan(size.width));
      expect(at("b").dy, greaterThan(size.height));
    });

    for (final side in ValueAxisPlacement.values) {
      testWidgets("no builders, only the lines, ${side.name} axis", (
        tester,
      ) async {
        for (final valueAxis in [ValueAxisConfig(placement: side), null]) {
          final h = await _pump(tester, _crosshair(), valueAxis: valueAxis);
          final origin = _origin(tester, h: h, valueAxis: valueAxis);
          final mouse = await _hover(
            tester,
            origin + Offset(h.ctx.xOf(12), 40),
          );
          expect(_lines, findsNWidgets(2));
          expect(find.byType(CrosshairBadge), findsNothing);
          await mouse.removePointer();
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    testWidgets("leaving the chart removes them all", (tester) async {
      final h = await _pump(
        tester,
        _crosshair(
          left: _marker("l"),
          right: valueLabel(),
          bottom: timeLabel(),
        ),
      );
      final origin = _origin(tester, h: h);
      final mouse = await _hover(tester, origin + Offset(h.ctx.xOf(12), 40));
      expect(find.byType(CrosshairBadge), findsNWidgets(2));
      await mouse.moveTo(tester.getBottomRight(_chartFinder) * 2);
      await tester.pump();
      expect(find.byType(CrosshairBadge), findsNothing);
      expect(find.byKey(const ValueKey("l")), findsNothing);
    });

    testWidgets("ValueAxisConfig.minWidth widens the axis", (tester) async {
      final h = await _pump(
        tester,
        _labelled(),
        valueAxis: const ValueAxisConfig(minWidth: 120),
      );
      final chart = tester.getRect(_chartFinder);
      expect(chart.width - h.ctx.viewportWidth, 120);
    });
  });

  group("TC-CROSS-14 looks", () {
    testWidgets("dashed lines", (tester) async {
      final h = await _pump(
        tester,
        _crosshair(lineStyle: CrosshairLineStyle.dashed),
      );
      await _hover(tester, _origin(tester, h: h) + Offset(h.ctx.xOf(12), 40));
      expect(_lines, findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is DashedLinePainter,
        ),
        findsNWidgets(2),
      );
    });

    test("dashes and gaps have the set lengths", () {
      const painter = DashedLinePainter(
        color: _lineColor,
        dashLength: 4,
        dashGap: 3,
      );
      expect(painter.dashes(const Size(16, 1)), const [
        Rect.fromLTRB(0, 0, 4, 1),
        Rect.fromLTRB(7, 0, 11, 1),
        Rect.fromLTRB(14, 0, 16, 1),
      ]);
      expect(painter.dashes(const Size(1, 8)).last.top, 7);
    });
  });

  test("CrosshairBadge.formatTime shows only what the time has", () {
    expect(CrosshairBadge.formatTime(DateTime(2024, 3, 5)), "2024-03-05");
    expect(
      CrosshairBadge.formatTime(DateTime(2024, 3, 5, 9, 30)),
      "2024-03-05 09:30",
    );
    expect(
      CrosshairBadge.formatTime(DateTime(2024, 3, 5, 9, 30, 10)),
      "2024-03-05 09:30:10",
    );
  });

  testWidgets("TC-CROSS-15 a still mouse follows the slot under it", (
    tester,
  ) async {
    final h = await _pump(tester, _crosshair());
    await _hover(tester, _origin(tester, h: h) + Offset(h.ctx.xOf(12), 40));
    h.ctx.panBy(80);
    await tester.pump();
    expect(h.controller.highlightedIndex, 22);
  });
}
