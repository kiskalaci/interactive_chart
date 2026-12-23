import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

/// Selects a chart's time marks (R-TIME-7) and remembers them, so that each
/// change costs no more than it has to.
///
/// It caches on two levels. The marks are selected again only when the zoom
/// bucket, the data length or the projected-slot count changes. What they are
/// selected from, the "time-tick source", depends on the data and the
/// projected count but not on the zoom, and is refreshed only when one of
/// those changes. Panning and value-axis changes therefore cost nothing, a
/// pure zoom costs one selection pass and no `timeOf` calls, and a bar
/// appended by a live feed maps only that bar.
class TimeTickCache<T> {
  // What the current marks were selected for.

  /// The zoom bucket (see [_quantizeSlotExtent]), null when the marks must be
  /// selected again whatever the zoom.
  double? _slotExtentBucket;
  int _slotCount = -1;
  int _projectedCount = -1;

  List<TickMark> _marks = const [];

  // The time-tick source. [_refreshSource] keeps it current, and reuses as
  // much of it as the new data allows.

  /// `timeOf` of every datum, in order. Owned by this cache and extended in
  /// place when bars are appended, so it is never shared with the caller.
  List<DateTime>? _real;

  /// The weight of every slot of [_real], kept in step with it.
  List<TickMarkWeight> _realWeights = [];

  /// [_real] followed by the projected times (R-TIME-9/24): everything a mark
  /// can sit on. A new list on every refresh, because the projected part
  /// changes with the last real time.
  List<DateTime> _times = const [];

  /// The weights of all of [_times], grouped for selection.
  TickCandidates? _candidates;

  /// How many of [_times] are real data, as opposed to projected.
  int _realCount = 0;

  /// The data list the source was built from. An identical list of the same
  /// length is taken to hold the same times; see [_refreshSource].
  List<T>? _source;

  /// The projected-slot count the source was built with.
  int _sourceProjected = -1;

  /// The marks already selected from the current source, by the slot gap they
  /// were selected for ([tickIndexGap]). Several zoom buckets share a gap, and
  /// a pinch passes the same ones on its way back, so most zoom steps find
  /// their marks here. Oldest first, at most [_maxCachedSelections].
  final _marksByGap = <int, List<TickMark>>{};

  /// Enough for the gaps of a pinch across usual zooms. Bounded because the
  /// marks of a small gap are a good part of the series.
  static const _maxCachedSelections = 12;

  /// The marks for [data] at [slotExtent], with [projectedSlotCount] slots
  /// past its end. The same list as before when nothing they depend on
  /// changed.
  ///
  /// [timeOf] is passed on every call rather than kept: callers often give the
  /// chart a new closure on each build, which must not count as a change.
  List<TickMark> marksFor({
    required List<T> data,
    required DateTime Function(T datum) timeOf,
    required double slotExtent,
    required int projectedSlotCount,
  }) {
    if (data.isEmpty) {
      // Select again once there is data, even at the same zoom and length.
      _slotExtentBucket = null;
      return _marks = const [];
    }
    final bucket = _quantizeSlotExtent(slotExtent);
    // The overscroll region grows and shrinks with the viewport width, so the
    // projected marks must follow (a window made wider needs labels further
    // right). Rounded up to a multiple of 16 so a continuous resize does not
    // rebuild the whole set on every pixel.
    final projectedCount = (projectedSlotCount + 15) ~/ 16 * 16;
    if (bucket == _slotExtentBucket &&
        data.length == _slotCount &&
        projectedCount == _projectedCount) {
      return _marks;
    }
    _slotExtentBucket = bucket;
    _slotCount = data.length;
    _projectedCount = projectedCount;

    if (!identical(_source, data) ||
        _realCount != data.length ||
        _sourceProjected != projectedCount) {
      _refreshSource(
        data: data,
        timeOf: timeOf,
        projectedCount: projectedCount,
      );
    }
    return _marks = _marksAt(slotExtent);
  }

  static double _quantizeSlotExtent(double slotExtent) {
    // R-TIME-11: quantise to steps-per-doubling so a sustained pinch doesn't
    // flicker the tick set every frame.
    const stepsPerDoubling = 6.0;
    final log2 = math.log(slotExtent) / math.ln2;
    return (log2 * stepsPerDoubling).round() / stepsPerDoubling;
  }

  /// The marks for [slotExtent], selected from the current source unless they
  /// already were for its slot gap.
  List<TickMark> _marksAt(double slotExtent) {
    final gap = tickIndexGap(slotExtent);
    final known = _marksByGap[gap];
    if (known != null) {
      return known;
    }
    if (_marksByGap.length >= _maxCachedSelections) {
      _marksByGap.remove(_marksByGap.keys.firstOrNull);
    }
    final marks = buildTickMarks(
      times: _times,
      realCount: _realCount,
      slotExtent: slotExtent,
      candidates: _candidates,
    );
    _marksByGap[gap] = marks;
    return marks;
  }

  /// Brings the time-tick source ([_times] and [_candidates]) up to date with
  /// [data] and [projectedCount], doing as little as the change allows:
  ///
  /// - the same list of the same length (only the projected count changed):
  ///   the real times and weights are reused as they are;
  /// - the old series with bars added at its end: only the new bars are
  ///   mapped through [timeOf] and weighed;
  /// - a new list with the same times (a live price, delivered as a new list):
  ///   every bar is mapped to find that out, and nothing else is done;
  /// - anything else (a prepend, a shorter or different series): every bar is
  ///   mapped and weighed again.
  ///
  /// Otherwise the projected times, their weights and the candidate grouping
  /// are recomputed, since they depend on the end of the series, and the
  /// marks selected so far are dropped.
  ///
  /// "Same series" and "appended" are judged without scanning the data. A list
  /// is the same series when it is the very same instance and length. It is
  /// an append when its first bar and the last bar already known have the
  /// times they had, and it is longer. An edit that changes neither of those
  /// two times, inside a list that stays the same instance or that grows,
  /// goes unnoticed; a caller that rewrites times in the middle of a series
  /// should pass a series of a different length or start.
  void _refreshSource({
    required List<T> data,
    required DateTime Function(T datum) timeOf,
    required int projectedCount,
  }) {
    final known = _real;
    final sameSeries =
        known != null &&
        identical(_source, data) &&
        known.length == data.length;
    // Appended: the same first and last-known bars, and more after them.
    final appended =
        known != null &&
        known.isNotEmpty &&
        data.length > known.length &&
        timeOf(data.first) == known.first &&
        timeOf(data[known.length - 1]) == known.last;
    final List<DateTime> real;
    if (appended) {
      real = known;
      for (var i = known.length; i < data.length; i++) {
        known.add(timeOf(data[i]));
      }
    } else if (sameSeries) {
      real = known;
    } else {
      real = [for (final d in data) timeOf(d)];
      if (projectedCount == _sourceProjected && listEquals(real, known)) {
        _source = data;
        return;
      }
      _real = real;
      _realWeights = [];
    }
    final realWeights = _realWeights
      ..addAll(tickWeightsFrom(times: real, start: _realWeights.length));

    final times = [...real, ...projectTimes(real, projectedCount)];
    final weights = [
      ...realWeights,
      ...tickWeightsFrom(times: times, start: realWeights.length),
    ];
    _times = times;
    _candidates = TickCandidates.fromWeights(weights);
    _realCount = real.length;
    _source = data;
    _sourceProjected = projectedCount;
    _marksByGap.clear();
  }
}
