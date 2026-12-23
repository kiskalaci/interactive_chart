// The chart glides on when it is let go while moving, and stops when touched.
// ignore_for_file: saropa_lints/prefer_setup_teardown -- setup needs tester
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";

import "support/chart_harness.dart";
import "support/variants.dart";

final _chartFinder = find.byType(InteractiveChart<int>);
const _frame = Duration(milliseconds: 16);
const _swipe = Offset(-150, 0);

Future<ChartHarness<int>> _pump(
  WidgetTester tester, {
  int count = 5000,
  bool momentumEnabled = true,
  List<ChartLayer<int>> layers = const [],
}) async {
  final h = ChartHarness<int>(
    timeOf: minuteTime,
    momentumEnabled: momentumEnabled,
    valueAxis: null,
    timeAxis: null,
    layers: () => layers,
  );
  await tester.pumpWidget(h.app(intSeries(0, count)));
  await tester.pumpAndSettle();
  h.ctx.jumpTo(10000);
  await tester.pump();
  return h;
}

/// Flicks the chart and lets it glide for a few frames.
Future<void> _flick(WidgetTester tester, {double speed = 2000}) async {
  await tester.fling(_chartFinder, _swipe, speed);
  for (var i = 0; i < 4; i++) {
    await tester.pump(_frame);
  }
}

/// Whether the view moves by itself.
Future<bool> _isGliding(WidgetTester tester, ChartHarness<int> h) async {
  final before = h.ctx.scrollOffset;
  await tester.pump(_frame);
  await tester.pump(_frame);
  return h.ctx.scrollOffset != before;
}

