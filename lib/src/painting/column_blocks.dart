import "dart:math" as math;

/// What a series amounts to in each pixel column of its content, for a view
/// zoomed out past a pixel per slot, where many slots share a column.
///
/// Columns are summarized in blocks, each on first use, and kept until the
/// zoom changes. A summary holds values, not positions, so neither a pan nor a
/// new value extent makes it stale: a layer then only turns columns into
/// shapes again, instead of reading every datum behind them. It belongs to one
/// version of the data, so keep it in `ctx.cached`.
///
/// Make [C] a class or a list, not a record: adding a record to a list of a
/// type parameter checks its type at length each time, which in a compiled app
/// took ten times as long as the rest of the work.
class ColumnBlocks<C extends Object> {
  ColumnBlocks({required this.slotCount, required this.summarize});

  final int slotCount;

  /// The summary of a column, which holds the slots `[start, end)`, or null
  /// if there is nothing to draw in it.
  final C? Function(int start, int end) summarize;

  /// Columns in a block.
  static const _blockSize = 32;

  double _slotExtent = 0;
  final _blocks = <int, List<C?>>{};

  /// The summaries of the columns that the slots `[start, end)` are in, from
  /// left to right, at [slotExtent] pixels per slot, which must be below 1.
  List<C?> over({
    required int start,
    required int end,
    required double slotExtent,
  }) {
    assert(slotExtent < 1, "from a pixel per slot on, columns can be empty");
    if (slotExtent != _slotExtent) {
      _slotExtent = slotExtent;
      _blocks.clear();
    }
    final last = math.min(end, slotCount) - 1;
    if (start > last) {
      return const [];
    }
    // Below a pixel per slot no column is empty, so a block has one summary
    // for each of its columns, and a column's place in it is known.
    final firstColumn = _columnOf(start);
    final lastColumn = _columnOf(last);
    final firstBlock = firstColumn ~/ _blockSize;
    final columns = [
      for (var b = firstBlock; b <= lastColumn ~/ _blockSize; b++)
        ..._blocks[b] ??= _read(b),
    ];
    final offset = firstBlock * _blockSize;
    return columns.sublist(firstColumn - offset, lastColumn - offset + 1);
  }

  int _columnOf(int slot) => (slot * _slotExtent).floor();

  List<C?> _read(int block) {
    final columns = <C?>[];
    final endColumn = (block + 1) * _blockSize;
    var slot = _firstSlotOf(block * _blockSize);
    var column = _columnOf(slot);
    while (slot < slotCount && column < endColumn) {
      final start = slot;
      var next = column;
      while (next == column) {
        slot++;
        next = slot < slotCount ? _columnOf(slot) : endColumn;
      }
      columns.add(summarize(start, slot));
      column = next;
    }
    return columns;
  }

  /// The first slot in [column] or beyond.
  int _firstSlotOf(int column) {
    var slot = (column / _slotExtent).floor();
    // The division can be a slot off either way of what [_columnOf] says.
    while (slot > 0 && _columnOf(slot - 1) >= column) {
      slot--;
    }
    while (_columnOf(slot) < column) {
      slot++;
    }
    return slot;
  }
}
