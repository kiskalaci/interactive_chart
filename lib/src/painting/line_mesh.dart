import "dart:math" as math;
import "dart:typed_data";
import "dart:ui";

/// How many segments go into one mesh. Its vertices are numbered with 16
/// bits, which is what every platform supports.
const _segmentsPerMesh = _maxVertices ~/ _verticesPerSegment;
const _maxVertices = 1 << 16;
const _verticesPerSegment = 8;
const _indicesPerSegment = 18;

/// Strokes the polyline [run] in [color] as triangles.
///
/// For a line with a few points per pixel this looks the same as stroking a
/// path, at a fraction of the cost: a path that long and jagged is outlined
/// and filled on the CPU, which in a browser took most of the frame.
///
/// Every segment is a quad of its own that reaches a little into its
/// neighbours, so turns are closed but neither round nor mitred. That does not
/// show at such a scale, but would in a line zoomed in. As the quads overlap,
/// [color] must be opaque.
void drawLineMesh(
  Canvas canvas,
  List<Offset> run, {
  required Color color,
  required double strokeWidth,
  required double devicePixelRatio,
}) {
  assert(color.a == 1, "overlapping quads would show in a translucent colour");
  for (var from = 0; from < run.length - 1; from += _segmentsPerMesh) {
    final mesh = _meshOf(
      run,
      from: from,
      to: math.min(run.length - 1, from + _segmentsPerMesh),
      color: color,
      strokeWidth: strokeWidth,
      devicePixelRatio: devicePixelRatio,
    );
    // `dst` takes the vertices' colours rather than the paint's.
    canvas.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }
}

/// The segments of [run] that start at the points `[from, to)`.
///
/// Meshes are not antialiased. So each segment has a solid core, and on both
/// sides a rim one physical pixel wide that fades out across the line's edge.
Vertices _meshOf(
  List<Offset> run, {
  required int from,
  required int to,
  required Color color,
  required double strokeWidth,
  required double devicePixelRatio,
}) {
  final positions = Float32List((to - from) * _verticesPerSegment * 2);
  final colors = Int32List((to - from) * _verticesPerSegment);
  final indices = Uint16List((to - from) * _indicesPerSegment);

  final half = strokeWidth / 2;
  final halfPixel = 0.5 / devicePixelRatio;
  final core = math.max<double>(0, half - halfPixel);
  final edge = math.max(2 * halfPixel, half + halfPixel);
  // A line thinner than a physical pixel is all rim, and gets fainter instead
  // of narrower.
  final solid = color
      .withValues(alpha: math.min(1, strokeWidth * devicePixelRatio))
      .toARGB32();
  final clear = color.withValues(alpha: 0).toARGB32();
  // Across the line, from side to side: how far off its middle, and in what
  // colour.
  final across = [(-edge, clear), (-core, solid), (core, solid), (edge, clear)];
  final overlap = half / 2;

  var vertex = 0;
  var index = 0;
  for (var i = from; i < to; i++) {
    final a = run[i];
    final b = run[i + 1];
    final length = (b - a).distance;
    if (length == 0) {
      continue;
    }
    final alongX = (b.dx - a.dx) / length;
    final alongY = (b.dy - a.dy) / length;
    final first = vertex;
    for (final (offset, argb) in across) {
      final sideX = -alongY * offset;
      final sideY = alongX * offset;
      positions[2 * vertex] = a.dx - alongX * overlap + sideX;
      positions[2 * vertex + 1] = a.dy - alongY * overlap + sideY;
      colors[vertex++] = argb;
      positions[2 * vertex] = b.dx + alongX * overlap + sideX;
      positions[2 * vertex + 1] = b.dy + alongY * overlap + sideY;
      colors[vertex++] = argb;
    }
    // Two triangles between each pair of neighbouring edges.
    for (var v = first; v < vertex - 2; v += 2) {
      indices[index++] = v;
      indices[index++] = v + 1;
      indices[index++] = v + 2;
      indices[index++] = v + 1;
      indices[index++] = v + 3;
      indices[index++] = v + 2;
    }
  }
  // What is left of the lists, for segments without length, stays zero:
  // triangles without an area.
  return Vertices.raw(
    VertexMode.triangles,
    positions,
    colors: colors,
    indices: indices,
  );
}
