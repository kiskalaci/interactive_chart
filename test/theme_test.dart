import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:material_ui/material_ui.dart";

import "support/chart_harness.dart";
import "support/painted.dart";

const _a = Color(0xFF010203);
const _b = Color(0xFF040506);

final List<int> _data = intSeries(0, 40);

CandleLayer<int> _candles({Color Function(int)? colorOf}) => CandleLayer<int>(
  openOf: (i) => 10,
  highOf: (i) => 12,
  lowOf: (i) => 9,
  closeOf: (i) => 11,
  colorOf: colorOf,
);

Widget _chart({List<ChartLayer<int>>? layers}) => InteractiveChart<int>(
  data: _data,
  timeOf: minuteTime,
  valueAxis: const ValueAxisConfig(),
  timeAxis: const TimeAxisConfig(),
  layers: layers ?? [_candles()],
);

ChartCandleTheme _up(Color color) => ChartCandleTheme(upColor: color);

InteractiveChartThemeData _themeData(Color color) =>
    InteractiveChartThemeData(candle: _up(color));

Set<Color> _painted(WidgetTester tester) => {
  for (final c in paintedCandles(tester)) c.color,
};

void main() {
  group("InteractiveChartTheme.of", () {
    Future<InteractiveChartThemeData> read(
      WidgetTester tester,
      Widget Function(Widget probe) wrap,
    ) async {
      late InteractiveChartThemeData found;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              found = InteractiveChartTheme.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return found;
    }

    testWidgets("without any theme it follows the platform", (tester) async {
      for (final brightness in Brightness.values) {
        final found = await read(
          tester,
          (probe) => MediaQuery(
            data: MediaQueryData(platformBrightness: brightness),
            child: probe,
          ),
        );
        expect(found, InteractiveChartThemeData.fromBrightness(brightness));
      }
    });

    testWidgets("an InteractiveChartTheme wins, with a dark variant", (
      tester,
    ) async {
      for (final (brightness, color) in [
        (Brightness.light, _a),
        (Brightness.dark, _b),
      ]) {
        final found = await read(
          tester,
          (probe) => MediaQuery(
            data: MediaQueryData(platformBrightness: brightness),
            child: InteractiveChartTheme(
              data: _themeData(_a),
              darkData: _themeData(_b),
              child: probe,
            ),
          ),
        );
        expect(found.candle.upColor, color);
      }
    });
  });

  group("a chart", () {
    Widget themed(InteractiveChartThemeData data, {Widget? chart}) =>
        MaterialApp(
          home: InteractiveChartTheme(data: data, child: chart ?? _chart()),
        );

    testWidgets("repaints when the theme changes", (tester) async {
      final chart = _chart();
      await tester.pumpWidget(themed(_themeData(_a), chart: chart));
      await tester.pumpAndSettle();
      expect(_painted(tester), {_a});
      await tester.pumpWidget(themed(_themeData(_b), chart: chart));
      await tester.pumpAndSettle();
      expect(_painted(tester), {_b});
    });

    testWidgets("prefers the theme's resolver, and the layer's over it", (
      tester,
    ) async {
      final data = InteractiveChartThemeData(
        candle: ChartCandleTheme(
          colorResolver: (values) => values.close > values.open ? _a : _b,
        ),
      );
      await tester.pumpWidget(themed(data));
      await tester.pumpAndSettle();
      expect(_painted(tester), {_a});
      await tester.pumpWidget(
        themed(
          data,
          chart: _chart(layers: [_candles(colorOf: (_) => _b)]),
        ),
      );
      await tester.pumpAndSettle();
      expect(_painted(tester), {_b});
    });

    testWidgets("takes axis spacings and formatters from the theme", (
      tester,
    ) async {
      await tester.pumpWidget(
        themed(
          InteractiveChartThemeData(
            valueAxis: ChartValueAxisTheme(
              initialWidth: 120,
              formatter: (value, decimals) => "v",
            ),
            timeAxis: const ChartTimeAxisTheme(height: 40),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("v"), findsWidgets);
      final chart = tester.getSize(find.byType(InteractiveChart<int>));
      final plot = tester.getSize(find.byType(ClipRect).last);
      expect(plot.width, chart.width - 120);
      expect(plot.height, chart.height - 40);
    });

    testWidgets("lets the value axis narrow again for smaller labels", (
      tester,
    ) async {
      InteractiveChartThemeData data(double size) => InteractiveChartThemeData(
        valueAxis: ChartValueAxisTheme(
          initialWidth: 10,
          textStyle: TextStyle(fontSize: size),
        ),
      );
      Future<double> plotWidth(double size) async {
        await tester.pumpWidget(themed(data(size)));
        await tester.pumpAndSettle();
        return tester.getSize(find.byType(ClipRect).last).width;
      }

      final large = await plotWidth(30);
      expect(await plotWidth(8), greaterThan(large));
    });
  });

  test("copyWith and lerp", () {
    const light = InteractiveChartThemeData.light();
    const dark = InteractiveChartThemeData.dark();
    expect(light.copyWith(), light);
    expect(light.lerp(dark, 0), light);
    expect(light.lerp(dark, 1), dark);
    expect(dark.lerp(light, 1), light);
  });
}
