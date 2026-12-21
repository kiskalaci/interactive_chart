// The presets spell out every colour, even where it equals the default, so
// each reads as a complete palette.
// ignore_for_file: avoid_redundant_argument_values

import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";

/// The colours of an `InteractiveChart`. Layers and axes use them wherever
/// they were not given a colour of their own, so one theme restyles the whole
/// chart; a colour passed to a layer or axis still wins.
///
/// [classic] is what a chart without a theme looks like. [dark], [midnight],
/// [monochrome] and [neon] are ready-made alternatives, and
/// [copyWith] derives a variation of any of them.
class ChartTheme extends Equatable {
  const ChartTheme({
    this.background,
    this.grid = const Color(0x1F000000),
    this.up = const Color(0xFF22C55E),
    this.down = const Color(0xFFEF4444),
    this.line = const Color(0xFF3B82F6),
    this.volume = const Color(0x803B82F6),
    this.axisText = const Color(0xFF757575),
    this.crosshairLine = const Color(0x80000000),
    this.crosshairLabel = const Color(0xFF111111),
    this.crosshairLabelText = const Color(0xFFFFFFFF),
    this.priceTag = const Color(0xFF111111),
    this.priceTagText = const Color(0xFFFFFFFF),
  });

  /// What a chart without a theme looks like: transparent, for a light page.
  static const classic = ChartTheme();

  /// Light-on-dark counterpart of [classic], with brighter colours.
  static const dark = ChartTheme(
    grid: Color(0x1FFFFFFF),
    up: Color(0xFF4ADE80),
    down: Color(0xFFF87171),
    line: Color(0xFF60A5FA),
    volume: Color(0x8060A5FA),
    axisText: Color(0xFF9CA3AF),
    crosshairLine: Color(0x80FFFFFF),
    crosshairLabel: Color(0xFFE5E7EB),
    crosshairLabelText: Color(0xFF111827),
    priceTag: Color(0xFFE5E7EB),
    priceTagText: Color(0xFF111827),
  );

  /// A deep navy background with soft teal and coral candles.
  static const midnight = ChartTheme(
    background: Color(0xFF0B1220),
    grid: Color(0x2494A3B8),
    up: Color(0xFF2DD4BF),
    down: Color(0xFFFB7185),
    line: Color(0xFF38BDF8),
    volume: Color(0x6638BDF8),
    axisText: Color(0xFF94A3B8),
    crosshairLine: Color(0x8894A3B8),
    crosshairLabel: Color(0xFF1E293B),
    crosshairLabelText: Color(0xFFE2E8F0),
    priceTag: Color(0xFF38BDF8),
    priceTagText: Color(0xFF0B1220),
  );

  /// Black and white only: rising candles light, falling ones dark. Print
  /// friendly, and a quiet backdrop for coloured overlays.
  static const monochrome = ChartTheme(
    background: Color(0xFFFFFFFF),
    grid: Color(0x14000000),
    up: Color(0xFFFFFFFF),
    down: Color(0xFF111111),
    line: Color(0xFF111111),
    volume: Color(0x55000000),
    axisText: Color(0xFF555555),
    crosshairLine: Color(0x99000000),
    crosshairLabel: Color(0xFF111111),
    crosshairLabelText: Color(0xFFFFFFFF),
    priceTag: Color(0xFF111111),
    priceTagText: Color(0xFFFFFFFF),
  );

  /// Saturated greens, magentas and cyan on near-black.
  static const neon = ChartTheme(
    background: Color(0xFF05060F),
    grid: Color(0x1F7C3AED),
    up: Color(0xFF00FFA3),
    down: Color(0xFFFF2E93),
    line: Color(0xFF00E5FF),
    volume: Color(0x6600E5FF),
    axisText: Color(0xFF8B8FB0),
    crosshairLine: Color(0x99B388FF),
    crosshairLabel: Color(0xFF7C3AED),
    crosshairLabelText: Color(0xFFFFFFFF),
    priceTag: Color(0xFF00E5FF),
    priceTagText: Color(0xFF05060F),
  );

  /// [classic] on a light page, [dark] on a dark one.
  static ChartTheme forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : classic;

  /// Painted behind the whole chart, axes included. Null leaves it
  /// transparent.
  final Color? background;

  /// Grid lines.
  final Color grid;

  /// Rising candles.
  final Color up;

  /// Falling candles.
  final Color down;

  /// The main line series.
  final Color line;

  /// Volume bars.
  final Color volume;

  /// Axis labels.
  final Color axisText;

  /// The crosshair's lines.
  final Color crosshairLine;

  /// Background of the crosshair's value and time badges.
  final Color crosshairLabel;

  /// Text of the crosshair's badges.
  final Color crosshairLabelText;

  /// The latest-price line and its tag on the value axis.
  final Color priceTag;

  /// Text of the latest-price tag.
  final Color priceTagText;

  /// A copy with the given colours replaced.
  ChartTheme copyWith({
    Color? background,
    Color? grid,
    Color? up,
    Color? down,
    Color? line,
    Color? volume,
    Color? axisText,
    Color? crosshairLine,
    Color? crosshairLabel,
    Color? crosshairLabelText,
    Color? priceTag,
    Color? priceTagText,
  }) => ChartTheme(
    background: background ?? this.background,
    grid: grid ?? this.grid,
    up: up ?? this.up,
    down: down ?? this.down,
    line: line ?? this.line,
    volume: volume ?? this.volume,
    axisText: axisText ?? this.axisText,
    crosshairLine: crosshairLine ?? this.crosshairLine,
    crosshairLabel: crosshairLabel ?? this.crosshairLabel,
    crosshairLabelText: crosshairLabelText ?? this.crosshairLabelText,
    priceTag: priceTag ?? this.priceTag,
    priceTagText: priceTagText ?? this.priceTagText,
  );

  /// The axis label style for [style]: the default style, and any style
  /// without a colour, take [axisText].
  TextStyle axisStyle(TextStyle style, TextStyle defaultStyle) {
    if (style == defaultStyle) {
      return style.copyWith(color: axisText);
    }
    return style.color == null ? style.copyWith(color: axisText) : style;
  }

  @override
  List<Object?> get props => [
    background,
    grid,
    up,
    down,
    line,
    volume,
    axisText,
    crosshairLine,
    crosshairLabel,
    crosshairLabelText,
    priceTag,
    priceTagText,
  ];
}