void main() {
  group("a flick", () {
    testWidgets("glides on the way it was going, ever slower, and ends", (
      tester,
    ) async {
      final h = await _pump(tester);
      await tester.fling(_chartFinder, _swipe, 2000);
      await tester.pump();
      final steps = <double>[];
      for (var i = 0; i < 40; i++) {
        final before = h.ctx.scrollOffset;
        await tester.pump(_frame);
        steps.add(h.ctx.scrollOffset - before);
      }
      expect(steps, everyElement(greaterThan(0)));
      for (var i = 1; i < steps.length; i++) {
        expect(steps[i], lessThan(steps[i - 1]));
      }
      await tester.pumpAndSettle();
      expect(await _isGliding(tester, h), isFalse);
      // v / -ln(drag): 2000 px/s glides about 1000 px.
      expect(h.ctx.scrollOffset - 10000, inInclusiveRange(1000, 1300));
    });

    testWidgets("keeps autoscale on", (tester) async {
      final h = await _pump(tester);
      await _flick(tester);
      await tester.pumpAndSettle();
      expect(h.ctx.autoscale, isTrue);
    });

    testWidgets("stops at the end of the range", (tester) async {
      final h = await _pump(tester);
      h.ctx.jumpTo(300);
      await tester.pump();
      await tester.fling(_chartFinder, -_swipe, 6000);
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, 0);
      h.ctx.jumpTo(h.ctx.maxScrollOffset - 300);
      await tester.pump();
      await tester.fling(_chartFinder, _swipe, 6000);
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, h.ctx.maxScrollOffset);
    });

    testWidgets("with a trackpad glides too", (tester) async {
      final h = await _pump(tester);
      await tester.trackpadFling(_chartFinder, _swipe, 2000);
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isTrue);
      await tester.pumpAndSettle();
    });
  });

  group("no glide", () {
    testWidgets("when switched off", (tester) async {
      final h = await _pump(tester, momentumEnabled: false);
      await _flick(tester);
      expect(await _isGliding(tester, h), isFalse);
    });

    testWidgets("after a mouse drag", (tester) async {
      final h = await _pump(tester);
      await tester.fling(
        _chartFinder,
        _swipe,
        2000,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isFalse);
    });

    testWidgets("when the finger rests before letting go", (tester) async {
      final h = await _pump(tester);
      final at = tester.getCenter(_chartFinder);
      final finger = await tester.startGesture(at);
      for (var i = 1; i <= 10; i++) {
        await finger.moveTo(at + _swipe * (i / 10), timeStamp: _frame * i);
        await tester.pump(_frame);
      }
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up(timeStamp: const Duration(milliseconds: 360));
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isFalse);
    });

    testWidgets("after a pinch, however the fingers leave", (tester) async {
      final h = await _pump(tester);
      final at = tester.getCenter(_chartFinder);
      final a = await tester.startGesture(at - const Offset(40, 0));
      final b = await tester.startGesture(at + const Offset(40, 0));
      for (var i = 1; i <= 10; i++) {
        final time = _frame * i;
        await a.moveTo(at - Offset(40 + i * 8, 0), timeStamp: time);
        await b.moveTo(at + Offset(40 + i * 10, 0), timeStamp: time);
        await tester.pump(_frame);
      }
      await a.up(timeStamp: _frame * 10);
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isFalse);
      // The finger left moves on quickly, then goes too.
      for (var i = 11; i <= 16; i++) {
        await b.moveTo(at + Offset(140 + i * 10, 0), timeStamp: _frame * i);
        await tester.pump(_frame);
      }
      await b.up(timeStamp: _frame * 16);
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isFalse);
    });

    testWidgets("after dragging the crosshair", (tester) async {
      final h = await _pump(tester);
      final at = tester.getCenter(_chartFinder);
      final finger = await tester.startGesture(at);
      await tester.pump(kLongPressTimeout + _frame);
      expect(h.ctx.highlightedIndex, isNotNull);
      final offset = h.ctx.scrollOffset;
      for (var i = 1; i <= 8; i++) {
        await finger.moveTo(
          at + _swipe * (i / 8),
          timeStamp: const Duration(seconds: 1) + _frame * i,
        );
        await tester.pump(_frame);
      }
      await finger.up(timeStamp: const Duration(seconds: 1) + _frame * 8);
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, offset);
    });
  });

  group("a glide is stopped", () {
    testWidgets("by a touch, which is not also a tap", (tester) async {
      final taps = <int>[];
      final h = await _pump(
        tester,
        layers: [
          CandleLayer<int>(
            openOf: (i) => 10,
            highOf: (i) => 14,
            lowOf: (i) => 6,
            closeOf: (i) => 12,
            onTap: taps.add,
          ),
        ],
      );
      await _flick(tester);
      expect(await _isGliding(tester, h), isTrue);
      final at = tester.getCenter(_chartFinder);
      await tester.tapAt(at);
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isFalse);
      expect(h.ctx.highlightedIndex, isNull);
      expect(taps, isEmpty);

      // The next tap counts again.
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(h.ctx.highlightedIndex, isNotNull);
      expect(taps, hasLength(1));
    });

    testWidgets("by jumping to the latest bar", (tester) async {
      final h = await _pump(tester);
      await _flick(tester);
      h.controller.jumpToLatest();
      final latest = h.ctx.scrollOffset;
      await tester.pumpAndSettle();
      expect(h.ctx.scrollOffset, latest);
    });

    testWidgets("by the mouse wheel", (tester) async {
      final h = await _pump(tester);
      await _flick(tester);
      final wheel = TestPointer(9, PointerDeviceKind.mouse)
        ..hover(tester.getCenter(_chartFinder));
      await tester.sendEventToBinding(wheel.scroll(const Offset(30, 0)));
      await tester.pump(_frame);
      expect(await _isGliding(tester, h), isFalse);
    });

    testWidgets("by removing the chart", (tester) async {
      await _pump(tester);
      await _flick(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(_frame);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets("older data landing mid-glide neither stops it nor makes it "
      "jump (R-PAGE-13)", (tester) async {
    final h = await _pump(tester);
    await _flick(tester);
    var before = h.ctx.scrollOffset;
    await tester.pump(_frame);
    final step = h.ctx.scrollOffset - before;

    before = h.ctx.scrollOffset;
    await tester.pumpWidget(h.app(intSeries(-120, 5000)), duration: _frame);
    final moved = h.ctx.scrollOffset - before - 120 * h.ctx.slotExtent;
    expect(moved, closeTo(step, step * 0.1));
    expect(await _isGliding(tester, h), isTrue);
    await tester.pumpAndSettle();
  });
}
