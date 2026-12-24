import "dart:math" as math;

import "package:flutter/gestures.dart";
import "package:flutter/foundation.dart" show kIsWeb;
import "package:material_ui/material_ui.dart";
import "package:flutter/scheduler.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_benchmark/bar.dart";

/// Frame-time scenarios for the chart (TC-PERF-01..05).
///
/// Run in profile mode on a real device or desktop, never in debug:
///
///     flutter drive --profile \
///       --driver=test_driver/perf_driver.dart \
///       --target=integration_test/perf_test.dart -d macos
///
/// Results land in `build/perf/`. `--dart-define=PERF_ONLY=pan_1000,hover_50000`
/// runs only those scenarios.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const only = String.fromEnvironment("PERF_ONLY");
  bool skipped(String key) => only != "" && !only.split(",").contains(key);

  List<Bar> series(int count) => generateBars(count);

  /// 60-ish visible candles, a volume histogram, three lines, grid, crosshair and both axes:
  /// the TC-PERF-01 setup.
  Widget chart(
    List<Bar> data, {
    double slotExtent = 8,
    double minSlotExtent = 1,
    InteractiveChartController? controller,
    bool priceTag = false,
  }) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SizedBox.expand(
        child: InteractiveChart<Bar>(
          controller: controller,
          data: data,
          timeOf: (c) => c.time,
          initialSlotExtent: slotExtent,
          minSlotExtent: minSlotExtent,
          valueAxis: const ValueAxisConfig(),
          timeAxis: const TimeAxisConfig(),
          layers: [
            const GridLayer<Bar>(),
            HistogramLayer<Bar>(heightFraction: 0.1, valueOf: (c) => c.volume),
            CandleLayer<Bar>(
              openOf: (c) => c.open,
              highOf: (c) => c.high,
              lowOf: (c) => c.low,
              closeOf: (c) => c.close,
            ),
            LineLayer<Bar>(valueOf: (c) => c.open, color: Colors.purple),
            LineLayer<Bar>(valueOf: (c) => c.high, color: Colors.orange),
            LineLayer<Bar>(valueOf: (c) => c.low, color: Colors.teal),
            if (priceTag) PriceTagLayer<Bar>(valueOf: (c) => c.close),
            const CrosshairLayer<Bar>(),
          ],
        ),
      ),
    ),
  );

  /// Frame statistics from `FrameTiming`, for platforms where `traceAction`
  /// (which needs the VM service) is not available: the browser. Uses the
  /// same keys as the timeline summary the driver writes elsewhere.
  Future<Map<String, Object?>> frameTimingSummary(
    WidgetTester tester,
    Future<void> Function() action,
  ) async {
    final timings = <FrameTiming>[];
    void onTimings(List<FrameTiming> t) => timings.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    await action();
    // Timings are reported in batches, shortly after the frames.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    SchedulerBinding.instance.removeTimingsCallback(onTimings);

    double ms(Duration d) => d.inMicroseconds / 1000;
    double percentile(List<double> sorted, double p) => sorted.isEmpty
        ? 0
        : sorted[math.min(sorted.length - 1, (sorted.length * p).floor())];
    final build = [for (final t in timings) ms(t.buildDuration)]..sort();
    final raster = [for (final t in timings) ms(t.rasterDuration)]..sort();
    double avg(List<double> v) =>
        v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
    return {
      "frame_count": timings.length,
      "average_frame_build_time_millis": avg(build),
      "90th_percentile_frame_build_time_millis": percentile(build, 0.9),
      "99th_percentile_frame_build_time_millis": percentile(build, 0.99),
      "worst_frame_build_time_millis": build.isEmpty ? 0 : build.last,
      "average_frame_rasterizer_time_millis": avg(raster),
      "90th_percentile_frame_rasterizer_time_millis": percentile(raster, 0.9),
      "99th_percentile_frame_rasterizer_time_millis": percentile(raster, 0.99),
      "worst_frame_rasterizer_time_millis": raster.isEmpty ? 0 : raster.last,
      "missed_frame_build_budget_count": build.where((v) => v > 16.67).length,
      "missed_frame_rasterizer_budget_count": raster
          .where((v) => v > 16.67)
          .length,
    };
  }

  Future<void> trace(
    WidgetTester tester,
    String key,
    Future<void> Function() action,
  ) async {
    // One untimed run so shader compilation and first-use caches do not
    // pollute the measured frames.
    await action();
    await tester.pumpAndSettle();
    if (kIsWeb) {
      binding.reportData ??= <String, dynamic>{};
      binding.reportData![key] = {
        "summary": await frameTimingSummary(tester, action),
      };
    } else {
      await binding.traceAction(action, reportKey: key);
    }
  }

  Future<void> panBackAndForth(WidgetTester tester) async {
    final chartFinder = find.byType(InteractiveChart<Bar>);
    for (var i = 0; i < 4; i++) {
      final dx = i.isEven ? 500.0 : -500.0;
      await tester.timedDrag(
        chartFinder,
        Offset(dx, 0),
        const Duration(milliseconds: 600),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  for (final count in [1000, 50000]) {
    testWidgets("TC-PERF-01/02 pan, $count candles", (tester) async {
      await tester.pumpWidget(chart(series(count)));
      await tester.pumpAndSettle();
      await trace(tester, "pan_$count", () => panBackAndForth(tester));
    }, skip: skipped("pan_$count"));
  }

  testWidgets("pinch zoom, 50000 candles", (tester) async {
    await tester.pumpWidget(chart(series(50000)));
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(InteractiveChart<Bar>));

    Future<void> pinch(double from, double to) async {
      final a = await tester.startGesture(center - Offset(from, 0));
      final b = await tester.startGesture(center + Offset(from, 0));
      const steps = 30;
      for (var i = 1; i <= steps; i++) {
        final d = from + (to - from) * i / steps;
        await a.moveTo(center - Offset(d, 0));
        await b.moveTo(center + Offset(d, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
    }

    await trace(tester, "pinch_50000", () async {
      await pinch(40, 200);
      await pinch(200, 40);
    });
  }, skip: skipped("pinch_50000"));

  testWidgets("TC-PERF-03 fully zoomed out, 50000 candles", (tester) async {
    await tester.pumpWidget(
      chart(series(50000), slotExtent: 0.05, minSlotExtent: 0.05),
    );
    await tester.pumpAndSettle();
    await trace(tester, "zoomed_out_50000", () => panBackAndForth(tester));
  }, skip: skipped("zoomed_out_50000"));

  testWidgets("TC-PERF-04 crosshair hover, 50000 candles", (tester) async {
    await tester.pumpWidget(chart(series(50000)));
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(InteractiveChart<Bar>));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: box.center);
    await trace(tester, "hover_50000", () async {
      for (var i = 0; i < 120; i++) {
        await mouse.moveTo(
          Offset(
            box.left + 40 + (box.width - 80) * (i % 60) / 60,
            box.center.dy,
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
    await mouse.removePointer();
  }, skip: skipped("hover_50000"));

  testWidgets("TC-PERF-05 live feed, 10000 candles", (tester) async {
    final feed = LiveFeed(series(10000));
    await tester.pumpWidget(feed.app(chart));
    await tester.pumpAndSettle();

    // A tick every 100 ms for 4 s; every 10th tick opens a new bar. Faster
    // than the one tick per second of the test plan, to keep the run short
    // while still rebuilding with new data on a steady cadence.
    await trace(tester, "live_10000", () async {
      for (var tick = 0; tick < 40; tick++) {
        feed.tick(newBar: tick % 10 == 9);
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  }, skip: skipped("live_10000"));

  testWidgets("live feed with a new bar each time, 100000 candles", (
    tester,
  ) async {
    const step = Duration(seconds: 1);
    final feed = LiveFeed(generateBars(100000, step: step), step: step);
    await tester.pumpWidget(feed.app(chart));
    await tester.pumpAndSettle();

    // Shows what a new bar costs on a long series: every frame has one.
    await trace(tester, "append_100000", () async {
      for (var bar = 0; bar < 100; bar++) {
        feed.tick(newBar: true);
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
  }, skip: skipped("append_100000"));

  // A high-frequency crypto chart: one-second bars, 100k of them (a day and
  // a bit), a live price updating many times a second, and a user who keeps
  // panning, hovering, pinching and flinging while it runs.
  for (final (key, slot, minSlot) in [
    ("crypto_100000", 6.0, 1.0),
    ("crypto_100000_wide", 0.5, 0.1),
  ]) {
    testWidgets("crypto: $key, live and interacted with", (tester) async {
      final feed = LiveFeed(
        generateBars(100000, step: const Duration(seconds: 1)),
        step: const Duration(seconds: 1),
      );
      await tester.pumpWidget(
        feed.app(
          (data) => chart(
            data,
            slotExtent: slot,
            minSlotExtent: minSlot,
            priceTag: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byType(InteractiveChart<Bar>));

      // One 16 ms frame, with the feed ticking every 3rd frame (about 20
      // updates a second) and a new one-second bar every 20th tick.
      var frame = 0;
      var ticks = 0;
      Future<void> frameWithFeed() async {
        if (frame++ % 3 == 0) {
          feed.tick(newBar: ++ticks % 20 == 0);
        }
        await tester.pump(const Duration(milliseconds: 16));
      }

      Future<void> drag(double dx, int frames) async {
        final g = await tester.startGesture(box.center);
        for (var i = 0; i < frames; i++) {
          await g.moveBy(Offset(dx / frames, 0));
          await frameWithFeed();
        }
        await g.up();
      }

      Future<void> pinch(double from, double to, int frames) async {
        final a = await tester.startGesture(box.center - Offset(from, 0));
        final b = await tester.startGesture(box.center + Offset(from, 0));
        for (var i = 1; i <= frames; i++) {
          final d = from + (to - from) * i / frames;
          await a.moveTo(box.center - Offset(d, 0));
          await b.moveTo(box.center + Offset(d, 0));
          await frameWithFeed();
        }
        await a.up();
        await b.up();
      }

      Future<void> hover(int frames) async {
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: box.center);
        for (var i = 0; i < frames; i++) {
          await mouse.moveTo(
            Offset(
              box.left + 40 + (box.width - 80) * (i % 60) / 60,
              box.center.dy,
            ),
          );
          await frameWithFeed();
        }
        await mouse.removePointer();
      }

      Future<void> session() async {
        await drag(-400, 40); // scroll back through history
        await hover(60); // read values off the crosshair
        await pinch(40, 180, 40); // zoom in on something
        await drag(300, 30);
        await tester.fling(
          find.byType(InteractiveChart<Bar>),
          const Offset(-600, 0),
          2500,
        );
        for (var i = 0; i < 40; i++) {
          await frameWithFeed(); // the fling coasting, the feed still going
        }
        await pinch(180, 40, 40); // and back out
        await drag(500, 40); // jump back toward the latest bars
        await hover(30);
      }

      await trace(tester, key, session);
    }, skip: skipped(key));
  }
}

/// Holds a growing series and rebuilds the chart with a new list on each
/// tick, the way an app rebuilds when a feed delivers a price.
class LiveFeed {
  LiveFeed(this.data, {this.step = const Duration(minutes: 1)});

  List<Bar> data;
  final Duration step;
  final _random = math.Random(3);
  late StateSetter _setState;

  Widget app(Widget Function(List<Bar> data) chart) => StatefulBuilder(
    builder: (context, setState) {
      _setState = setState;
      return chart(data);
    },
  );

  /// Moves the newest bar's close by a random step, or opens the next bar.
  void tick({bool newBar = false}) {
    final last = data.last;
    final close = last.close + (_random.nextDouble() - 0.5);
    final updated = Bar(
      time: last.time,
      open: last.open,
      high: math.max(last.high, close),
      low: math.min(last.low, close),
      close: close,
      volume: last.volume + 10,
    );
    _setState(() {
      data = [
        ...data.sublist(0, data.length - 1),
        updated,
        if (newBar)
          Bar(
            time: last.time.add(step),
            open: close,
            high: close,
            low: close,
            close: close,
            volume: 0,
          ),
      ];
    });
  }
}
