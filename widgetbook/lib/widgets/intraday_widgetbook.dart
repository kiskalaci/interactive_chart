import "dart:async";
import "dart:math" as math;

import "package:interactive_chart/candle.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/color_palette.dart";
import "package:interactive_chart_widgetbook/crosshair_labels.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:widgetbook/widgetbook.dart";
import "package:widgetbook_annotation/widgetbook_annotation.dart" as widgetbook;

/// One trading day in 5-minute candles, with a live subscription.
///
/// The whole session, 09:30 to 16:00, always fills the width: the chart
/// neither scrolls nor zooms, and candles arrive from left to right. The feed
/// runs on a simulated clock, one tick per second, so a new candle does not
/// take five real minutes. At the close the next session starts over.
@widgetbook.UseCase(name: "Intraday (live, 5 minutes)", type: InteractiveChart)
Widget intradayUseCase(BuildContext context) => _IntradayDemo(
  secondsPerTick: context.knobs.int.slider(
    label: "Market seconds per real second",
    initialValue: 15,
    min: 1,
    max: 300,
  ),
  series: context.knobs.object.dropdown(
    label: "Series",
    options: _Series.values,
    labelBuilder: (v) => v.name,
    initialOption: _Series.candles,
  ),
  showVolume: context.knobs.boolean(label: "Show volume", initialValue: true),
);

enum _Series { candles, line }

class _IntradayDemo extends StatefulWidget {
  const _IntradayDemo({
    required this.secondsPerTick,
    required this.series,
    required this.showVolume,
  });

  final int secondsPerTick;
  final _Series series;
  final bool showVolume;

  @override
  State<_IntradayDemo> createState() => _IntradayDemoState();
}

class _IntradayDemoState extends State<_IntradayDemo> {
  static const _candle = Duration(minutes: 5);
  static const _session = Duration(hours: 6, minutes: 30);

  /// How many candles a whole session has.
  static final int _slots = _session.inMinutes ~/ _candle.inMinutes;

  /// The session is this far along when the demo opens.
  static const _seeded = 24;

  static const _valueAxisWidth = 64.0;

  static final _time = DateFormat.Hm();

  final _random = math.Random(5);
  final _open = DateUtils.dateOnly(DateTime.now())
      .add(const Duration(hours: 9, minutes: 30));

  late List<Candle> _candles;

  /// The simulated market clock.
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startSession(_seeded);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Opens the session with [count] candles already in it. Never fewer than
  /// two, which the chart needs to tell how far apart future slots are.
  void _startSession(int count) {
    var price = 100.0;
    _candles = [
      for (var i = 0; i < count; i++)
        () {
          final open = price;
          price = _step(open, 1.2);
          return Candle(
            time: _open.add(_candle * i),
            open: open,
            high: math.max(open, price) + _random.nextDouble() * 0.3,
            low: math.min(open, price) - _random.nextDouble() * 0.3,
            close: price,
            volume: 1000 + _random.nextDouble() * 4000,
          );
        }(),
    ];
    _now = _open.add(_candle * count);
  }

  double _step(double price, double size) =>
      math.max(1, price + (_random.nextDouble() - 0.5) * size);

  /// One message of the subscription: it updates the forming candle, or
  /// starts the next one once the clock has passed into it.
  void _onTick() {
    setState(() {
      _now = _now.add(Duration(seconds: widget.secondsPerTick));
      if (!_now.isBefore(_open.add(_session))) {
        _startSession(2);
        return;
      }
      final last = _candles.last;
      final volume = widget.secondsPerTick * (5 + _random.nextDouble() * 10);
      // A tick moves the price more the more market time it stands for.
      final size = 0.08 * math.sqrt(widget.secondsPerTick);
      if (_now.difference(last.time) >= _candle) {
        final close = _step(last.close, size);
        _candles = [
          ..._candles,
          Candle(
            time: last.time.add(_candle),
            open: last.close,
            high: math.max(last.close, close),
            low: math.min(last.close, close),
            close: close,
            volume: volume,
          ),
        ];
      } else {
        final close = _step(last.close, size);
        _candles = [
          ..._candles.take(_candles.length - 1),
          last.copyWith(
            high: math.max(last.high, close),
            low: math.min(last.low, close),
            close: close,
            volume: last.volume + volume,
          ),
        ];
      }
    });
  }

  ChartLayer<Candle> _seriesLayer(ColorPalette colors) =>
      switch (widget.series) {
        _Series.candles => CandleLayer<Candle>(
          openOf: (c) => c.open,
          highOf: (c) => c.high,
          lowOf: (c) => c.low,
          closeOf: (c) => c.close,
          colorOf: (c) => c.close >= c.open ? colors.green : colors.red,
        ),
        _Series.line => LineLayer<Candle>(
          valueOf: (c) => c.close,
          color: colors.blue,
          fill: true,
          latestPointBuilder: (context, candle, index) =>
              PulsingDot(color: colors.blue),
        ),
      };

  @override
  Widget build(BuildContext context) {
    final last = _candles.last;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        spacing: 8,
        children: [
          Text(
            "Live · market time ${_time.format(_now)} · "
            "last ${last.close.toStringAsFixed(2)}",
            softWrap: true,
          ),
          Expanded(child: LayoutBuilder(builder: _buildChart)),
        ],
      ),
    );
  }

  Widget _buildChart(BuildContext context, BoxConstraints constraints) {
    final colors = ColorPalette.of(context);
    // Just wide enough apart for the whole session to fill the plot.
    final slotExtent =
        math.max<double>(1, constraints.maxWidth - _valueAxisWidth) / _slots;
    return InteractiveChart<Candle>(
      // The zoom is read once, so a new width needs a new chart.
      key: ValueKey(slotExtent),
      data: _candles,
      timeOf: (c) => c.time,
      initialAnchor: ChartAnchor.left,
      initialSlotExtent: slotExtent,
      // Half a slot, so that the time axis is labelled up to the close: the
      // chart projects future slots by the smallest zoom.
      minSlotExtent: slotExtent / 2,
      maxSlotExtent: slotExtent,
      panEnabled: false,
      zoomEnabled: false,
      valueAxis: const ValueAxisConfig(minWidth: _valueAxisWidth),
      timeAxis: TimeAxisConfig(formatter: (time, _) => _time.format(time)),
      layers: [
        const GridLayer<Candle>(),
        if (widget.showVolume)
          HistogramLayer<Candle>(
            heightFraction: 0.15,
            valueOf: (c) => c.volume,
            colorOf: (c) => (c.close >= c.open ? colors.green : colors.red)
                .withValues(alpha: 0.5),
          ),
        _seriesLayer(colors),
        PriceTagLayer<Candle>(valueOf: (c) => c.close),
        CrosshairLayer<Candle>(
          valueOf: (c) => c.close,
          rightBuilder: valueLabel(),
          bottomBuilder: timeLabel(),
        ),
      ],
    );
  }
}
