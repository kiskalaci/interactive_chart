import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";

/// R-AXIS-6/8/9. `null` at the call site means "no value axis" (R-API-3).
class ValueAxisConfig extends Equatable {
  const ValueAxisConfig({
    this.placement = ValueAxisPlacement.right,
    this.formatter,
    this.minWidth,
    this.textStyle,
  });

  /// Which side of the chart the value axis sits on.
  final ValueAxisPlacement placement;

  /// Builds the label text for a tick at the given value. When null, values
  /// are formatted by the theme, or else printed with as many decimals as it
  /// takes to tell adjacent ticks apart.
  final String Function(double value)? formatter;

  /// The least width of the axis. It grows to fit its labels by itself; widen
  /// it for a custom widget on it, which cannot be measured in advance.
  /// Null takes the theme's.
  final double? minWidth;

  /// Style for the tick labels. Null takes the theme's.
  final TextStyle? textStyle;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value, so [formatter] cannot be reset to the default through this.
  // ignore: saropa_lints/require_copy_with_null_handling -- documented on the method
  ValueAxisConfig copyWith({
    ValueAxisPlacement? placement,
    String Function(double value)? formatter,
    TextStyle? textStyle,
    double? minWidth,
  }) => ValueAxisConfig(
    placement: placement ?? this.placement,
    formatter: formatter ?? this.formatter,
    textStyle: textStyle ?? this.textStyle,
    minWidth: minWidth ?? this.minWidth,
  );

  /// Formats [value]. Without a [formatter], [decimals] places are used
  /// (the axis passes enough to tell adjacent ticks apart).
  String format(double value, {int decimals = 2}) =>
      formatter?.call(value) ?? value.toStringAsFixed(decimals);

  @override
  List<Object?> get props => [placement, formatter, textStyle, minWidth];
}
