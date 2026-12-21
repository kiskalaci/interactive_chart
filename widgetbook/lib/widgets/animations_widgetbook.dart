import "package:material_ui/material_ui.dart";
import "package:interactive_chart/candle.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/color_palette.dart";
import "package:widgetbook/widgetbook.dart";
import "package:widgetbook_annotation/widgetbook_annotation.dart" as widgetbook;

/// The chart's animations, each switched on by a knob.
///
/// - **Smooth autoscale** eases the price axis when a pan brings taller
///   candles into view, instead of snapping. Drag the chart slowly through a
///   trend to see it.
/// - **Momentum pan** keeps a touch drag gliding after you let go (a mouse
///   drag never glides): flick the chart with a finger, or in a browser's
///   touch emulation.
/// - **Reveal** sweeps the chart in from the left when it first appears.
///   Changing its knobs replays it.
/// - **Animate to latest** glides to the newest candle; any touch interrupts.
@widgetbook.UseCase(name: "Animations", type: InteractiveChart)
Widget animationsUseCase(BuildContext context) => _AnimationsDemo(
  autoscale: context.knobs.boolean(
    label: "Smooth autoscale",
    initialValue: true,
  ),
  autoscaleMs: context.knobs.int.slider(
    label: "Autoscale duration (ms)",
    initialValue: 250,
    min: 50,
    max: 1000,
  ),
  fling: context.knobs.boolean(label: "Momentum pan", initialValue: true),
  reveal: context.knobs.boolean(label: "Reveal on show", initialValue: true),
  revealMs: context.knobs.int.slider(
    label: "Reveal duration (ms)",
    initialValue: 700,
    min: 100,
    max: 3000,
  ),
  glideMs: context.knobs.int.slider(
    label: "Animate to latest (ms)",
    initialValue: 600,
    min: 100,
    max: 3000,
  ),
);

class _AnimationsDemo extends StatefulWidget {
  const _AnimationsDemo({
    required this.autoscale,
    required this.autoscaleMs,
    required this.fling,
    required this.reveal,
    required this.revealMs,
    required this.glideMs,
  });

  final bool autoscale;
  final int autoscaleMs;
  final bool fling;
  final bool reveal;
  final int revealMs;
  final int glideMs;

  @override
  State<_AnimationsDemo> createState() => _AnimationsDemoState();
}

class _AnimationsDemoState extends State<_AnimationsDemo> {
  final _controller = InteractiveChartController();
  // A long, trending series, so panning changes the visible price range.
  late final List<Candle> _candles = generateDemoCandles(count: 1500, seed: 21);
  int _replay = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ChartAnimations get _animations => ChartAnimations(
    autoscale: widget.autoscale
        ? Duration(milliseconds: widget.autoscaleMs)
        : null,
    fling: widget.fling,
    reveal: widget.reveal ? Duration(milliseconds: widget.revealMs) : null,
  );

  @override
  Widget build(BuildContext context) {
    final colors = ColorPalette.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _controller.animateToLatest(
                  duration: Duration(milliseconds: widget.glideMs),
                ),
                icon: const Icon(Icons.fast_forward),
                label: const Text("Animate to latest"),
              ),
              OutlinedButton.icon(
                onPressed: _controller.jumpToStart,
                icon: const Icon(Icons.first_page),
                label: const Text("Jump to start"),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _replay++),
                icon: const Icon(Icons.replay),
                label: const Text("Replay reveal"),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: InteractiveChart<Candle>(
              // The key restarts the chart, which replays the reveal.
              key: ValueKey((_replay, widget.reveal, widget.revealMs)),
              controller: _controller,
              data: _candles,
              timeOf: (c) => c.time,
              initialSlotExtent: 10,
              animations: _animations,
              valueAxis: const ValueAxisConfig(),
              timeAxis: const TimeAxisConfig(),
              layers: [
                const GridLayer<Candle>(),
                CandleLayer<Candle>(
                  openOf: (c) => c.open,
                  highOf: (c) => c.high,
                  lowOf: (c) => c.low,
                  closeOf: (c) => c.close,
                  upColor: colors.green,
                  downColor: colors.red,
                ),
                CrosshairLayer<Candle>(
                  valueOf: (c) => c.close,
                  timeOf: (c) => c.time,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
