import "dart:ui" show lerpDouble;

import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";

/// How the lines of a crosshair are drawn.
enum CrosshairLineStyle { solid, dashed }

/// Look of the crosshair and of its `CrosshairBadge` labels.
class ChartCrosshairTheme extends Equatable {
  const ChartCrosshairTheme({
    this.lineColor = const Color(0x80000000),
    this.lineStyle = CrosshairLineStyle.solid,
    this.lineWidth = 1,
    this.dashLength = 4,
    this.dashGap = 3,
    this.labelTextStyle = const TextStyle(
      fontSize: 11,
      color: Color(0xFFFFFFFF),
    ),
    this.labelColor = const Color(0xFF111111),
    this.labelBorderRadius = BorderRadius.zero,
    this.labelPadding = const EdgeInsets.all(4),
  }) : assert(dashLength > 0, "dashLength must be positive"),
       assert(dashGap >= 0, "dashGap must not be negative");

  /// The dark look.
  const ChartCrosshairTheme.dark()
    : this(
        lineColor: const Color(0x80FFFFFF),
        labelTextStyle: const TextStyle(fontSize: 11, color: Color(0xFF111111)),
        labelColor: const Color(0xFFE0E0E0),
      );

  final Color lineColor;
  final CrosshairLineStyle lineStyle;
  final double lineWidth;

  /// The length of a dash and of the space after it, when dashed.
  final double dashLength;
  final double dashGap;

  /// Text of a label.
  final TextStyle labelTextStyle;

  /// Background of a label.
  final Color labelColor;
  final BorderRadius labelBorderRadius;
  final EdgeInsets labelPadding;

  /// A copy with the given fields replaced.
  ChartCrosshairTheme copyWith({
    Color? lineColor,
    CrosshairLineStyle? lineStyle,
    double? lineWidth,
    double? dashLength,
    double? dashGap,
    TextStyle? labelTextStyle,
    Color? labelColor,
    BorderRadius? labelBorderRadius,
    EdgeInsets? labelPadding,
  }) => ChartCrosshairTheme(
    lineColor: lineColor ?? this.lineColor,
    lineStyle: lineStyle ?? this.lineStyle,
    lineWidth: lineWidth ?? this.lineWidth,
    dashLength: dashLength ?? this.dashLength,
    dashGap: dashGap ?? this.dashGap,
    labelTextStyle: labelTextStyle ?? this.labelTextStyle,
    labelColor: labelColor ?? this.labelColor,
    labelBorderRadius: labelBorderRadius ?? this.labelBorderRadius,
    labelPadding: labelPadding ?? this.labelPadding,
  );

  /// Between this and [other]. The line style switches half way.
  ChartCrosshairTheme lerp(ChartCrosshairTheme other, double t) =>
      ChartCrosshairTheme(
        lineColor: Color.lerp(lineColor, other.lineColor, t) ?? lineColor,
        lineStyle: t < 0.5 ? lineStyle : other.lineStyle,
        lineWidth: lerpDouble(lineWidth, other.lineWidth, t) ?? lineWidth,
        dashLength: lerpDouble(dashLength, other.dashLength, t) ?? dashLength,
        dashGap: lerpDouble(dashGap, other.dashGap, t) ?? dashGap,
        labelTextStyle:
            TextStyle.lerp(labelTextStyle, other.labelTextStyle, t) ??
            labelTextStyle,
        labelColor: Color.lerp(labelColor, other.labelColor, t) ?? labelColor,
        labelBorderRadius:
            BorderRadius.lerp(labelBorderRadius, other.labelBorderRadius, t) ??
            labelBorderRadius,
        labelPadding:
            EdgeInsets.lerp(labelPadding, other.labelPadding, t) ??
            labelPadding,
      );

  @override
  List<Object?> get props => [
    lineColor,
    lineStyle,
    lineWidth,
    dashLength,
    dashGap,
    labelTextStyle,
    labelColor,
    labelBorderRadius,
    labelPadding,
  ];
}

/// Look of the latest-price line and its tag on the value axis.
class ChartPriceTagTheme extends Equatable {
  const ChartPriceTagTheme({
    this.lineColor = const Color(0xFF111111),
    this.lineWidth = 1,
    this.tagColor = const Color(0xFF111111),
    this.textStyle = const TextStyle(fontSize: 11, color: Color(0xFFFFFFFF)),
    this.padding = const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    this.borderRadius = BorderRadius.zero,
    this.precision = 2,
    this.formatter,
  }) : assert(precision >= 0, "precision must not be negative");

