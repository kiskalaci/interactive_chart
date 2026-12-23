import "dart:ui" show lerpDouble;

import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/painting/up_down_color.dart";

/// The values of what a candle or OHLC bar stands for, for a colour resolver.
typedef OhlcValues = ({double open, double high, double low, double close});

/// Picks a colour from the values of a candle or OHLC bar.
typedef OhlcColorResolver = Color Function(OhlcValues values);

const _darkUp = Color(0xFF4ADE80);
const _darkDown = Color(0xFFF87171);
const _darkAccent = Color(0xFF60A5FA);

/// Look of the grid lines.
class ChartGridTheme extends Equatable {
  const ChartGridTheme({
    this.color = const Color(0x1F000000),
    this.lineWidth = 1,
  });

  /// The dark look.
  const ChartGridTheme.dark() : this(color: const Color(0x1FFFFFFF));

  final Color color;
  final double lineWidth;

  /// A copy with the given fields replaced.
  ChartGridTheme copyWith({Color? color, double? lineWidth}) => ChartGridTheme(
    color: color ?? this.color,
    lineWidth: lineWidth ?? this.lineWidth,
  );

  /// Between this and [other].
  ChartGridTheme lerp(ChartGridTheme other, double t) => ChartGridTheme(
    color: Color.lerp(color, other.color, t) ?? color,
    lineWidth: lerpDouble(lineWidth, other.lineWidth, t) ?? lineWidth,
  );

  @override
  List<Object?> get props => [color, lineWidth];
}

/// Look of candles.
class ChartCandleTheme extends Equatable {
  const ChartCandleTheme({
    this.upColor = defaultUpColor,
    this.downColor = defaultDownColor,
    this.stemColor = defaultStemColor,
    this.colorResolver,
    this.stemColorResolver,
    this.bodyWidthRatio = 0.7,
    this.minBodyWidth = 1,
    this.wickWidth = 1,
  });

  /// The dark look.
  const ChartCandleTheme.dark() : this(upColor: _darkUp, downColor: _darkDown);

  /// Body colour of a candle that closed at or above its open.
  final Color upColor;

  /// Body colour of a candle that closed below its open.
  final Color downColor;

  /// Colour of the wicks.
  final Color stemColor;

  /// Picks the body colour in place of [upColor] and [downColor].
  final OhlcColorResolver? colorResolver;

  /// Picks the wick colour in place of [stemColor].
  final OhlcColorResolver? stemColorResolver;

  /// How wide a body is, as a fraction of its slot.
  final double bodyWidthRatio;

  /// The least width of a body.
  final double minBodyWidth;

  /// How wide a wick is.
  final double wickWidth;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartCandleTheme copyWith({
    Color? upColor,
    Color? downColor,
    Color? stemColor,
    OhlcColorResolver? colorResolver,
    OhlcColorResolver? stemColorResolver,
    double? bodyWidthRatio,
    double? minBodyWidth,
    double? wickWidth,
  }) => ChartCandleTheme(
    upColor: upColor ?? this.upColor,
    downColor: downColor ?? this.downColor,
    stemColor: stemColor ?? this.stemColor,
    colorResolver: colorResolver ?? this.colorResolver,
    stemColorResolver: stemColorResolver ?? this.stemColorResolver,
    bodyWidthRatio: bodyWidthRatio ?? this.bodyWidthRatio,
    minBodyWidth: minBodyWidth ?? this.minBodyWidth,
    wickWidth: wickWidth ?? this.wickWidth,
  );

  /// Between this and [other]. Resolvers switch half way.
  ChartCandleTheme lerp(ChartCandleTheme other, double t) => ChartCandleTheme(
    upColor: Color.lerp(upColor, other.upColor, t) ?? upColor,
    downColor: Color.lerp(downColor, other.downColor, t) ?? downColor,
    stemColor: Color.lerp(stemColor, other.stemColor, t) ?? stemColor,
    colorResolver: t < 0.5 ? colorResolver : other.colorResolver,
    stemColorResolver: t < 0.5 ? stemColorResolver : other.stemColorResolver,
    bodyWidthRatio:
        lerpDouble(bodyWidthRatio, other.bodyWidthRatio, t) ?? bodyWidthRatio,
    minBodyWidth:
        lerpDouble(minBodyWidth, other.minBodyWidth, t) ?? minBodyWidth,
    wickWidth: lerpDouble(wickWidth, other.wickWidth, t) ?? wickWidth,
  );

