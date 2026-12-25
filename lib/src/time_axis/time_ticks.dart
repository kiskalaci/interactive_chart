import "dart:math" as math;

import "package:interactive_chart/src/time_axis/tick_candidates.dart";
import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/tick_selection.dart";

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

/// How many slots apart time marks must be at [slotExtent], so their labels are
/// at least [minLabelSpacingPx] apart. For a given series this is all the
/// zoom contributes to which marks [buildTickMarks] selects: two zooms with the
/// same gap have the same marks.
int tickIndexGap(double slotExtent, {double minLabelSpacingPx = 56}) =>
    math.max(1, (minLabelSpacingPx / slotExtent).ceil());

/// The time marks of [times] at [slotExtent], of which the first [realCount]
/// are real data and the rest projected (R-TIME-9/24). See [TickSelection] for
/// how they are chosen; use one directly to keep the marks of a series up to
/// date as it grows.
List<TickMark> buildTickMarks({
  required List<DateTime> times,
  required int realCount,
  required double slotExtent,
  double minLabelSpacingPx = 56,
}) {
  final real = realCount.clamp(0, times.length);
  return TickSelection(
    candidates: TickCandidates()
      ..appendReal(times.take(real))
      ..setProjected(times.sublist(real)),
    indexGap: tickIndexGap(slotExtent, minLabelSpacingPx: minLabelSpacingPx),
  ).marks;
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

/// Projects [count] time points past the end of [real] (R-TIME-21/22): by
/// calendar months for a monthly or coarser series, by calendar days for one of
/// whole days, and by the interval for any other. A series of a day or coarser
/// skips the weekend days it has no bars on itself. Computes the modal interval
/// once, so this is O(sampleSize + count) rather than O(count * sampleSize).
List<DateTime> projectTimes(
  List<DateTime> real,
  int count, {
  int sampleSize = 100,
}) {
  if (count <= 0) {
    return const [];
  }
  if (real.isEmpty) {
    final now = DateTime.now();
    return [for (var i = 0; i < count; i++) now.add(Duration(days: i + 1))];
  }

  final modalSeconds = inferModalIntervalSeconds(real, sampleSize: sampleSize);

  // Monthly or coarser cadences (R-TIME-21): step by calendar months from the
  // last real datum, so Jan 31 -> Feb 28/29 -> Mar 31 rather than drifting
  // by a fixed number of days. A 28-day cadence is indistinguishable from
  // monthly here and is treated as monthly.
  const day = 24 * 60 * 60;
  if (modalSeconds >= 28 * day) {
    final months = math.max(1, (modalSeconds / (30.4375 * day)).round());
    return [for (var i = 1; i <= count; i++) _addMonths(real.last, months * i)];
  }

  if (modalSeconds < day) {
    return [
      for (var i = 1; i <= count; i++)
        real.last.add(Duration(seconds: modalSeconds * i)),
    ];
  }

  final closed = _closedWeekendDays(real, sampleSize: sampleSize);
  final step = Duration(seconds: modalSeconds);
  var t = real.last;
  final result = <DateTime>[];
  for (var i = 0; i < count; i++) {
    t = _addDays(t.add(step - Duration(days: step.inDays)), step.inDays);
    while (closed.contains(t.weekday)) {
      t = _addDays(t, 1);
    }
    result.add(t);
  }
  return result;
}

/// The weekend days on which the series has no bars, judged by its last
/// [sampleSize]: both for most exchanges, none for a market that is always
/// open, and only Saturday for one that opens on Sunday evening. A day also
/// counts as closed if it has less than half as many bars as the busiest day of
/// the week, so a rare special session does not open every weekend after it.
Set<int> _closedWeekendDays(List<DateTime> real, {required int sampleSize}) {
  final bars = List.filled(DateTime.daysPerWeek + 1, 0);
  for (var i = math.max(0, real.length - sampleSize); i < real.length; i++) {
    bars[real[i].weekday]++;
  }
  final busiest = bars.fold(0, math.max);
  return {
    for (final day in const [DateTime.saturday, DateTime.sunday])
      if (bars[day] * 2 < busiest) day,
  };
}

/// [t] moved forward by [days] calendar days, keeping the time of day. Adding
/// 24 hours would not, on a day the clocks change.
DateTime _addDays(DateTime t, int days) => t.copyWith(day: t.day + days);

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
  // non-empty: callers pass slotsAfterLast > 0
}) => projectTimes(real, slotsAfterLast, sampleSize: sampleSize).last;
