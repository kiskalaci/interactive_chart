import "package:flutter/widgets.dart";

/// Places a child of its own size at [anchor] shifted by [translation] times
/// that size. With [keepInside] it is pulled back into the parent, so it is
/// never clipped at an edge.
class AnchoredLayoutDelegate extends SingleChildLayoutDelegate {
  const AnchoredLayoutDelegate({
    required this.anchor,
    required this.translation,
    this.keepInside = true,
  });

  final Offset anchor;
  final Offset translation;
  final bool keepInside;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final dx = anchor.dx + translation.dx * childSize.width;
    final dy = anchor.dy + translation.dy * childSize.height;
    if (!keepInside) {
      return Offset(dx, dy);
    }
    return Offset(
      dx.clamp(0.0, (size.width - childSize.width).clamp(0.0, double.infinity)),
      dy.clamp(
        0.0,
        (size.height - childSize.height).clamp(0.0, double.infinity),
      ),
    );
  }

  @override
  bool shouldRelayout(AnchoredLayoutDelegate old) =>
      old.anchor != anchor ||
      old.translation != translation ||
      old.keepInside != keepInside;
}

/// Stretches a tag across the value axis and centres it on [centerY], pulled
/// back inside the axis so it is never clipped at the top or bottom.
class ValueTagLayoutDelegate extends SingleChildLayoutDelegate {
  const ValueTagLayoutDelegate({required this.centerY});

  final double centerY;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: constraints.maxWidth,
        maxWidth: constraints.maxWidth,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final maxTop = (size.height - childSize.height).clamp(0.0, double.infinity);
    return Offset(0, (centerY - childSize.height / 2).clamp(0.0, maxTop));
  }

  @override
  bool shouldRelayout(ValueTagLayoutDelegate old) => old.centerY != centerY;
}
