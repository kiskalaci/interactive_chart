import "dart:async";
import "dart:math" as math;

import "package:flutter/material.dart";
import "package:interactive_chart/candle.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/color_palette.dart";
import "package:widgetbook/widgetbook.dart";
import "package:widgetbook_annotation/widgetbook_annotation.dart" as widgetbook;

/// A fast live feed, to show how the newest bar animates.
///
/// Each tick updates the last candle in place; every few ticks a new candle
/// starts. With **Animate latest value** on, the last candle (or line point)
/// glides to each new value instead of jumping, with **Smooth autoscale** the
/// price axis eases along with it, and with **Flash price tag** the tag on the
/// price axis flashes green on a rise and red on a fall. Switch them off to
/// compare.
@widgetbook.UseCase(name: "Live ticks", type: InteractiveChart)
Widget liveTicksUseCase(BuildContext context) => _LiveTicksDemo(
  line: context.knobs.boolean(label: "Line instead of candles"),
  tickMs: context.knobs.int.slider(
    label: "Tick every (ms)",
    initialValue: 500,
    min: 100,
    max: 2000,
  ),
  ticksPerBar: context.knobs.int.slider(
    label: "Ticks per bar",
    initialValue: 12,
    min: 2,
    max: 40,
  ),
  animateLatest: context.knobs.boolean(
    label: "Animate latest value",
    initialValue: true,
  ),
  latestMs: context.knobs.int.slider(
    label: "Latest value duration (ms)",
    initialValue: 300,
    min: 50,
    max: 1500,
  ),
  smoothAutoscale: context.knobs.boolean(
    label: "Smooth autoscale",
    initialValue: true,
  ),
  flash: context.knobs.boolean(label: "Flash price tag", initialValue: true),
  volatility: context.knobs.double.slider(
    label: "Volatility",
    initialValue: 1,
    min: 0.2,
    max: 6,
  ),
);

class _LiveTicksDemo extends StatefulWidget {
  const _LiveTicksDemo({
    required this.line,
    required this.tickMs,
    required this.ticksPerBar,
    required this.animateLatest,
    required this.latestMs,
    required this.smoothAutoscale,
    required this.flash,
    required this.volatility,
  });

  final bool line;
  final int tickMs;
  final int ticksPerBar;
  final bool animateLatest;
  final int latestMs;
  final bool smoothAutoscale;
  final bool flash;
  final double volatility;

  @override
  State<_LiveTicksDemo> createState() => _LiveTicksDemoState();
}

class _LiveTicksDemoState extends State<_LiveTicksDemo> {
  final _random = math.Random(5);
  late List<Candle> _candles = generateDemoCandles(count: 120, seed: 9);
  int _ticksInBar = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(_LiveTicksDemo old) {
    super.didUpdateWidget(old);
    if (old.tickMs != widget.tickMs) {
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: widget.tickMs), (_) {
      final (next, ticks) = tickLiveCandles(
        List.of(_candles),
        ticksInBar: _ticksInBar,
        ticksPerBar: widget.ticksPerBar,
        random: _random,
        volatility: widget.volatility,
      );
      setState(() {
        _candles = next;
        _ticksInBar = ticks;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: InteractiveChart<Candle>(
        data: _candles,
        timeOf: (c) => c.time,
        initialSlotExtent: 16,
        animations: ChartAnimations(
          latest: widget.animateLatest
              ? Duration(milliseconds: widget.latestMs)
              : null,
          autoscale: widget.smoothAutoscale
              ? const Duration(milliseconds: 250)
              : null,
        ),
        valueAxis: const ValueAxisConfig(),
        timeAxis: const TimeAxisConfig(),
        layers: [
          const GridLayer<Candle>(),
          if (widget.line)
            LineLayer<Candle>(
              valueOf: (c) => c.close,
              color: colors.blue,
              fill: true,
              latestPointBuilder: (context, candle, index) =>
                  PulsingDot(color: colors.blue),
            )
          else
            CandleLayer<Candle>(
              openOf: (c) => c.open,
              highOf: (c) => c.high,
              lowOf: (c) => c.low,
              closeOf: (c) => c.close,
              upColor: colors.green,
              downColor: colors.red,
            ),
          PriceTagLayer<Candle>(
            valueOf: (c) => c.close,
            tagColor: colors.blue,
            flashUpColor: widget.flash ? colors.green : null,
            flashDownColor: widget.flash ? colors.red : null,
          ),
          CrosshairLayer<Candle>(
            valueOf: (c) => c.close,
            timeOf: (c) => c.time,
          ),
        ],
      ),
    );
  }
}
