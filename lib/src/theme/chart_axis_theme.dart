import "dart:ui" show lerpDouble;

import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";

/// Look of the value axis. A `ValueAxisConfig` overrides it for one chart.
class ChartValueAxisTheme extends Equatable {
  const ChartValueAxisTheme({
    this.textStyle = const TextStyle(fontSize: 11, color: Color(0xFF757575)),
    this.labelPadding = 4,
    this.initialWidth = 56,
    this.minWidth = 0,
    this.tickCount = 5,
    this.formatter,
  }) : assert(tickCount > 0, "tickCount must be positive");

  /// The dark look.
  const ChartValueAxisTheme.dark()
    : this(textStyle: const TextStyle(fontSize: 11, color: Color(0xFF9E9E9E)));

  /// Style of the tick labels.
  final TextStyle textStyle;

  /// The space between a label and each side of the axis.
  final double labelPadding;

  /// The width the axis starts with. It grows to fit wider labels.
  final double initialWidth;

  /// The least width of the axis.
  final double minWidth;

  /// About how many ticks, and so grid lines, the axis aims for.
  final int tickCount;

  /// Builds the text of a tick, with `decimals` enough to tell adjacent ticks
  /// apart. Null prints the value with that many decimals.
  final String Function(double value, int decimals)? formatter;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartValueAxisTheme copyWith({
    TextStyle? textStyle,
    double? labelPadding,
    double? initialWidth,
    double? minWidth,
    int? tickCount,
    String Function(double value, int decimals)? formatter,
  }) => ChartValueAxisTheme(
    textStyle: textStyle ?? this.textStyle,
    labelPadding: labelPadding ?? this.labelPadding,
    initialWidth: initialWidth ?? this.initialWidth,
    minWidth: minWidth ?? this.minWidth,
    tickCount: tickCount ?? this.tickCount,
    formatter: formatter ?? this.formatter,
  );

  /// Between this and [other]. What cannot be blended switches half way.
  ChartValueAxisTheme lerp(ChartValueAxisTheme other, double t) =>
      ChartValueAxisTheme(
        textStyle: TextStyle.lerp(textStyle, other.textStyle, t) ?? textStyle,
        labelPadding:
            lerpDouble(labelPadding, other.labelPadding, t) ?? labelPadding,
        initialWidth:
            lerpDouble(initialWidth, other.initialWidth, t) ?? initialWidth,
        minWidth: lerpDouble(minWidth, other.minWidth, t) ?? minWidth,
        tickCount: t < 0.5 ? tickCount : other.tickCount,
        formatter: t < 0.5 ? formatter : other.formatter,
      );

  @override
  List<Object?> get props => [
    textStyle,
    labelPadding,
    initialWidth,
    minWidth,
    tickCount,
    formatter,
  ];
}

/// Look of the time axis. A `TimeAxisConfig` overrides it for one chart.
class ChartTimeAxisTheme extends Equatable {
  const ChartTimeAxisTheme({
    this.textStyle = const TextStyle(fontSize: 11, color: Color(0xFF757575)),
    this.emphasizedTextStyle = const TextStyle(
      fontSize: 11,
      color: Color(0xFF757575),
      fontWeight: FontWeight.w600,
    ),
    this.heaviestFontWeight = FontWeight.bold,
    this.height = 22,
    this.labelTopPadding = 4,
    this.minLabelSpacing = 56,
    this.formatter,
  }) : assert(minLabelSpacing > 0, "minLabelSpacing must be positive");

  /// The dark look.
  const ChartTimeAxisTheme.dark()
    : this(
        textStyle: const TextStyle(fontSize: 11, color: Color(0xFF9E9E9E)),
        emphasizedTextStyle: const TextStyle(
          fontSize: 11,
          color: Color(0xFFBDBDBD),
          fontWeight: FontWeight.w600,
        ),
      );

  /// Style of ordinary marks, those below a month boundary.
  final TextStyle textStyle;

  /// Style of month and year boundaries.
  final TextStyle emphasizedTextStyle;

  /// The font weight of the heaviest marks on screen.
  final FontWeight heaviestFontWeight;

  /// The height of the axis at a text scale of 1. It grows with the scale.
  final double height;

  /// The space above a label.
  final double labelTopPadding;

  /// The least distance between the centres of two labelled marks.
  final double minLabelSpacing;

  /// Builds the text of a mark. Null uses a default for its weight.
  final String Function(DateTime time, TickMarkWeight weight)? formatter;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartTimeAxisTheme copyWith({
    TextStyle? textStyle,
    TextStyle? emphasizedTextStyle,
    FontWeight? heaviestFontWeight,
    double? height,
    double? labelTopPadding,
    double? minLabelSpacing,
    String Function(DateTime time, TickMarkWeight weight)? formatter,
  }) => ChartTimeAxisTheme(
    textStyle: textStyle ?? this.textStyle,
    emphasizedTextStyle: emphasizedTextStyle ?? this.emphasizedTextStyle,
    heaviestFontWeight: heaviestFontWeight ?? this.heaviestFontWeight,
    height: height ?? this.height,
    labelTopPadding: labelTopPadding ?? this.labelTopPadding,
    minLabelSpacing: minLabelSpacing ?? this.minLabelSpacing,
    formatter: formatter ?? this.formatter,
  );

  /// Between this and [other]. What cannot be blended switches half way.
  ChartTimeAxisTheme lerp(ChartTimeAxisTheme other, double t) =>
      ChartTimeAxisTheme(
        textStyle: TextStyle.lerp(textStyle, other.textStyle, t) ?? textStyle,
        emphasizedTextStyle:
            TextStyle.lerp(emphasizedTextStyle, other.emphasizedTextStyle, t) ??
            emphasizedTextStyle,
        heaviestFontWeight:
            FontWeight.lerp(heaviestFontWeight, other.heaviestFontWeight, t) ??
            heaviestFontWeight,
        height: lerpDouble(height, other.height, t) ?? height,
        labelTopPadding:
            lerpDouble(labelTopPadding, other.labelTopPadding, t) ??
            labelTopPadding,
        minLabelSpacing:
            lerpDouble(minLabelSpacing, other.minLabelSpacing, t) ??
            minLabelSpacing,
        formatter: t < 0.5 ? formatter : other.formatter,
      );

  @override
  List<Object?> get props => [
    textStyle,
    emphasizedTextStyle,
    heaviestFontWeight,
    height,
    labelTopPadding,
    minLabelSpacing,
    formatter,
  ];
}
