import "dart:ui" show lerpDouble;

import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/theme/chart_axis_theme.dart";
import "package:interactive_chart/src/theme/chart_event_theme.dart";
import "package:interactive_chart/src/theme/chart_marker_theme.dart";
import "package:interactive_chart/src/theme/chart_series_theme.dart";

/// Everything about how an `InteractiveChart` and its layers look.
///
/// Give it to the charts below with an `InteractiveChartTheme` widget:
///
/// ```dart
/// InteractiveChartTheme(
///   data: const InteractiveChartThemeData.light(),
///   darkData: const InteractiveChartThemeData.dark(),
///   child: chart,
/// )
/// ```
///
/// What a layer or an axis config is given explicitly wins over the theme.
class InteractiveChartThemeData extends Equatable {
  /// The light look, with any part replaced.
  const InteractiveChartThemeData({
    this.backgroundColor,
    this.autoscalePadding = 0.05,
    this.valueAxis = const ChartValueAxisTheme(),
    this.timeAxis = const ChartTimeAxisTheme(),
    this.grid = const ChartGridTheme(),
    this.candle = const ChartCandleTheme(),
    this.ohlc = const ChartOhlcTheme(),
    this.line = const ChartLineTheme(),
    this.histogram = const ChartHistogramTheme(),
    this.crosshair = const ChartCrosshairTheme(),
    this.priceTag = const ChartPriceTagTheme(),
    this.event = const ChartEventTheme(),
    this.pulsingDot = const ChartPulsingDotTheme(),
  }) : assert(autoscalePadding >= 0, "autoscalePadding must not be negative");

  /// The default look on a light background.
  const InteractiveChartThemeData.light() : this();

  /// The default look on a dark background.
  const InteractiveChartThemeData.dark()
    : this(
        valueAxis: const ChartValueAxisTheme.dark(),
        timeAxis: const ChartTimeAxisTheme.dark(),
        grid: const ChartGridTheme.dark(),
        candle: const ChartCandleTheme.dark(),
        ohlc: const ChartOhlcTheme.dark(),
        line: const ChartLineTheme.dark(),
        histogram: const ChartHistogramTheme.dark(),
        crosshair: const ChartCrosshairTheme.dark(),
        priceTag: const ChartPriceTagTheme.dark(),
        event: const ChartEventTheme.dark(),
        pulsingDot: const ChartPulsingDotTheme.dark(),
      );

  /// The default look for [brightness].
  factory InteractiveChartThemeData.fromBrightness(Brightness brightness) =>
      switch (brightness) {
        Brightness.light => const InteractiveChartThemeData.light(),
        Brightness.dark => const InteractiveChartThemeData.dark(),
      };

  /// Fill behind the chart and its axes. Null leaves what is behind it.
  final Color? backgroundColor;

  /// The space autoscale leaves above and below the data, as a fraction of its
  /// range.
  final double autoscalePadding;

  final ChartValueAxisTheme valueAxis;
  final ChartTimeAxisTheme timeAxis;
  final ChartGridTheme grid;
  final ChartCandleTheme candle;
  final ChartOhlcTheme ohlc;
  final ChartLineTheme line;
  final ChartHistogramTheme histogram;
  final ChartCrosshairTheme crosshair;
  final ChartPriceTagTheme priceTag;
  final ChartEventTheme event;
  final ChartPulsingDotTheme pulsingDot;

  /// A copy with the given parts replaced. A null argument keeps the current
  /// value.
  InteractiveChartThemeData copyWith({
    Color? backgroundColor,
    double? autoscalePadding,
    ChartValueAxisTheme? valueAxis,
    ChartTimeAxisTheme? timeAxis,
    ChartGridTheme? grid,
    ChartCandleTheme? candle,
    ChartOhlcTheme? ohlc,
    ChartLineTheme? line,
    ChartHistogramTheme? histogram,
    ChartCrosshairTheme? crosshair,
    ChartPriceTagTheme? priceTag,
    ChartEventTheme? event,
    ChartPulsingDotTheme? pulsingDot,
  }) => InteractiveChartThemeData(
    backgroundColor: backgroundColor ?? this.backgroundColor,
    autoscalePadding: autoscalePadding ?? this.autoscalePadding,
    valueAxis: valueAxis ?? this.valueAxis,
    timeAxis: timeAxis ?? this.timeAxis,
    grid: grid ?? this.grid,
    candle: candle ?? this.candle,
    ohlc: ohlc ?? this.ohlc,
    line: line ?? this.line,
    histogram: histogram ?? this.histogram,
    crosshair: crosshair ?? this.crosshair,
    priceTag: priceTag ?? this.priceTag,
    event: event ?? this.event,
    pulsingDot: pulsingDot ?? this.pulsingDot,
  );

  /// Between this and [other]. What cannot be blended switches half way.
  InteractiveChartThemeData lerp(InteractiveChartThemeData other, double t) =>
      InteractiveChartThemeData(
        backgroundColor: Color.lerp(backgroundColor, other.backgroundColor, t),
        autoscalePadding:
            lerpDouble(autoscalePadding, other.autoscalePadding, t) ??
            autoscalePadding,
        valueAxis: valueAxis.lerp(other.valueAxis, t),
        timeAxis: timeAxis.lerp(other.timeAxis, t),
        grid: grid.lerp(other.grid, t),
        candle: candle.lerp(other.candle, t),
        ohlc: ohlc.lerp(other.ohlc, t),
        line: line.lerp(other.line, t),
        histogram: histogram.lerp(other.histogram, t),
        crosshair: crosshair.lerp(other.crosshair, t),
        priceTag: priceTag.lerp(other.priceTag, t),
        event: event.lerp(other.event, t),
        pulsingDot: pulsingDot.lerp(other.pulsingDot, t),
      );

  @override
  List<Object?> get props => [
    backgroundColor,
    autoscalePadding,
    valueAxis,
    timeAxis,
    grid,
    candle,
    ohlc,
    line,
    histogram,
    crosshair,
    priceTag,
    event,
    pulsingDot,
  ];
}
