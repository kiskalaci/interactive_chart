import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";
import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";

/// R-AXIS-7/R-TIME-13. `null` at the call site means "no time axis".
class TimeAxisConfig extends Equatable {
  const TimeAxisConfig({
    this.placement = TimeAxisPlacement.bottom,
    this.formatter,
    this.textStyle = defaultTextStyle,
    this.emphasizedTextStyle = defaultEmphasizedTextStyle,
  });

  /// The style of ordinary marks when none is given. A chart with a
  /// `ChartTheme` colours it with the theme's axis text colour, as it does
  /// any style without a colour of its own.
  static const defaultTextStyle = TextStyle(
    fontSize: 11,
    color: Color(0xFF757575),
  );

  /// The style of month and year marks when none is given.
  static const defaultEmphasizedTextStyle = TextStyle(
    fontSize: 11,
    color: Color(0xFF757575),
    fontWeight: FontWeight.w600,
  );

  /// Which edge of the chart the time axis sits on.
  final TimeAxisPlacement placement;

  /// Builds the label text for a mark at [DateTime] `time` with the given
  /// `weight` (the coarsest boundary it crosses, see [TickMarkWeight]). When
  /// null, a default label for that weight is used.
  final String Function(DateTime time, TickMarkWeight weight)? formatter;

  /// Style for ordinary marks, those with a weight below [TickMarkWeight.month].
  final TextStyle textStyle;

  /// Style for marks with a weight of [TickMarkWeight.month] or more (month
  /// and year boundaries).
  /// The heaviest weight on screen is additionally set in bold.
  final TextStyle emphasizedTextStyle;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value, so [formatter] cannot be reset to the default through this.
  TimeAxisConfig copyWith({
    TimeAxisPlacement? placement,
    String Function(DateTime time, TickMarkWeight weight)? formatter,
    TextStyle? textStyle,
    TextStyle? emphasizedTextStyle,
  }) => TimeAxisConfig(
    placement: placement ?? this.placement,
    formatter: formatter ?? this.formatter,
    textStyle: textStyle ?? this.textStyle,
    emphasizedTextStyle: emphasizedTextStyle ?? this.emphasizedTextStyle,
  );

  String format(DateTime t, TickMarkWeight weight) =>
      formatter?.call(t, weight) ?? defaultTimeLabel(t, weight);

  @override
  List<Object?> get props => [
    placement,
    formatter,
    textStyle,
    emphasizedTextStyle,
  ];
}
