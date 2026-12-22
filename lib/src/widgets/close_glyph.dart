import "package:flutter/widgets.dart";

/// A small cross drawn with paths, so the card needs no icon font.
class CloseGlyph extends StatelessWidget {
  const CloseGlyph({required this.color, super.key});

  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(14),
    painter: _CloseGlyphPainter(color ?? const Color(0xFF111111)),
  );
}

class _CloseGlyphPainter extends CustomPainter {
  const _CloseGlyphPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, size.height), stroke)
      ..drawLine(Offset(size.width, 0), Offset(0, size.height), stroke);
  }

  @override
  bool shouldRepaint(_CloseGlyphPainter old) => old.color != color;
}
