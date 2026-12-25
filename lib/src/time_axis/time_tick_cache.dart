import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:interactive_chart/src/time_axis/tick_candidates.dart";
import "package:interactive_chart/src/time_axis/tick_selection.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

/// Selects a chart's time marks (R-TIME-7) and remembers them, so that each
/// change costs no more than it has to.
///
/// It caches on two levels. The marks are looked up again only when the zoom
/// bucket, the data length, the first or last time or the projected-slot count
/// changes. What they are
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
  int _slotCount = -1;
  int _projectedCount = -1;

  List<TickMark> _marks = const [];

  /// What the marks are selected from. Owned by this cache and extended in
  /// place when bars are appended; [_refreshCandidates] keeps it current.
  TickCandidates? _candidates;

  /// The data list [_candidates] hold. An identical list of the same length is
  /// taken to hold the same times; see [_refreshCandidates].
  List<T>? _source;

  /// The data and revision last compared with [_candidates], so that a pan or
  /// zoom does not look at the data's times again. See [_noticeOtherTimes].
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
    _noticeOtherTimes(data: data, timeOf: timeOf, revision: dataRevision);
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

    return _marks = _selectionAt(
      slotExtent,
      _refreshCandidates(
        data: data,
        timeOf: timeOf,
        projectedCount: projectedCount,
      ),
    ).marks;
  }

  /// Makes the marks be selected again if [data] is as long as the series they
  /// are of but starts or ends at another time: another symbol or interval, or
  /// a window that moved on. Looks at those two times only, and only when the
  /// data may have changed, as a live price does this on every update.
  void _noticeOtherTimes({
    required List<T> data,
    required DateTime Function(T datum) timeOf,
    required int revision,
  }) {
    if (identical(data, _seen) && revision == _seenRevision) {
      return;
    }
    _seen = data;
    _seenRevision = revision;
    final known = _candidates?.real;
    if (known == null || known.length != data.length) {
      return; // a change in length is noticed anyway
    }
    // non-empty: the caller returns early without data, and known is as long
    if (timeOf(data.first) != known.first || timeOf(data.last) != known.last) {
      _slotExtentBucket = null;
      _source = null;
    }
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

  /// Brings [_candidates] up to date with [data] and [projectedCount], doing
  /// as little as the change allows:
  ///
  /// - the same list of the same length and projected count: nothing;
  /// - the same list of the same length: only the projected times are replaced;
  /// - the old series with bars added at its end: only the new bars are mapped
  ///   through [timeOf] and weighed, and the projected times replaced;
  /// - a new list with the same times (a live price, delivered as a new list):
  ///   every bar is mapped to find that out, and nothing else is done;
  /// - anything else (a prepend, a shorter or different series): every bar is
  ///   mapped and weighed again, and the selections made so far are dropped.
  ///
  /// "Same series" and "appended" are judged without scanning the data. A list
  /// is the same series when it is the very same instance and length, with the
  /// same first and last time ([_noticeOtherTimes]). It is
  /// an append when its first bar and the last bar already known have the
  /// times they had, and it is longer. An edit that changes neither of those
  /// two times, inside a list that stays the same instance or that grows,
  /// goes unnoticed; a caller that rewrites times in the middle of a series
  /// should pass a series of a different length or start.
  TickCandidates _refreshCandidates({
    required List<T> data,
    required DateTime Function(T datum) timeOf,
    required int projectedCount,
  }) {
    var candidates = _candidates;
    final sameProjected = projectedCount == _sourceProjected;
    if (candidates == null ||
        !_extendToMatch(candidates, data: data, timeOf: timeOf)) {
      final real = [for (final d in data) timeOf(d)];
      if (candidates == null || !listEquals(real, candidates.real)) {
        candidates = TickCandidates()..appendReal(real);
        _candidates = candidates;
        _selections.clear();
      }
    }
    _source = data;
    _sourceProjected = projectedCount;
    // Appending drops the projected slots, which followed the old end.
    if (!sameProjected || candidates.length != data.length + projectedCount) {
      candidates.setProjected(projectTimes(candidates.real, projectedCount));
    }
    return candidates;
  }

  /// Makes [candidates] hold the times of [data] if they hold the start of the
  /// same series, by adding the bars that are new. False if they do not, or if
  /// it takes a look at every bar to tell.
  bool _extendToMatch(
    TickCandidates candidates, {
    required List<T> data,
    required DateTime Function(T datum) timeOf,
  }) {
    final known = candidates.real;
    if (data.length == known.length) {
      return identical(_source, data);
    }
    // Appended: the same first and last-known bars, and more after them.
    final appended =
        known.isNotEmpty &&
        data.length > known.length &&
        timeOf(data.first) == known.first &&
        timeOf(data[known.length - 1]) == known.last;
    if (appended) {
      candidates.appendReal([
        for (var i = known.length; i < data.length; i++) timeOf(data[i]),
      ]);
    }
    return appended;
  }
}