  @override
  List<Object?> get props => [
    upColor,
    downColor,
    stemColor,
    colorResolver,
    stemColorResolver,
    bodyWidthRatio,
    minBodyWidth,
    wickWidth,
  ];
}

/// Look of OHLC bars.
class ChartOhlcTheme extends Equatable {
  const ChartOhlcTheme({
    this.color = defaultStemColor,
    this.colorResolver,
    this.barWidthRatio = 0.7,
    this.lineWidth = 1,
  });

  /// The dark look, which is the same: grey reads on both.
  const ChartOhlcTheme.dark() : this();

  /// Colour of a bar, its stem and ticks.
  final Color color;

  /// Picks the colour of a bar in place of [color].
  final OhlcColorResolver? colorResolver;

  /// How wide a bar is, tick end to tick end, as a fraction of its slot.
  final double barWidthRatio;

  /// How thick the stem and ticks are.
  final double lineWidth;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartOhlcTheme copyWith({
    Color? color,
    OhlcColorResolver? colorResolver,
    double? barWidthRatio,
    double? lineWidth,
  }) => ChartOhlcTheme(
    color: color ?? this.color,
    colorResolver: colorResolver ?? this.colorResolver,
    barWidthRatio: barWidthRatio ?? this.barWidthRatio,
    lineWidth: lineWidth ?? this.lineWidth,
  );

  /// Between this and [other]. Resolvers switch half way.
  ChartOhlcTheme lerp(ChartOhlcTheme other, double t) => ChartOhlcTheme(
    color: Color.lerp(color, other.color, t) ?? color,
    colorResolver: t < 0.5 ? colorResolver : other.colorResolver,
    barWidthRatio:
        lerpDouble(barWidthRatio, other.barWidthRatio, t) ?? barWidthRatio,
    lineWidth: lerpDouble(lineWidth, other.lineWidth, t) ?? lineWidth,
  );

  @override
  List<Object?> get props => [color, colorResolver, barWidthRatio, lineWidth];
}

/// Look of line series.
class ChartLineTheme extends Equatable {
  const ChartLineTheme({
    this.color = const Color(0xFF3B82F6),
    this.strokeWidth = 1.5,
    this.fillTopOpacity = 0.4,
    this.fillBottomOpacity = 0,
    this.pointHitSize = 12,
  });

  /// The dark look.
  const ChartLineTheme.dark() : this(color: _darkAccent);

  final Color color;
  final double strokeWidth;

  /// Opacity of the fill at the highest point in view.
  final double fillTopOpacity;

  /// Opacity of the fill at its bottom edge.
  final double fillBottomOpacity;

  /// Side of the square around each point that taps and hovers answer to.
  final double pointHitSize;

  /// A copy with the given fields replaced.
  ChartLineTheme copyWith({
    Color? color,
    double? strokeWidth,
    double? fillTopOpacity,
    double? fillBottomOpacity,
    double? pointHitSize,
  }) => ChartLineTheme(
    color: color ?? this.color,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    fillTopOpacity: fillTopOpacity ?? this.fillTopOpacity,
    fillBottomOpacity: fillBottomOpacity ?? this.fillBottomOpacity,
    pointHitSize: pointHitSize ?? this.pointHitSize,
  );

  /// Between this and [other].
  ChartLineTheme lerp(ChartLineTheme other, double t) => ChartLineTheme(
    color: Color.lerp(color, other.color, t) ?? color,
    strokeWidth: lerpDouble(strokeWidth, other.strokeWidth, t) ?? strokeWidth,
    fillTopOpacity:
        lerpDouble(fillTopOpacity, other.fillTopOpacity, t) ?? fillTopOpacity,
    fillBottomOpacity:
        lerpDouble(fillBottomOpacity, other.fillBottomOpacity, t) ??
        fillBottomOpacity,
    pointHitSize:
        lerpDouble(pointHitSize, other.pointHitSize, t) ?? pointHitSize,
  );

