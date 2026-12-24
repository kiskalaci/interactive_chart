// ColumnBlocks groups slots by the pixel column they fall in, exactly as a
// direct scan does, and reads each column once per zoom.
import "dart:math" as math;

import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/src/painting/column_blocks.dart";

typedef _Range = (int, int);

/// The columns that the slots `[start, end)` are in, by a scan over them all.
List<_Range> _direct({
  required int start,
  required int end,
  required int slotCount,
  required double slotExtent,
}) {
  int column(int slot) => (slot * slotExtent).floor();
  final to = math.min(end, slotCount);
  final columns = <_Range>[];
  for (var i = 0; i < slotCount; i++) {
    final isNew = i == 0 || column(i) != column(i - 1);
    if (isNew) {
      columns.add((i, i + 1));
    } else {
      columns.last = (columns.last.$1, i + 1);
    }
  }
  return [
    for (final c in columns)
      if (c.$2 > start && c.$1 < to) c,
  ];
}

void main() {
  test("has the columns a direct scan has, whole and in order", () {
    final random = math.Random(5);
    // Extents whose products round awkwardly, among others.
    for (final slotExtent in [0.013, 0.05, 0.1, 0.25, 0.3, 1 / 3, 0.7, 0.99]) {
      const slotCount = 5000;
      final blocks = ColumnBlocks<_Range>(
        slotCount: slotCount,
        summarize: (start, end) => (start, end),
      );
      for (var round = 0; round < 20; round++) {
        final start = random.nextInt(slotCount);
        final end = start + 1 + random.nextInt(slotCount);
        expect(
          blocks.over(start: start, end: end, slotExtent: slotExtent),
          _direct(
            start: start,
            end: end,
            slotCount: slotCount,
            slotExtent: slotExtent,
          ),
        );
      }
    }
  });

  test("reads a column once, until the zoom changes", () {
    var read = 0;
    final blocks = ColumnBlocks<int>(
      slotCount: 10000,
      summarize: (start, end) {
        read += end - start;
        return start;
      },
    );
    int readBy({required int start, required int end, double extent = 0.1}) {
      final before = read;
      blocks.over(start: start, end: end, slotExtent: extent);
      return read - before;
    }

    expect(
      readBy(start: 2000, end: 6000),
      inInclusiveRange(4000, 4000 + 2 * 320),
    );
    expect(readBy(start: 2100, end: 5900), 0);
    // Moved on by 1000 slots: only the blocks that come into range.
    expect(readBy(start: 3000, end: 7000), lessThanOrEqualTo(1000 + 320));
    expect(readBy(start: 3000, end: 7000, extent: 0.2), greaterThan(3999));
  });

  test("keeps empty columns, and has none beyond the data", () {
    final blocks = ColumnBlocks<int>(
      slotCount: 100,
      summarize: (start, end) => start == 40 ? null : start,
    );
    final columns = blocks.over(start: 0, end: 1000, slotExtent: 0.1);
    expect(columns, [0, 10, 20, 30, null, 50, 60, 70, 80, 90]);
    expect(blocks.over(start: 100, end: 200, slotExtent: 0.1), isEmpty);
    expect(blocks.over(start: 5, end: 5, slotExtent: 0.1), isEmpty);
  });
}
