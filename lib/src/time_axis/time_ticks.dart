import "dart:math" as math;
import "dart:typed_data";

import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";

/// One candidate/selected label position on the time axis (§7.3).
class TickMark {
  const TickMark({
    required this.index,
    required this.time,
    required this.weight,
    required this.projected,
  });

  final int index;
  final DateTime time;
  final TickMarkWeight weight;
  final bool projected;
}

/// Tick-weight ladder (R-TIME-1), following TradingView's tiers: the weight
/// is the coarsest boundary crossed between [previous] and [current]. Intraday
/// tiers (1/5/30 minutes, 1/3/6/12 hours) are read from the wall-clock fields,
/// so they are unaffected by DST. Sub-second tiers are not modelled.
TickMarkWeight timeWeight(DateTime previous, DateTime current) {
  if (current.year != previous.year) {
    return TickMarkWeight.year;
  }
  if (current.month != previous.month) {
    return TickMarkWeight.month;
  }
  if (current.day != previous.day) {
    return TickMarkWeight.day;
  }
  if (current.hour != previous.hour) {
    if (current.hour ~/ 12 != previous.hour ~/ 12) {
      return TickMarkWeight.hour12;
    }
    if (current.hour ~/ 6 != previous.hour ~/ 6) {
      return TickMarkWeight.hour6;
    }
    if (current.hour ~/ 3 != previous.hour ~/ 3) {
      return TickMarkWeight.hour3;
    }
    return TickMarkWeight.hour1;
  }
  if (current.minute != previous.minute) {
    if (current.minute ~/ 30 != previous.minute ~/ 30) {
      return TickMarkWeight.minute30;
    }
    if (current.minute ~/ 5 != previous.minute ~/ 5) {
      return TickMarkWeight.minute5;
    }
    return TickMarkWeight.minute1;
  }
  return TickMarkWeight.second;
}

const _monthNames = [
  "Jan",
  "Feb",
  "Mar",
  "Apr",
  "May",
  "Jun",
  "Jul",
  "Aug",
  "Sep",
  "Oct",
  "Nov",
  "Dec",
];

/// Weight -> label (R-TIME-12/13): format is chosen by the mark's weight,
/// not by zoom level.
String defaultTimeLabel(DateTime t, TickMarkWeight weight) {
  if (weight >= TickMarkWeight.year) {
    return "${t.year}";
  }
  if (weight >= TickMarkWeight.month) {
    return _monthNames[t.month - 1];
  }
  if (weight >= TickMarkWeight.day) {
    return "${t.day}";
  }
  final hh = t.hour.toString().padLeft(2, "0");
  final mm = t.minute.toString().padLeft(2, "0");
  if (weight >= TickMarkWeight.minute1) {
    return "$hh:$mm";
  }
  final ss = t.second.toString().padLeft(2, "0");
  return "$hh:$mm:$ss";
}

/// The weight of a slot at [time] that follows a slot at [previous] (null for
/// the first slot): the boundary it crosses from its predecessor, and the
/// maximum for the first datum (R-TIME-2).
TickMarkWeight _slotWeight(DateTime? previous, DateTime time) =>
    previous == null
    // R-TIME-2: first datum opens with maximum context.
    ? TickMarkWeight.year
    : timeWeight(previous, time);

/// What tick selection needs from a series of times, and that does not
/// change with the zoom: the time and weight of every slot, and the slots
/// grouped by weight (heaviest first, in index order within a weight). A
/// caller that selects marks again for a new zoom keeps one of these and
/// passes it to [buildTickMarks], which then only runs the greedy pass.
///
/// The slots are the real data followed by the projected times (R-TIME-9/24),
/// kept apart because they change differently. A series that gains bars at
/// its end is extended with [appendReal], which maps and weighs only the new
/// bars and adds their indices to the groups, so the cost does not grow with
/// the length of the series. The projected part hangs off the last real time
/// and is replaced as a whole with [setProjected].
class TickCandidates {
  /// Candidates for [times] as the real data (no projected slots yet).
  TickCandidates(List<DateTime> times)
    : _real = [],
      _projected = const [],
      _realWeights = [],
      _projectedWeights = const [],
      _realTiers = _newTiers(),
      _projectedTiers = _newTiers() {
    appendReal(times);
  }

  /// Candidates for [times], of which the first [realCount] are real data and
  /// the rest projected. All of them are real if [realCount] is null.
  factory TickCandidates.of(List<DateTime> times, {int? realCount}) {
    final real = (realCount ?? times.length).clamp(0, times.length);
    return TickCandidates(times.sublist(0, real))
      ..setProjected(times.sublist(real));
  }

