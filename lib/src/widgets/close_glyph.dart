import "package:flutter/widgets.dart";

/// A small cross drawn with paths, so the card needs no icon font.
class CloseGlyph extends StatelessWidget {
  const CloseGlyph({
    required this.color,
    required this.size,
    required this.strokeWidth,
    super.key,
  });

  final Color color;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _CloseGlyphPainter(color, strokeWidth),
  );
}

class _CloseGlyphPainter extends CustomPainter {
  const _CloseGlyphPainter(this.color, this.strokeWidth);

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, size.height), stroke)
      ..drawLine(Offset(size.width, 0), Offset(0, size.height), stroke);
  }

  @override
  bool shouldRepaint(_CloseGlyphPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}
