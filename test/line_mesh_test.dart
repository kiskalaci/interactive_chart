// In a browser a dense line is drawn as a mesh, which must look like the path
// it replaces.
import "dart:math" as math;
import "dart:typed_data";
import "dart:ui" as ui;

import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/src/painting/shape_painters.dart";

const _size = Size(200, 100);
const _color = Color(0xFF3B82F6);

/// A jagged line with [perPixel] points per pixel, from x 10 to 190.
List<Offset> _jagged({int perPixel = 4}) {
  final random = math.Random(1);
  return [
    for (var i = 0; i <= 180 * perPixel; i++)
      Offset(
        10 + i / perPixel,
        50 + 30 * math.sin(i / perPixel / 15) + random.nextDouble() * 8 - 4,
      ),
  ];
}

/// [run] as painted: the alpha of every physical pixel, row by row.
Future<List<int>> _alphas(
  List<Offset> run, {
  required bool mesh,
  double pixelRatio = 1,
  double strokeWidth = 1.5,
  Color color = _color,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  LinePainter(
    runs: [run],
    color: color,
    strokeWidth: strokeWidth,
    isDense: mesh,
    meshIfDense: mesh,
    devicePixelRatio: pixelRatio,
  ).paint(canvas, _size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (_size.width * pixelRatio).round(),
    (_size.height * pixelRatio).round(),
  );
  final bytes = await image.toByteData() ?? ByteData(0);
  image.dispose();
  picture.dispose();
  return [for (var i = 3; i < bytes.lengthInBytes; i += 4) bytes.getUint8(i)];
}

int _sum(List<int> values) => values.fold(0, (a, b) => a + b);

void main() {
  for (final pixelRatio in [1.0, 2.0, 3.0]) {
    test("looks like the path at $pixelRatio pixels per pixel", () async {
      final run = _jagged();
      final path = await _alphas(run, mesh: false, pixelRatio: pixelRatio);
      final mesh = await _alphas(run, mesh: true, pixelRatio: pixelRatio);

      // As much ink, in the same places.
      expect(_sum(mesh), closeTo(_sum(path), _sum(path) * 0.06));
      var off = 0;
      for (var i = 0; i < path.length; i++) {
        off += (mesh[i] - path[i]).abs();
      }
      expect(off, lessThan(_sum(path) * 0.12));
    });
  }

  test("a flat line is as thick as it should be", () async {
    for (final y in [50.0, 50.25, 50.5]) {
      final run = [Offset(10, y), Offset(100, y), Offset(190, y)];
      for (final strokeWidth in [0.25, 1.0, 1.5, 4.0]) {
        final ink = strokeWidth * 180 * 255;
        expect(
          _sum(await _alphas(run, mesh: true, strokeWidth: strokeWidth)),
          closeTo(ink, ink * 0.06),
          reason: "stroke width $strokeWidth at $y",
        );
      }
    }
  });

  test("a line of more segments than fit a mesh is drawn to its end", () async {
    // 18,000 segments: three meshes.
    final run = _jagged(perPixel: 100);
    final mesh = await _alphas(run, mesh: true);
    final width = _size.width.round();
    for (var x = 11; x < 189; x++) {
      expect(
        [for (var i = x; i < mesh.length; i += width) mesh[i]].reduce(math.max),
        255,
        reason: "column $x",
      );
    }
  });

  test("a translucent line has the same opacity all along", () async {
    final alphas = await _alphas(
      _jagged(),
      mesh: true,
      color: _color.withValues(alpha: 0.5),
    );
    expect(alphas.reduce(math.max), closeTo(128, 1));
  });

  test("points in the same place draw nothing", () async {
    const point = Offset(50, 50);
    for (final run in const [
      <Offset>[],
      [point],
      [point, point],
    ]) {
      expect(_sum(await _alphas(run, mesh: true)), 0);
    }
  });

  test("a line is painted again when anything about it changes", () {
    final runs = [_jagged()];
    LinePainter painter({
      List<List<Offset>>? otherRuns,
      Color color = _color,
      double strokeWidth = 1.5,
      bool isDense = false,
      double devicePixelRatio = 1,
      bool meshIfDense = false,
    }) => LinePainter(
      runs: otherRuns ?? runs,
      color: color,
      strokeWidth: strokeWidth,
      isDense: isDense,
      devicePixelRatio: devicePixelRatio,
      meshIfDense: meshIfDense,
    );

    expect(painter().shouldRepaint(painter()), isFalse);
    for (final (what, changed) in [
      ("runs", painter(otherRuns: [_jagged()])),
      ("color", painter(color: const Color(0xFFEF4444))),
      ("strokeWidth", painter(strokeWidth: 2)),
      ("isDense", painter(isDense: true)),
      ("devicePixelRatio", painter(devicePixelRatio: 2)),
      ("meshIfDense", painter(meshIfDense: true)),
    ]) {
      expect(changed.shouldRepaint(painter()), isTrue, reason: what);
    }
  });
}