  /// Indexed by a weight's `index`, one growable list of slot indices each.
  static List<List<int>> _newTiers() => [
    for (var i = 0; i < TickMarkWeight.values.length; i++) <int>[],
  ];

  /// The weights from heaviest to lightest, the order candidates are tried.
  static final List<TickMarkWeight> _heaviestFirst = [...TickMarkWeight.values]
    ..sort((a, b) => b.compareTo(a));

  final List<DateTime> _real;
  final List<TickMarkWeight> _realWeights;
  final List<List<int>> _realTiers;
  List<DateTime> _projected;
  List<TickMarkWeight> _projectedWeights;
  final List<List<int>> _projectedTiers;

  /// The times of the real data, in order. Owned by this object; do not
  /// change it.
  List<DateTime> get real => _real;

  /// How many slots are real data; the projected ones follow them.
  int get realCount => _real.length;

  /// How many slots there are: real, then projected.
  int get length => _real.length + _projected.length;

  DateTime timeAt(int i) =>
      i < _real.length ? _real[i] : _projected[i - _real.length];

  TickMarkWeight weightAt(int i) =>
      i < _real.length ? _realWeights[i] : _projectedWeights[i - _real.length];

  /// Adds [times] after the real data, which must come later than the last
  /// real time. The projected slots, which followed the old last time, are no
  /// longer valid: call [setProjected] again.
  void appendReal(List<DateTime> times) {
    for (final t in times) {
      final i = _real.length;
      final w = _slotWeight(i == 0 ? null : _real[i - 1], t);
      _real.add(t);
      _realWeights.add(w);
      _realTiers[w.index].add(i);
    }
  }

  /// Replaces the projected slots, which follow the last real time.
  void setProjected(List<DateTime> times) {
    for (final tier in _projectedTiers) {
      tier.clear();
    }
    _projected = times;
    final first = _real.length;
    _projectedWeights = [
      for (var k = 0; k < times.length; k++)
        _slotWeight(
          k == 0 ? (_real.isEmpty ? null : _real.last) : times[k - 1],
          times[k],
        ),
    ];
    for (var k = 0; k < times.length; k++) {
      _projectedTiers[_projectedWeights[k].index].add(first + k);
    }
  }
}

/// Greedy descending-weight tick selection (R-TIME-7). Runs over the whole
/// supplied [times] (real + projected, R-TIME-9/24) so panning at fixed zoom
/// never changes which marks exist.
///
/// POC simplification of R-TIME-8: `minLabelSpacingPx` is a configured
/// constant here rather than measured against the surviving levels' actual
/// label widths.
///
/// A caller that selects again for a changed zoom keeps a [TickCandidates]
/// and passes it as [candidates]; [times] and [realCount] are then not read.
/// Without it they are turned into one.
List<TickMark> buildTickMarks({
  required double slotExtent,
  List<DateTime> times = const [],
  int realCount = 0,
  double minLabelSpacingPx = 56,
  TickCandidates? candidates,
}) {
  candidates ??= TickCandidates.of(times, realCount: realCount);
  final n = candidates.length;
  if (n == 0) {
    return const [];
  }

  final minIndexGap = math.max(1, (minLabelSpacingPx / slotExtent).ceil());

  // Candidates go heaviest first, and equal weights in index order, so the
  // earlier slot wins a tie. That keeps which of two equal-weight neighbours
  // gets the label from flipping when data is appended or the zoom changes,
  // and lets the first datum (R-TIME-2) win a tie. The real slots of a weight
  // all come before its projected ones, so each weight is already in order.
  //
  // A candidate is accepted unless an accepted mark is closer than
  // minIndexGap. Accepted marks are at least that far apart, so each bucket
  // of minIndexGap slots holds at most one, and any mark too close to slot i
  // is in i's bucket or a neighbouring one.
  final bucketCount = (n - 1) ~/ minIndexGap + 1;
  final buckets = Int32List(bucketCount)..fillRange(0, bucketCount, -1);
  bool clear(int i) {
    final b = i ~/ minIndexGap;
    for (var k = math.max(0, b - 1); k <= b + 1 && k < buckets.length; k++) {
      final a = buckets[k];
      if (a >= 0 && (a - i).abs() < minIndexGap) {
        return false;
      }
    }
    return true;
  }

  final accepted = <int>[];
  void tryAll(List<int> slots) {
    for (final i in slots) {
      if (clear(i)) {
        accepted.add(i);
        buckets[i ~/ minIndexGap] = i;
      }
    }
  }

  for (final w in TickCandidates._heaviestFirst) {
    tryAll(candidates._realTiers[w.index]);
    tryAll(candidates._projectedTiers[w.index]);
  }
  accepted.sort();

  final realSlots = candidates.realCount;
  return [
    for (final i in accepted)
      TickMark(
        index: i,
        time: candidates.timeAt(i),
        weight: candidates.weightAt(i),
        projected: i >= realSlots,
      ),
  ];
}

