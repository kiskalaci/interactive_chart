import "package:flutter/widgets.dart";

/// A label of a crosshair: [text] in a box, for the slot builders of a
/// `CrosshairLayer` to return.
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

  /// A time at the full precision of the datum (R-TIME-16). Daily or coarser
  /// bars, which sit on midnight, show the date; anything with a time of day
  /// also shows it, with seconds only when they are non-zero.
  static String formatTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, "0");
    final date = "${t.year}-${two(t.month)}-${two(t.day)}";
    if (t.hour == 0 && t.minute == 0 && t.second == 0 && t.millisecond == 0) {
      return date;
    }
    final time = "${two(t.hour)}:${two(t.minute)}";
    return t.second == 0 ? "$date $time" : "$date $time:${two(t.second)}";
  }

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
