import "package:flutter/widgets.dart";

/// A line of text that is always as wide as [widest], so that a number in it
/// can change without moving or wrapping what is around it. A longer text
/// still shows, but runs out of its place.
class SteadyText extends StatelessWidget {
  const SteadyText(this.text, {required this.widest, this.style, super.key});

  final String text;
  final String widest;
  final TextStyle? style;

  Text _line(String text) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.visible,
    style: (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Visibility(
        visible: false,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: _line(widest),
      ),
      Positioned(left: 0, top: 0, child: _line(text)),
    ],
  );
}
