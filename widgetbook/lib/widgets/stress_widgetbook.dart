import "dart:math" as math;

import "package:flutter/scheduler.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/color_palette.dart";
import "package:interactive_chart_widgetbook/crosshair_labels.dart";
import "package:interactive_chart_widgetbook/stress/frame_stats.dart";
import "package:interactive_chart_widgetbook/stress/frame_stats_bar.dart";
import "package:interactive_chart_widgetbook/stress/stress_market.dart";
import "package:interactive_chart_widgetbook/time_mark_label.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:widgetbook/widgetbook.dart";
import "package:widgetbook_annotation/widgetbook_annotation.dart" as widgetbook;

/// Everything at once, with the frame times on screen: up to a million
/// one-second candles, volume, a rainbow of moving averages, a feed that
/// changes the data on every frame, and an autopilot that keeps zooming in
/// and out. Touching or scrolling the chart takes over from the autopilot.
///
/// Only a profile or release build shows what the chart can do.
@widgetbook.UseCase(name: "Stress test (performance)", type: InteractiveChart)
Widget stressUseCase(BuildContext context) => _StressDemo(
  candleCount: context.knobs.object.dropdown(
    label: "Candles",
    options: const [1000000, 250000, 50000, 5000],
    labelBuilder: _count.format,
    initialOption: 1000000,
  ),
  averages: context.knobs.int.slider(
    label: "Moving averages",
    initialValue: 8,
    max: 16,
  ),
  ticksPerSecond: context.knobs.int.slider(
    label: "Price updates per second",
    initialValue: 500,
    max: 5000,
  ),
  barsPerSecond: context.knobs.int.slider(
    label: "New candles per second",
    initialValue: 10,
    max: 120,
  ),
);

final _count = NumberFormat.decimalPattern("en");

class _StressDemo extends StatefulWidget {
  const _StressDemo({
    required this.candleCount,
    required this.averages,
    required this.ticksPerSecond,
    required this.barsPerSecond,
  });

  final int candleCount;
  final int averages;
  final int ticksPerSecond;
  final int barsPerSecond;

  @override
  State<_StressDemo> createState() => _StressDemoState();
}

class _StressDemoState extends State<_StressDemo>
    with SingleTickerProviderStateMixin {
  /// Zoomed all the way out, twenty candles share a pixel column.
  static const _minSlotExtent = 0.05;
  static const _maxSlotExtent = 24.0;

  /// How long the autopilot takes to zoom out and back in.
  static const _pilotSeconds = 16;

  /// The most time one frame catches up on, so that the feed does not flood
  /// the chart after the app was in the background.
  static const _maxStepSeconds = 0.1;

  final _controller = InteractiveChartController();
  final _stats = FrameStats();
  late final StressMarket _market;
  late final Ticker _ticker;

  Duration _lastFrame = Duration.zero;
  double _pilotTime = 0;
  bool _autopilot = true;
  bool _live = true;

  // Updates and candles that are due, carried over from frame to frame.
  double _dueTicks = 0;
  double _dueBars = 0;

  @override
  void initState() {
    super.initState();
    _market = StressMarket(
      count: widget.candleCount,
      periods: [
        for (var i = 0; i < widget.averages; i++)
          (5 * math.pow(1.5, i)).round(),
      ],
    );
    _ticker = createTicker(_onFrame)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _controller.dispose();
    _stats.dispose();
    super.dispose();
  }

  void _onFrame(Duration elapsed) {
    final seconds = math.min(
      _maxStepSeconds,
      (elapsed - _lastFrame).inMicroseconds / Duration.microsecondsPerSecond,
    );
    _lastFrame = elapsed;
    if (_live) {
      _runFeed(seconds);
    }
    if (_autopilot) {
      _pilotTime += seconds;
      _controller.jumpToLatest(slotExtent: _pilotSlotExtent());
    }
  }

  /// Applies what the feed delivered in the last [seconds] and rebuilds the
  /// chart once for all of it.
  void _runFeed(double seconds) {
    _dueTicks += seconds * widget.ticksPerSecond;
    _dueBars += seconds * widget.barsPerSecond;
    if (_dueTicks < 1 && _dueBars < 1) {
      return;
    }
    final perBar = math.max<double>(
      1,
      widget.ticksPerSecond / math.max(1, widget.barsPerSecond),
    );
    setState(() {
      for (; _dueBars >= 1; _dueBars--) {
        _market.nextBar();
      }
      for (; _dueTicks >= 1; _dueTicks--) {
        _market.tick(perBar: perBar);
      }
    });
  }

  /// Swings between the zoom limits, by the same factor each second, so it
  /// looks even. Starts zoomed in.
  double _pilotSlotExtent() {
    final swing = (1 + math.cos(2 * math.pi * _pilotTime / _pilotSeconds)) / 2;
    return _minSlotExtent * math.pow(_maxSlotExtent / _minSlotExtent, swing);
  }

  void _takeOver() {
    if (_autopilot) {
      setState(() => _autopilot = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          FrameStatsBar(stats: _stats),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton(
                onPressed: () => setState(() => _autopilot = !_autopilot),
                child: Text(_autopilot ? "Stop autopilot" : "Start autopilot"),
              ),
              OutlinedButton(
                onPressed: () => setState(() => _live = !_live),
                child: Text(_live ? "Pause feed" : "Resume feed"),
              ),
              OutlinedButton(
                onPressed: _controller.jumpToLatest,
                child: const Text("Jump to latest"),
              ),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => Text(_viewLabel()),
              ),
            ],
          ),
          Expanded(
            child: Listener(
              onPointerDown: (_) => _takeOver(),
              onPointerSignal: (_) => _takeOver(),
              onPointerPanZoomStart: (_) => _takeOver(),
              child: _buildChart(colors),
            ),
          ),
        ],
      ),
    );
  }

  String _viewLabel() {
    final (start, end) = _controller.visibleRange;
    final inView = math.max(0, math.min(end, _market.length) - start);
    return "${_count.format(inView)} of ${_count.format(_market.length)} "
        "candles in view";
  }

  Widget _buildChart(ColorPalette colors) => InteractiveChart<int>(
    controller: _controller,
    data: _market.rows,
    timeOf: _market.timeOf,
    initialSlotExtent: _maxSlotExtent,
    minSlotExtent: _minSlotExtent,
    maxSlotExtent: _maxSlotExtent,
    valueAxis: const ValueAxisConfig(minWidth: 64),
    timeAxis: const TimeAxisConfig(formatter: formatTimeMark),
    layers: [
      const GridLayer<int>(),
      HistogramLayer<int>(
        heightFraction: 0.15,
        valueOf: _market.volumeOf,
        colorOf: (row) => (_market.isUp(row) ? colors.green : colors.red)
            .withValues(alpha: 0.5),
      ),
      CandleLayer<int>(
        openOf: _market.openOf,
        highOf: _market.highOf,
        lowOf: _market.lowOf,
        closeOf: _market.closeOf,
        colorOf: (row) => _market.isUp(row) ? colors.green : colors.red,
      ),
      for (var i = 0; i < widget.averages; i++)
        LineLayer<int>(
          valueOf: _market.averageOf(i),
          color: HSVColor.fromAHSV(
            1,
            360 * i / widget.averages,
            0.8,
            0.9,
          ).toColor(),
        ),
      PriceTagLayer<int>(valueOf: _market.closeOf),
      CrosshairLayer<int>(
        valueOf: _market.closeOf,
        rightBuilder: valueLabel(),
        bottomBuilder: timeLabel(),
      ),
    ],
  );
}
