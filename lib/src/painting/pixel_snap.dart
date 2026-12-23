import "dart:ui";

/// Rounds [value] (logical pixels) to the nearest physical pixel at
/// [devicePixelRatio].
///
/// Halves round up, with a small tolerance, so a value that sits exactly
/// between two pixels goes the same way each time however it was computed.
/// Shapes that move by whole physical pixels then keep their spacing.
double snapToPixel(double value, double devicePixelRatio) {
  if (devicePixelRatio <= 0 || !value.isFinite) {
    return value;
  }
  return (value * devicePixelRatio + 0.5 + _tieTolerance).floorToDouble() /
      devicePixelRatio;
}

const _tieTolerance = 1e-6;

/// [rect] with its edges on physical pixels, at least one pixel tall unless it
/// has no height. Rectangles that share an edge still do, so columns next to
/// each other leave no seam and do not overlap.
Rect snapRectEdges(Rect rect, double devicePixelRatio) {
  final top = snapToPixel(rect.top, devicePixelRatio);
  return Rect.fromLTRB(
    snapToPixel(rect.left, devicePixelRatio),
    top,
    snapToPixel(rect.right, devicePixelRatio),
    _snappedBottom(rect, top: top, devicePixelRatio: devicePixelRatio),
  );
}

/// [rect] on physical pixels with a width of [widthPx] of them, centred on
/// the same x as every other rectangle with that centre and an equally odd or
/// even width. Its width does not depend on where it is, so the bars of a
/// series all come out equally wide.
Rect snapRectCentred(
  Rect rect, {
  required double devicePixelRatio,
  required int widthPx,
}) {
  final width = widthPx / devicePixelRatio;
  final left = snapToPixel(rect.center.dx - width / 2, devicePixelRatio);
  final top = snapToPixel(rect.top, devicePixelRatio);
  return Rect.fromLTRB(
    left,
    top,
    left + width,
    _snappedBottom(rect, top: top, devicePixelRatio: devicePixelRatio),
  );
}

double _snappedBottom(
  Rect rect, {
  required double top,
  required double devicePixelRatio,
}) {
  final bottom = snapToPixel(rect.bottom, devicePixelRatio);
  return bottom <= top && rect.height > 0 ? top + 1 / devicePixelRatio : bottom;
}
