import "package:flutter/widgets.dart";

/// The label of a crosshair: [text] in a box. `CrosshairLayer` shows one on the
/// value axis and one on the time axis; its slot builders can reuse it.
class CrosshairBadge extends StatelessWidget {
  const CrosshairBadge({
    required this.text,
    this.style = const TextStyle(fontSize: 11, color: Color(0xFFFFFFFF)),
    this.background = const Color(0xFF111111),
    this.borderRadius = BorderRadius.zero,
    this.padding = defaultPadding,
    super.key,
  });

  static const defaultPadding = EdgeInsets.all(4);

  final String text;
  final TextStyle style;
  final Color background;
  final BorderRadius borderRadius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: background, borderRadius: borderRadius),
    child: Padding(
      padding: padding,
      // Hugs the text, and centres it when stretched across an axis.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(text, style: style, maxLines: 1),
      ),
    ),
  );
}
