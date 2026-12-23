import "dart:ui" show lerpDouble;

import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/typedefs/chart_event.dart";

/// Builds the details card of an event. Call `close` to dismiss it.
typedef ChartEventCardBuilder =
    Widget Function(BuildContext context, ChartEvent event, VoidCallback close);

/// Look of event markers and of the details card they open.
class ChartEventTheme extends Equatable {
  const ChartEventTheme({
    this.markerColor = const Color(0xFF3B82F6),
    this.iconColor = const Color(0xFFFFFFFF),
    this.iconSize = 14,
    this.markerPadding = 4,
    this.markerSpacing = 2,
    this.bottomInsetFraction = 0,
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.barrierColor = const Color(0x33000000),
    this.dismissOnBarrierTap = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.padding = const EdgeInsets.all(12),
    this.maxWidth = 280,
    this.boxShadow = const [
      BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4)),
    ],
    this.titleStyle = const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Color(0xFF111111),
      decoration: TextDecoration.none,
    ),
    this.descriptionStyle = const TextStyle(
      fontSize: 12,
      color: Color(0xFF444444),
      decoration: TextDecoration.none,
    ),
    this.titleSpacing = 8,
    this.descriptionSpacing = 6,
    this.closeButtonPadding = const EdgeInsets.all(2),
    this.closeIconSize = 14,
    this.closeIconStrokeWidth = 1.6,
    this.closeIconColor,
    this.closeLabel = "Close",
    this.closeButton,
    this.cardBuilder,
  }) : assert(
         bottomInsetFraction >= 0 && bottomInsetFraction < 1,
         "bottomInsetFraction must be in [0, 1)",
       );

  /// The dark look.
  const ChartEventTheme.dark()
    : this(
        backgroundColor: const Color(0xFF1E1E1E),
        barrierColor: const Color(0x80000000),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
        titleStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFFEEEEEE),
          decoration: TextDecoration.none,
        ),
        descriptionStyle: const TextStyle(
          fontSize: 12,
          color: Color(0xFFBDBDBD),
          decoration: TextDecoration.none,
        ),
      );

  /// Background of a marker whose event has no colour of its own.
  final Color markerColor;

  /// Colour of the glyph in a marker.
  final Color iconColor;

  /// Size of the glyph in a marker.
  final double iconSize;

  /// The space between the glyph and the edge of its marker.
  final double markerPadding;

  /// The space between markers stacked on one day.
  final double markerSpacing;

  /// How far above the bottom of the viewport the lowest marker rests, as a
  /// fraction of its height.
  final double bottomInsetFraction;

  /// Fill of the card.
  final Color backgroundColor;

  /// Dimming drawn over the chart behind the card.
  final Color barrierColor;

  /// Whether a tap outside the card closes it.
  final bool dismissOnBarrierTap;
  final BorderRadius borderRadius;

  /// The space between the card's edge and its content.
  final EdgeInsets padding;

  /// The widest the card gets.
  final double maxWidth;
  final List<BoxShadow> boxShadow;
  final TextStyle titleStyle;
  final TextStyle descriptionStyle;

  /// The space between the title and the close button.
  final double titleSpacing;

  /// The space between the title and the description.
  final double descriptionSpacing;

  /// The space around the close button.
  final EdgeInsets closeButtonPadding;

  /// Size, thickness and colour of the default close cross. A null colour
  /// follows [titleStyle].
  final double closeIconSize;
  final double closeIconStrokeWidth;
  final Color? closeIconColor;

  /// What a screen reader calls the close button.
  final String closeLabel;

  /// Replaces the default close cross.
  final Widget? closeButton;

  /// Replaces the whole default card.
  final ChartEventCardBuilder? cardBuilder;

  /// A copy with the given fields replaced. A null argument keeps the current
  /// value.
  ChartEventTheme copyWith({
    Color? markerColor,
    Color? iconColor,
    double? iconSize,
    double? markerPadding,
    double? markerSpacing,
    double? bottomInsetFraction,
    Color? backgroundColor,
    Color? barrierColor,
    bool? dismissOnBarrierTap,
    BorderRadius? borderRadius,
    EdgeInsets? padding,
    double? maxWidth,
    List<BoxShadow>? boxShadow,
    TextStyle? titleStyle,
    TextStyle? descriptionStyle,
    double? titleSpacing,
    double? descriptionSpacing,
    EdgeInsets? closeButtonPadding,
    double? closeIconSize,
    double? closeIconStrokeWidth,
    Color? closeIconColor,
    String? closeLabel,
    Widget? closeButton,
    ChartEventCardBuilder? cardBuilder,
  }) => ChartEventTheme(
    markerColor: markerColor ?? this.markerColor,
    iconColor: iconColor ?? this.iconColor,
    iconSize: iconSize ?? this.iconSize,
    markerPadding: markerPadding ?? this.markerPadding,
    markerSpacing: markerSpacing ?? this.markerSpacing,
    bottomInsetFraction: bottomInsetFraction ?? this.bottomInsetFraction,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    barrierColor: barrierColor ?? this.barrierColor,
    dismissOnBarrierTap: dismissOnBarrierTap ?? this.dismissOnBarrierTap,
    borderRadius: borderRadius ?? this.borderRadius,
    padding: padding ?? this.padding,
    maxWidth: maxWidth ?? this.maxWidth,
    boxShadow: boxShadow ?? this.boxShadow,
    titleStyle: titleStyle ?? this.titleStyle,
    descriptionStyle: descriptionStyle ?? this.descriptionStyle,
    titleSpacing: titleSpacing ?? this.titleSpacing,
    descriptionSpacing: descriptionSpacing ?? this.descriptionSpacing,
    closeButtonPadding: closeButtonPadding ?? this.closeButtonPadding,
    closeIconSize: closeIconSize ?? this.closeIconSize,
    closeIconStrokeWidth: closeIconStrokeWidth ?? this.closeIconStrokeWidth,
    closeIconColor: closeIconColor ?? this.closeIconColor,
    closeLabel: closeLabel ?? this.closeLabel,
    closeButton: closeButton ?? this.closeButton,
    cardBuilder: cardBuilder ?? this.cardBuilder,
  );

  /// Between this and [other]. What cannot be blended switches half way.
  ChartEventTheme lerp(ChartEventTheme other, double t) {
    double between(double a, double b) => lerpDouble(a, b, t) ?? a;
    Color color(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    final near = t < 0.5 ? this : other;
    return ChartEventTheme(
      markerColor: color(markerColor, other.markerColor),
      iconColor: color(iconColor, other.iconColor),
      iconSize: between(iconSize, other.iconSize),
      markerPadding: between(markerPadding, other.markerPadding),
      markerSpacing: between(markerSpacing, other.markerSpacing),
      bottomInsetFraction: between(
        bottomInsetFraction,
        other.bottomInsetFraction,
      ),
      backgroundColor: color(backgroundColor, other.backgroundColor),
      barrierColor: color(barrierColor, other.barrierColor),
      dismissOnBarrierTap: near.dismissOnBarrierTap,
      borderRadius:
          BorderRadius.lerp(borderRadius, other.borderRadius, t) ??
          borderRadius,
      padding: EdgeInsets.lerp(padding, other.padding, t) ?? padding,
      maxWidth: between(maxWidth, other.maxWidth),
      boxShadow: BoxShadow.lerpList(boxShadow, other.boxShadow, t) ?? boxShadow,
      titleStyle: TextStyle.lerp(titleStyle, other.titleStyle, t) ?? titleStyle,
      descriptionStyle:
          TextStyle.lerp(descriptionStyle, other.descriptionStyle, t) ??
          descriptionStyle,
      titleSpacing: between(titleSpacing, other.titleSpacing),
      descriptionSpacing: between(descriptionSpacing, other.descriptionSpacing),
      closeButtonPadding:
          EdgeInsets.lerp(closeButtonPadding, other.closeButtonPadding, t) ??
          closeButtonPadding,
      closeIconSize: between(closeIconSize, other.closeIconSize),
      closeIconStrokeWidth: between(
        closeIconStrokeWidth,
        other.closeIconStrokeWidth,
      ),
      closeIconColor: Color.lerp(closeIconColor, other.closeIconColor, t),
      closeLabel: near.closeLabel,
      closeButton: near.closeButton,
      cardBuilder: near.cardBuilder,
    );
  }

  @override
  List<Object?> get props => [
    markerColor,
    iconColor,
    iconSize,
    markerPadding,
    markerSpacing,
    bottomInsetFraction,
    backgroundColor,
    barrierColor,
    dismissOnBarrierTap,
    borderRadius,
    padding,
    maxWidth,
    boxShadow,
    titleStyle,
    descriptionStyle,
    titleSpacing,
    descriptionSpacing,
    closeButtonPadding,
    closeIconSize,
    closeIconStrokeWidth,
    closeIconColor,
    closeLabel,
    closeButton,
    cardBuilder,
  ];
}
