import "dart:math" as math;

import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

/// The times of a series' slots, including the projected ones past its end.
///
/// Holds no state beyond its arguments, so make one where it is needed. Every
/// lookup reads a bounded part of the series, never all of it.
class SlotTimes<T> {
  const SlotTimes({required this.data, required this.timeOf});

  final List<T> data;
  final DateTime Function(T datum) timeOf;

  /// The time of the slot at [index], real or projected.
  DateTime timeAt(int index) => index < data.length
      ? timeOf(data[index])
      : projectedTimeAt(index) ?? DateTime.now();

  /// The time of the slot at [index] if it is past the end of the series, null
  /// if it has a datum.
  DateTime? projectedTimeAt(int index) => index < data.length
      ? null
      : projectTimes(_tail(), index - data.length + 1).lastOrNull;

  /// The slot at [index] as a tick mark, whether or not it has a label.
  TickMark markAt(int index) {
    final time = timeAt(index);
    return TickMark(
      index: index,
      time: time,
      // R-TIME-2: the first datum opens with maximum context.
      weight: index <= 0
          ? TickMarkWeight.year
          : timeWeight(timeAt(index - 1), time),
      projected: index >= data.length,
    );
  }

  /// How many items were inserted before [oldFirst] (R-DATA-10), the first of
  /// the [oldLength] items there were, found by binary-searching its timestamp
  /// in this ascending series. Zero unless older data really was prepended.
  int prependedSince({required T oldFirst, required int oldLength}) {
    if (data.length <= oldLength) {
      return 0;
    }
    final target = timeOf(oldFirst);
    var lo = 0;
    var hi = data.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (timeOf(data[mid]).isBefore(target)) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final found = lo < data.length && timeOf(data[lo]) == target;
    return found ? lo : 0;
  }

  /// The times of the newest data, as many as [projectTimes] reads to infer
  /// the cadence. Mapping the whole series on every hover move would make the
  /// crosshair cost grow with the data length.
  List<DateTime> _tail() {
    final from = math.max(0, data.length - _projectionSampleSize - 1);
    return [for (var i = from; i < data.length; i++) timeOf(data[i])];
  }

  /// How many intervals [projectTimes] samples to infer the cadence (its
  /// default `sampleSize`).
  static const _projectionSampleSize = 100;
}