  /// The dark look.
  const ChartPriceTagTheme.dark()
    : this(
        lineColor: const Color(0xFFE0E0E0),
        tagColor: const Color(0xFFE0E0E0),
        textStyle: const TextStyle(fontSize: 11, color: Color(0xFF111111)),
      );

  final Color lineColor;
  final double lineWidth;

  /// Background of the tag.
  final Color tagColor;
  final TextStyle textStyle;
  final EdgeInsets padding;
  final BorderRadius borderRadius;

  /// How many digits to show after the decimal separator.
  final int precision;

  /// Builds the text of the tag. Null crops the value to `precision` digits.
  final String Function(double value, int precision)? formatter;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartPriceTagTheme copyWith({
    Color? lineColor,
    double? lineWidth,
    Color? tagColor,
    TextStyle? textStyle,
    EdgeInsets? padding,
    BorderRadius? borderRadius,
    int? precision,
    String Function(double value, int precision)? formatter,
  }) => ChartPriceTagTheme(
    lineColor: lineColor ?? this.lineColor,
    lineWidth: lineWidth ?? this.lineWidth,
    tagColor: tagColor ?? this.tagColor,
    textStyle: textStyle ?? this.textStyle,
    padding: padding ?? this.padding,
    borderRadius: borderRadius ?? this.borderRadius,
    precision: precision ?? this.precision,
    formatter: formatter ?? this.formatter,
  );

  /// Between this and [other]. What cannot be blended switches half way.
  ChartPriceTagTheme lerp(ChartPriceTagTheme other, double t) =>
      ChartPriceTagTheme(
        lineColor: Color.lerp(lineColor, other.lineColor, t) ?? lineColor,
        lineWidth: lerpDouble(lineWidth, other.lineWidth, t) ?? lineWidth,
        tagColor: Color.lerp(tagColor, other.tagColor, t) ?? tagColor,
        textStyle: TextStyle.lerp(textStyle, other.textStyle, t) ?? textStyle,
        padding: EdgeInsets.lerp(padding, other.padding, t) ?? padding,
        borderRadius:
            BorderRadius.lerp(borderRadius, other.borderRadius, t) ??
            borderRadius,
        precision: t < 0.5 ? precision : other.precision,
        formatter: t < 0.5 ? formatter : other.formatter,
      );

  @override
  List<Object?> get props => [
    lineColor,
    lineWidth,
    tagColor,
    textStyle,
    padding,
    borderRadius,
    precision,
    formatter,
  ];
}

/// Look of the `PulsingDot` marker.
class ChartPulsingDotTheme extends Equatable {
  const ChartPulsingDotTheme({
    this.color = const Color(0xFF3B82F6),
    this.dotSize = 8,
    this.pulseSize = 24,
    this.pulseOpacity = 0.5,
    this.duration = const Duration(milliseconds: 1400),
    this.curve = Curves.easeOut,
  });

  /// The dark look.
  const ChartPulsingDotTheme.dark() : this(color: const Color(0xFF60A5FA));

  final Color color;

  /// Diameter of the solid centre dot.
  final double dotSize;

  /// Diameter the ring grows to, and the size of the widget.
  final double pulseSize;

  /// Opacity of the ring as it starts.
  final double pulseOpacity;

  /// How long one pulse takes.
  final Duration duration;
  final Curve curve;

  /// A copy with the given fields replaced.
  ChartPulsingDotTheme copyWith({
    Color? color,
    double? dotSize,
    double? pulseSize,
    double? pulseOpacity,
    Duration? duration,
    Curve? curve,
  }) => ChartPulsingDotTheme(
    color: color ?? this.color,
    dotSize: dotSize ?? this.dotSize,
    pulseSize: pulseSize ?? this.pulseSize,
    pulseOpacity: pulseOpacity ?? this.pulseOpacity,
    duration: duration ?? this.duration,
    curve: curve ?? this.curve,
  );

  /// Between this and [other]. The timing switches half way.
  ChartPulsingDotTheme lerp(ChartPulsingDotTheme other, double t) =>
      ChartPulsingDotTheme(
        color: Color.lerp(color, other.color, t) ?? color,
        dotSize: lerpDouble(dotSize, other.dotSize, t) ?? dotSize,
        pulseSize: lerpDouble(pulseSize, other.pulseSize, t) ?? pulseSize,
        pulseOpacity:
            lerpDouble(pulseOpacity, other.pulseOpacity, t) ?? pulseOpacity,
        duration: t < 0.5 ? duration : other.duration,
        curve: t < 0.5 ? curve : other.curve,
      );

  @override
  List<Object?> get props => [
    color,
    dotSize,
    pulseSize,
    pulseOpacity,
    duration,
    curve,
  ];
}
