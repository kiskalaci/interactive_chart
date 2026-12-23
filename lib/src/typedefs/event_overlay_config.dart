import "package:flutter/widgets.dart";

/// Look of the details card `EventLayer` shows when a marker is tapped.
/// What is null is taken from the theme's `event`.
/// For full control use `EventLayer.overlayBuilder` instead.
class EventOverlayConfig {
  const EventOverlayConfig({
    this.backgroundColor,
    this.barrierColor,
    this.dismissOnBarrierTap,
    this.borderRadius,
    this.padding,
    this.maxWidth,
    this.boxShadow,
    this.titleStyle,
    this.descriptionStyle,
    this.closeButton,
  });

  /// Fill of the card.
  final Color? backgroundColor;

  /// Dimming drawn over the chart behind the card.
  final Color? barrierColor;

  /// Whether a tap on the dimmed area outside the card closes the overlay.
  final bool? dismissOnBarrierTap;

  /// Corner rounding of the card.
  final BorderRadius? borderRadius;

  /// Space between the card's edge and its content.
  final EdgeInsets? padding;

  /// The card is as wide as its text needs, up to this.
  final double? maxWidth;

  /// Shadow under the card.
  final List<BoxShadow>? boxShadow;

  /// Style of the title.
  final TextStyle? titleStyle;

  /// Style of the description.
  final TextStyle? descriptionStyle;

  /// Content of the close button, e.g. an `Icon`. Null takes the theme's, or draws a small cross.
  /// It is wrapped in the tappable button, so it needs no gesture handling.
  final Widget? closeButton;
}
