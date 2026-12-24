import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";

/// Every slot a time mark can sit on: its time, its weight, and the slots
/// grouped by weight. None of it depends on the zoom.
///
/// The slots are the real data followed by the projected times (R-TIME-9/24),
/// kept apart because they change differently. The real ones only ever grow at
/// the end ([appendReal]), so a new bar costs the same however long the series
/// is. The projected ones hang off the last real time and are replaced as a
/// whole ([setProjected]). A series that changes in any other way needs a new
/// object.
class TickCandidates {
  final _real = _Slots();
  var _projected = _Slots();

  /// Changes whenever the slots do.
  int get version => _version;
  int _version = 0;

  /// The times of the real data, in order. Not to be changed.
  List<DateTime> get real => _real.times;

  /// How many slots are real data. The projected ones follow them.
  int get realCount => _real.times.length;

  /// How many slots there are, real and projected.
  int get length => realCount + _projected.times.length;

  DateTime timeAt(int index) => index < realCount
      ? _real.times[index]
      : _projected.times[index - realCount];

  TickMarkWeight weightAt(int index) => index < realCount
      ? _real.weights[index]
      : _projected.weights[index - realCount];

  /// The slots of [weight]: the real ones in order, then the projected ones in
  /// order. Plain lists, as a selection may go through all of them.
  List<List<int>> slotsOf(TickMarkWeight weight) => [
    _real.byWeight[weight.index],
    _projected.byWeight[weight.index],
  ];

  /// Adds [times] after the real data. The projected slots followed the old
  /// last time, so they are dropped: call [setProjected] again.
  void appendReal(Iterable<DateTime> times) {
    _version++;
    _projected = _Slots();
    for (final time in times) {
      _real.add(time, slot: realCount, previous: _real.times.lastOrNull);
    }
  }

  /// Replaces the projected slots, which follow the last real time.
  void setProjected(List<DateTime> times) {
    _version++;
    final projected = _Slots();
    var previous = _real.times.lastOrNull;
    for (final (k, time) in times.indexed) {
      projected.add(time, slot: realCount + k, previous: previous);
      previous = time;
    }
    _projected = projected;
  }
}

/// Consecutive slots, which can only be added to.
class _Slots {
  final times = <DateTime>[];
  final weights = <TickMarkWeight>[];

  /// The slots of each weight, in order, by the weight's `index`.
  final byWeight = [for (final _ in TickMarkWeight.values) <int>[]];

  void add(DateTime time, {required int slot, required DateTime? previous}) {
    final weight = previous == null
        // R-TIME-2: the first datum opens with maximum context.
        ? TickMarkWeight.year
        : timeWeight(previous, time);
    times.add(time);
    weights.add(weight);
    byWeight[weight.index].add(slot);
  }
}