/// Modal-delta interval inference (R-TIME-20) over the trailing [sampleSize]
/// deltas between real timestamps, in seconds so sub-minute bars work.
int inferModalIntervalSeconds(List<DateTime> real, {int sampleSize = 100}) {
  if (real.length < 2) {
    return 24 * 60 * 60;
  }
  final n = math.min(sampleSize, real.length - 1);
  final counts = <int, int>{};
  for (var i = real.length - n; i < real.length; i++) {
    final minutes = real[i].difference(real[i - 1]).inSeconds;
    counts[minutes] = (counts[minutes] ?? 0) + 1;
  }
  return (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .firstOrNull
          ?.key ??
      24 * 60 * 60;
}

/// Projects [count] time points past the end of [real], stepped
/// calendar-day-aware with weekend skipping for day-or-coarser series
/// (R-TIME-21/22, simplified: exact for minute/hour/day cadences, not
/// calendar-month arithmetic). Computes the modal interval once, so this is
/// O(sampleSize + count) rather than O(count * sampleSize).
List<DateTime> projectTimes(
  List<DateTime> real,
  int count, {
  int sampleSize = 100,
  bool skipWeekends = true,
}) {
  if (count <= 0) {
    return const [];
  }
  if (real.isEmpty) {
    final now = DateTime.now();
    return [for (var i = 0; i < count; i++) now.add(Duration(days: i + 1))];
  }

  final modalSeconds = inferModalIntervalSeconds(real, sampleSize: sampleSize);
  final isDailyPlus = modalSeconds >= 24 * 60 * 60;

  // Monthly or coarser cadences (R-TIME-21): step by calendar months from the
  // last real datum, so Jan 31 -> Feb 28/29 -> Mar 31 rather than drifting
  // by a fixed number of days. A 28-day cadence is indistinguishable from
  // monthly here and is treated as monthly.
  const day = 24 * 60 * 60;
  if (modalSeconds >= 28 * day) {
    final months = math.max(1, (modalSeconds / (30.4375 * day)).round());
    return [for (var i = 1; i <= count; i++) _addMonths(real.last, months * i)];
  }

  var t = real.last;
  final result = <DateTime>[];
  for (var i = 0; i < count; i++) {
    t = t.add(Duration(seconds: modalSeconds));
    if (isDailyPlus && skipWeekends) {
      while (t.weekday == DateTime.saturday || t.weekday == DateTime.sunday) {
        t = t.add(const Duration(days: 1));
      }
    }
    result.add(t);
  }
  return result;
}

/// [t] moved forward by [months] calendar months, keeping the time of day
/// and clamping the day to the target month's length (Jan 31 + 1 month is
/// Feb 28, or Feb 29 in a leap year).
DateTime _addMonths(DateTime t, int months) {
  final monthIndex = t.month - 1 + months;
  final year = t.year + monthIndex ~/ 12;
  final month = monthIndex % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = math.min(t.day, lastDay);
  return t.isUtc
      // ignore: saropa_lints/avoid_datetime_constructor, saropa_lints/avoid_datetime_constructor_unvalidated -- parts are in range, day clamped
      ? DateTime.utc(
          year,
          month,
          day,
          t.hour,
          t.minute,
          t.second,
          t.millisecond,
        )
      // ignore: saropa_lints/avoid_datetime_constructor, saropa_lints/avoid_datetime_constructor_unvalidated -- parts are in range, day clamped
      : DateTime(year, month, day, t.hour, t.minute, t.second, t.millisecond);
}

/// Single-slot convenience matching the `DateTime Function(int)` projector
/// shape from R-TIME-19's public API sketch.
DateTime projectTime(
  List<DateTime> real,
  int slotsAfterLast, {
  int sampleSize = 100,
  bool skipWeekends = true,
  // non-empty: callers pass slotsAfterLast > 0
}) => projectTimes(
  real,
  slotsAfterLast,
  sampleSize: sampleSize,
  skipWeekends: skipWeekends,
).last;
