import "dart:math" as math;

import "package:interactive_chart/src/time_axis/tick_candidates.dart";
import "package:interactive_chart/src/time_axis/tick_selection.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

/// Selects a chart's time marks (R-TIME-7) and remembers them, so that each
/// change costs no more than it has to.
///
/// It caches on two levels. The marks are looked up again only when the zoom
/// bucket, the data's times or the projected-slot count changes. What they are
/// selected from, the [TickCandidates], depends on the data and the projected
/// count but not on the zoom, and is refreshed only when one of those changes.
/// Panning and value-axis changes therefore cost nothing, a pure zoom costs at
/// most one selection and no `timeOf` calls, and a bar appended by a live feed
/// maps only that bar and selects only among the last few.
class TimeTickCache<T> {
  // What the current marks were selected for.

  /// The zoom bucket (see [_quantizeSlotExtent]), null when the marks must be
  /// selected again whatever the zoom.
  double? _slotExtentBucket;
  int _projectedCount = -1;

  List<TickMark> _marks = const [];

  /// What the marks are selected from. Owned by this cache and extended in
  /// place when bars are appended; [_syncTimes] keeps it current.
  TickCandidates? _candidates;

  /// The items the real times of [_candidates] were read from, in the same
  /// order. A copy, as the data may be a list that is changed in place.
  List<T> _items = [];

  /// The data and revision last compared with [_items], so that a pan or zoom
  /// does not look at the data again. See [_syncTimes].
  List<T>? _seen;
  int _seenRevision = -1;

  /// The projected-slot count [_candidates] were given.
  int _sourceProjected = -1;

  /// The selections made from [_candidates], by their slot gap
  /// ([tickIndexGap]). Several zoom buckets share a gap, and a pinch passes the
  /// same ones on its way back, so most zoom steps find their marks here. Each
  /// follows appended bars when it is next used. Oldest first, at most
  /// [_maxCachedSelections].
  final _selections = <int, TickSelection>{};

  /// Enough for the gaps of a pinch across usual zooms. Bounded because the
  /// marks of a small gap are a good part of the series.
  static const _maxCachedSelections = 12;

  /// The marks for [data] at [slotExtent], with [projectedSlotCount] slots
  /// past its end. The same list as before when nothing they depend on
  /// changed.
  ///
  /// [timeOf] is passed on every call rather than kept: callers often give the
  /// chart a new closure on each build, which must not count as a change.
  /// [dataRevision] must change when [data] may have been edited in place.
  List<TickMark> marksFor({
    required List<T> data,
    required DateTime Function(T datum) timeOf,
    required double slotExtent,
    required int projectedSlotCount,
    int dataRevision = 0,
  }) {
    if (data.isEmpty) {
      // Select again once there is data, even at the same zoom and length.
      _slotExtentBucket = null;
      return _marks = const [];
    }
    final candidates = _syncTimes(
      data: data,
      timeOf: timeOf,
      revision: dataRevision,
    );
    final bucket = _quantizeSlotExtent(slotExtent);
    // The overscroll region grows and shrinks with the viewport width, so the
    // projected marks must follow (a window made wider needs labels further
    // right). Rounded up to a multiple of 16 so a continuous resize does not
    // rebuild the whole set on every pixel.
    final projectedCount = (projectedSlotCount + 15) ~/ 16 * 16;
    if (bucket == _slotExtentBucket && projectedCount == _projectedCount) {
      return _marks;
    }
    _slotExtentBucket = bucket;
    _projectedCount = projectedCount;

    // New real times drop the projected slots, which followed the old end.
    if (projectedCount != _sourceProjected ||
        candidates.length != data.length + projectedCount) {
      _sourceProjected = projectedCount;
      candidates.setProjected(projectTimes(candidates.real, projectedCount));
    }
    return _marks = _selectionAt(slotExtent, candidates).marks;
  }

  static double _quantizeSlotExtent(double slotExtent) {
    // R-TIME-11: quantise to steps-per-doubling so a sustained pinch doesn't
    // flicker the tick set every frame.
    const stepsPerDoubling = 6.0;
    final log2 = math.log(slotExtent) / math.ln2;
    return (log2 * stepsPerDoubling).round() / stepsPerDoubling;
  }

  TickSelection _selectionAt(double slotExtent, TickCandidates candidates) {
    final indexGap = tickIndexGap(slotExtent);
    final known = _selections[indexGap];
    if (known != null) {
      return known;
    }
    if (_selections.length >= _maxCachedSelections) {
      _selections.remove(_selections.keys.firstOrNull);
    }
    return _selections[indexGap] = TickSelection(
      candidates: candidates,
      indexGap: indexGap,
    );
  }

  /// Brings the real times of [_candidates] up to date with [data], doing as
  /// little as the change allows:
  ///
  /// - the same list at the same revision: nothing;
  /// - the same times (a live price): nothing but the comparison;
  /// - the old series with bars added at its end: only the new bars are mapped
  ///   through [timeOf] and weighed;
  /// - anything else (a prepend, a shorter or different series): every bar is
  ///   mapped and weighed again, and the selections made so far are dropped.
  ///
  /// The marks are selected again unless the times are the same.
  TickCandidates _syncTimes({
    required List<T> data,
    required DateTime Function(T datum) timeOf,
    required int revision,
  }) {
    final candidates = _candidates;
    if (candidates != null &&
        identical(data, _seen) &&
        revision == _seenRevision) {
      return candidates;
    }
    _seen = data;
    _seenRevision = revision;
    if (candidates != null &&
        _startsWithKnownTimes(candidates.real, data: data, timeOf: timeOf)) {
      if (data.length > _items.length) {
        final added = data.sublist(_items.length);
        candidates.appendReal(added.map(timeOf));
        _items.addAll(added);
        _slotExtentBucket = null;
      }
      return candidates;
    }
    _items = List.of(data);
    _selections.clear();
    _slotExtentBucket = null;
    return _candidates = TickCandidates()..appendReal(data.map(timeOf));
  }

  /// Whether [data] starts with the [known] times, those of [_items].
  ///
  /// Reads the time of an item only if it is not the very object it was, which
  /// is what keeps a live price in a long series cheap: usually one item is
  /// replaced. The first and last are always read, as [timeOf] itself may have
  /// changed, to another time zone for example.
  bool _startsWithKnownTimes(
    List<DateTime> known, {
    required List<T> data,
    required DateTime Function(T datum) timeOf,
  }) {
    final last = known.length - 1;
    if (last < 0 || data.length < known.length) {
      return false;
    }
    for (var i = 0; i <= last; i++) {
      final item = data[i];
      if (i > 0 && i < last && identical(item, _items[i])) {
        continue;
      }
      if (timeOf(item) != known[i]) {
        return false;
      }
      _items[i] = item;
    }
    return true;
  }
}
