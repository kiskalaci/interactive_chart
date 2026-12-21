import "package:flutter/material.dart";
import "package:interactive_chart/candle.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:widgetbook/widgetbook.dart";
import "package:widgetbook_annotation/widgetbook_annotation.dart" as widgetbook;

/// One chart in each of the built-in themes, or a single one chosen by a knob.
///
/// A `ChartTheme` colours the background, grid, candles, line, volume bars,
/// axis labels, crosshair and price tag in one go; layers and axes only need a
/// colour of their own where they should differ. The last knob switches the
/// up colour to a custom one, to show `ChartTheme.copyWith`.
@widgetbook.UseCase(name: "Themes", type: InteractiveChart)
Widget themesUseCase(BuildContext context) => _ThemesDemo(
  themeName: context.knobs.object.dropdown(
    label: "Theme",
    options: _themes.keys.toList(),
    initialOption: "All",
  ),
  line: context.knobs.boolean(label: "Line instead of candles"),
  showVolume: context.knobs.boolean(label: "Show volume", initialValue: true),
  customUp: context.knobs.boolean(label: "Custom up colour (copyWith)"),
);

final _themes = <String, ChartTheme?>{
  "All": null,
  "Classic": ChartTheme.classic,
  "Dark": ChartTheme.dark,
  "Midnight": ChartTheme.midnight,
  "Monochrome": ChartTheme.monochrome,
  "Neon": ChartTheme.neon,
};

class _ThemesDemo extends StatelessWidget {
  const _ThemesDemo({
    required this.themeName,
    required this.line,
    required this.showVolume,
    required this.customUp,
  });

  final String themeName;
  final bool line;
  final bool showVolume;
  final bool customUp;

  static final _candles = generateDemoCandles(count: 150, seed: 31);

  Widget _chart(String name, ChartTheme theme) {
    final themed = customUp
        ? theme.copyWith(up: const Color(0xFFFFB300))
        : theme;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveChart<Candle>(
              data: _candles,
              timeOf: (c) => c.time,
              initialSlotExtent: 8,
              theme: themed,
              valueAxis: const ValueAxisConfig(),
              timeAxis: const TimeAxisConfig(),
              layers: [
                const GridLayer<Candle>(),
                if (showVolume)
                  HistogramLayer<Candle>(
                    valueOf: (c) => c.volume,
                    heightFraction: 0.15,
                  ),
                if (line)
                  LineLayer<Candle>(valueOf: (c) => c.close, fill: true)
                else
                  CandleLayer<Candle>(
                    openOf: (c) => c.open,
                    highOf: (c) => c.high,
                    lowOf: (c) => c.low,
                    closeOf: (c) => c.close,
                  ),
                PriceTagLayer<Candle>(valueOf: (c) => c.close),
                CrosshairLayer<Candle>(
                  valueOf: (c) => c.close,
                  timeOf: (c) => c.time,
                ),
              ],
            ),
          ),
          Positioned(
            left: 12,
            top: 8,
            child: IgnorePointer(
              child: Text(
                name,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: theme.axisText,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final single = _themes[themeName];
    if (single != null) {
      return _chart(themeName, single);
    }
    final all = [
      for (final MapEntry(key: name, value: theme) in _themes.entries)
        if (theme != null) _chart(name, theme),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 900 ? 2 : 1;
        return GridView.count(
          crossAxisCount: columns,
          childAspectRatio: constraints.maxWidth / columns / 300,
          children: all,
        );
      },
    );
  }
}
