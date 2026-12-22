import "package:flutter/widgets.dart";

/// Look of the details card `EventLayer` shows when a marker is tapped.
/// For full control use `EventLayer.overlayBuilder` instead.
class EventOverlayConfig {
  const EventOverlayConfig({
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
    this.closeButton,
  });

  /// Fill of the card.
  final Color backgroundColor;

  /// Dimming drawn over the chart behind the card.
  final Color barrierColor;

  /// Whether a tap on the dimmed area outside the card closes the overlay.
  final bool dismissOnBarrierTap;

  /// Corner rounding of the card.
  final BorderRadius borderRadius;

  /// Space between the card's edge and its content.
  final EdgeInsets padding;

  /// The card is as wide as its text needs, up to this.
  final double maxWidth;

  /// Shadow under the card.
  final List<BoxShadow> boxShadow;

  /// Style of the title.
  final TextStyle titleStyle;

  /// Style of the description.
  final TextStyle descriptionStyle;

  /// Content of the close button, e.g. an `Icon`. Null draws a small cross.
  /// It is wrapped in the tappable button, so it needs no gesture handling.
  final Widget? closeButton;
}
