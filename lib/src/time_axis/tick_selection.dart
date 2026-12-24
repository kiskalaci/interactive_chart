import "dart:collection";
import "dart:math" as math;
import "dart:typed_data";

import "package:interactive_chart/src/time_axis/tick_candidates.dart";
import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

/// The time marks of a series for one zoom: greedy selection by descending
/// weight (R-TIME-7), with marks at least [indexGap] slots apart.
///
/// It covers the whole series (real and projected slots), so panning at a
/// fixed zoom never changes which marks exist.
///
/// POC simplification of R-TIME-8: the gap comes from a configured spacing
/// (see [tickIndexGap]) rather than the surviving labels' actual widths.
///
/// When bars are appended, only the end of the series is selected again, so a
/// new bar costs the same however long the series is. That gives the same
/// marks as selecting from scratch, because a slot can only be decided by
/// heavier slots less than a gap away, and by earlier slots of its own weight.
/// A change at slot `c` therefore reaches the heaviest weight only from `c` on,
/// the next weight from a gap before `c`, the one after that from two gaps
/// before it, and so on: never further left than a gap per weight.
class TickSelection {
  TickSelection({required this.candidates, required this.indexGap});

  final TickCandidates candidates;
  final int indexGap;

  /// Marks that no later bar can change, in slot order. Only ever added to, so
  /// that the lists [marks] returned earlier can share it.
  final _settled = <TickMark>[];

  /// The marks after those.
  List<TickMark> _recent = const [];
  List<TickMark> _marks = const [];

  /// What [_marks] were selected from.
  int _version = -1;
  int _realCount = 0;

  static final _heaviestFirst = [...TickMarkWeight.values]
    ..sort((a, b) => b.compareTo(a));

  /// The marks for the current [candidates], in slot order. A list that was
  /// returned never changes; it is the same one until the candidates change.
  List<TickMark> get marks {
    if (_version == candidates.version) {
      return _marks;
    }
    // The slots from the old end on are new, or were projected.
    final from = math.max(0, _realCount - _heaviestFirst.length * indexGap);
    _settled.addAll(_recent.takeWhile((mark) => mark.index < from));
    _recent = _selectFrom(from);
    _version = candidates.version;
    _realCount = candidates.realCount;
    return _marks = _settled.isEmpty
        ? _recent
        : _JoinedMarks(_settled, _recent);
  }

  /// Selects among the slots from [from] on, next to the [_settled] marks
  /// before it.
  List<TickMark> _selectFrom(int from) {
    final length = candidates.length;
    if (length == 0) {
      return const [];
    }
    // A slot becomes a mark unless one that is already accepted is closer than
    // the gap. Accepted marks are at least that far apart, so each bucket of
    // [indexGap] slots holds at most one, and any mark too close to a slot is
    // in the slot's bucket or a neighbouring one. There is an empty bucket at
    // each end, so that every slot's bucket has two neighbours.
    final gap = indexGap;
    final firstBucket = math.max(0, from - gap) ~/ gap - 1;
    final buckets = Int32List((length - 1) ~/ gap - firstBucket + 2);
    buckets.fillRange(0, buckets.length, -1);
    for (final mark in _settled.reversed) {
      final b = mark.index ~/ gap - firstBucket;
      if (b < 1) {
        break;
      }
      buckets[b] = mark.index;
    }

    // Whether [mark], a bucket's content, keeps a slot of [weight] from being
    // one. A settled mark lighter than the slot does not: selecting from
    // scratch would only get to it after the slot.
    bool blocks(
      int mark, {
      required int slot,
      required TickMarkWeight weight,
    }) =>
        mark >= 0 &&
        (mark - slot).abs() < gap &&
        (mark >= from || candidates.weightAt(mark) >= weight);

    // Heaviest first, and equal weights in slot order, so the earlier slot
    // wins a tie. That keeps which of two equal-weight neighbours gets the
    // label from flipping when data is appended or the zoom changes, and lets
    // the first datum (R-TIME-2) win a tie.
    for (final weight in _heaviestFirst) {
      for (final slots in candidates.slotsOf(weight)) {
        final end = slots.length;
        for (var k = _firstAtOrAfter(slots, from); k < end; k++) {
          final slot = slots[k];
          final b = slot ~/ gap - firstBucket;
          if (!blocks(buckets[b], slot: slot, weight: weight) &&
              !blocks(buckets[b - 1], slot: slot, weight: weight) &&
              !blocks(buckets[b + 1], slot: slot, weight: weight)) {
            buckets[b] = slot;
          }
        }
      }
    }

    // A bucket holds at most one mark and covers the slots after the bucket
    // before it, so reading them in order gives the marks in slot order.
    return [
      for (final slot in buckets)
        if (slot >= from)
          TickMark(
            index: slot,
            time: candidates.timeAt(slot),
            weight: candidates.weightAt(slot),
            projected: slot >= candidates.realCount,
          ),
    ];
  }
}

/// The position of the first of [slots] (in order) that is at least [from], or
/// `slots.length` if none is.
int _firstAtOrAfter(List<int> slots, int from) {
  var lo = 0;
  var hi = slots.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (slots[mid] < from) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// The marks [_settled] had when this was made, followed by [_recent]. Later
/// additions to [_settled] do not show, so sharing it is safe.
class _JoinedMarks extends ListBase<TickMark> {
  _JoinedMarks(this._settled, this._recent) : _settledCount = _settled.length;

  final List<TickMark> _settled;
  final int _settledCount;
  final List<TickMark> _recent;

  @override
  int get length => _settledCount + _recent.length;

  @override
  TickMark operator [](int index) =>
      index < _settledCount ? _settled[index] : _recent[index - _settledCount];

  @override
  set length(int _) => throw UnsupportedError("The marks cannot be changed");

  @override
  void operator []=(int _, TickMark _) =>
      throw UnsupportedError("The marks cannot be changed");
}
