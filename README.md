# interactive_chart

A generic, layer-based interactive time-series chart for Flutter
(candlesticks, OHLC bars, lines, histograms, crosshair, pan/zoom, live and paginated data).
It is a proof of concept: see [docs/poc_notes.md](docs/poc_notes.md) for what is
and isn't implemented, and [docs/requirements.md](docs/requirements.md) for the
full specification.

## Theming

Colours, text styles, sizes, spacings and formatters come from
`InteractiveChartThemeData`. Give it to the charts below with an
`InteractiveChartTheme` widget:

```dart
InteractiveChartTheme(
  data: const InteractiveChartThemeData.light(),
  darkData: const InteractiveChartThemeData.dark().copyWith(
    candle: const ChartCandleTheme.dark().copyWith(
      upColor: const Color(0xFF26A69A),
      downColor: const Color(0xFFEF5350),
    ),
  ),
  child: chart,
)
```

Without one, a chart takes the built-in light or dark look, and `darkData` or
`data` is picked, by the brightness of the platform.

The package does not depend on a Material library, so it does not see the
brightness of an app's theme. An app that sets light or dark itself passes the
matching look from below its theme:

```dart
MaterialApp(
  builder: (context, child) => InteractiveChartTheme(
    data: Theme.of(context).brightness == Brightness.dark
        ? const InteractiveChartThemeData.dark()
        : const InteractiveChartThemeData.light(),
    child: child!,
  ),
)
```

What a layer or an axis config is given explicitly wins over the theme. For
volume bars in the theme's up and down colours, give `HistogramLayer` an
`isUp` instead of a `colorOf`. `upDownColor` does not read the theme.

Gesture tuning (zoom speed, momentum, overscroll) is not part of the theme.

## Widgetbook

A live demo is deployed at
<https://kiskalaci.github.io/interactive_chart/>.

A separate project in [widgetbook/](widgetbook/) demonstrates the chart:

```
cd widgetbook
flutter pub get
flutter run -d chrome
```

After adding or changing use cases, regenerate with
`dart run build_runner build -d`.

## Tests

```
flutter test                      # Dart VM
flutter test --platform chrome    # a real browser
```

Every widget test runs at five screen sizes (sm, m, l, xl, xxl) in a mobile
and a browser environment; see "Screen sizes and environments" in
[docs/poc_notes.md](docs/poc_notes.md).

The latest coverage report from `main` is published at
<https://kiskalaci.github.io/interactive_chart/coverage/>.