  @override
  List<Object?> get props => [
    color,
    strokeWidth,
    fillTopOpacity,
    fillBottomOpacity,
    pointHitSize,
  ];
}

/// Look of the histogram strip.
class ChartHistogramTheme extends Equatable {
  const ChartHistogramTheme({
    this.color = const Color(0x803B82F6),
    this.upColor = const Color(0x6622C55E),
    this.downColor = const Color(0x66EF4444),
    this.colorResolver,
    this.heightFraction = 0.22,
    this.barWidthRatio = 0.7,
    this.minBarWidth = 1,
    this.showStripe = true,
    this.stripeOpacity = 0.3,
    this.stripeWidth = 1,
  });

  /// The dark look.
  const ChartHistogramTheme.dark()
    : this(
        color: const Color(0x8060A5FA),
        upColor: const Color(0x664ADE80),
        downColor: const Color(0x66F87171),
      );

  /// Colour of the bars and of the stripe.
  final Color color;

  /// Colour of a bar whose datum went up, for a layer that is given `isUp`.
  final Color upColor;

  /// Colour of a bar whose datum went down, for a layer that is given `isUp`.
  final Color downColor;

  /// Picks the colour of a bar from its value in place of [color].
  final Color Function(double value)? colorResolver;

  /// How tall the strip is, as a fraction of the viewport's height.
  final double heightFraction;

  /// How wide a bar is, as a fraction of its slot.
  final double barWidthRatio;

  /// The least width of a bar.
  final double minBarWidth;

  /// Whether a line is drawn along the top of the strip.
  final bool showStripe;

  /// Opacity of that line.
  final double stripeOpacity;

  /// Thickness of that line.
  final double stripeWidth;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartHistogramTheme copyWith({
    Color? color,
    Color? upColor,
    Color? downColor,
    Color Function(double value)? colorResolver,
    double? heightFraction,
    double? barWidthRatio,
    double? minBarWidth,
    bool? showStripe,
    double? stripeOpacity,
    double? stripeWidth,
  }) => ChartHistogramTheme(
    color: color ?? this.color,
    upColor: upColor ?? this.upColor,
    downColor: downColor ?? this.downColor,
    colorResolver: colorResolver ?? this.colorResolver,
    heightFraction: heightFraction ?? this.heightFraction,
    barWidthRatio: barWidthRatio ?? this.barWidthRatio,
    minBarWidth: minBarWidth ?? this.minBarWidth,
    showStripe: showStripe ?? this.showStripe,
    stripeOpacity: stripeOpacity ?? this.stripeOpacity,
    stripeWidth: stripeWidth ?? this.stripeWidth,
  );

  /// Between this and [other]. What cannot be blended switches half way.
  ChartHistogramTheme lerp(
    ChartHistogramTheme other,
    double t,
  ) => ChartHistogramTheme(
    color: Color.lerp(color, other.color, t) ?? color,
    upColor: Color.lerp(upColor, other.upColor, t) ?? upColor,
    downColor: Color.lerp(downColor, other.downColor, t) ?? downColor,
    colorResolver: t < 0.5 ? colorResolver : other.colorResolver,
    heightFraction:
        lerpDouble(heightFraction, other.heightFraction, t) ?? heightFraction,
    barWidthRatio:
        lerpDouble(barWidthRatio, other.barWidthRatio, t) ?? barWidthRatio,
    minBarWidth: lerpDouble(minBarWidth, other.minBarWidth, t) ?? minBarWidth,
    showStripe: t < 0.5 ? showStripe : other.showStripe,
    stripeOpacity:
        lerpDouble(stripeOpacity, other.stripeOpacity, t) ?? stripeOpacity,
    stripeWidth: lerpDouble(stripeWidth, other.stripeWidth, t) ?? stripeWidth,
  );

  @override
  List<Object?> get props => [
    color,
    upColor,
    downColor,
    colorResolver,
    heightFraction,
    barWidthRatio,
    minBarWidth,
    showStripe,
    stripeOpacity,
    stripeWidth,
  ];
}
