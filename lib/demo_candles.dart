/// Synthetic data for the widgetbook demos: random-walk OHLCV series, history
/// pages and live ticks.
library;

import "dart:math" as math;

import "package:interactive_chart/candle.dart";

const _oneDay = Duration(days: 1);
const _calendarDaysPerWeek = 7;
const _tradingDaysPerWeek = 5;
const _movingAveragePeriod = 20;
const _startPrice = 100.0;
const _driftBias = 0.48;
const _driftScale = 4.0;
const _wickRange = 2.0;
const _minLow = 0.5;
const _minClose = 1.0;
const _baseVolume = 1000.0;
const _volumeRange = 5000.0;
const _liveDriftBias = 0.5;
const _liveDriftScale = 0.6;
const _weekSlack = 4;
const _liveVolumeRange = 1000.0;
const _liveVolumeStep = 200.0;

/// Whether [day] falls on a Saturday or a Sunday.
bool _isWeekend(DateTime day) =>
    day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;

/// [count] weekdays, skipping weekends: starting at [first] and moving
/// forward, or starting the day before [first] and moving backward.
Iterable<DateTime> _weekdays(
  DateTime first,
  int count, {
  required bool forward,
}) {
  final step = forward ? _oneDay : -_oneDay;
  final origin = forward ? first : first.add(step);
  // Weekends are at most two days in seven, so this many calendar days always
  // holds enough weekdays.
  final span = count * _calendarDaysPerWeek ~/ _tradingDaysPerWeek + _weekSlack;
  return Iterable<DateTime>.generate(
    span,
    (offset) => origin.add(step * offset),
  ).where((day) => !_isWeekend(day)).take(count);
}

/// A random walk over [random]: each bar's level moves by a random drift from
/// the one before.
final class _Walk {
  _Walk(this.random, this.level);

  @override
  String toString() => "_Walk(level: $level)";

  final math.Random random;

  /// Where the walk stands: the close of the last bar when moving forward,
  /// the open of the last bar when moving backward.
  double level;

  double _step(double sign, {double bias = _driftBias, double? scale}) =>
      math.max(
        _minClose,
        level + sign * (random.nextDouble() - bias) * (scale ?? _driftScale),
      );

  /// Returns the bar for [day] that opens where the walk stands and closes a random
  /// step later.
  Candle forward(DateTime day) {
    final open = level;
    level = _step(1);
    return _bar(day, open: open, close: level);
  }

  /// Returns the bar for [day] that closes where the walk stands and opens a random
  /// step earlier.
  Candle backward(DateTime day) {
    final close = level;
    level = _step(-1);
    return _bar(day, open: level, close: close);
  }

  double _wick() => random.nextDouble() * _wickRange;

  /// Returns a bar on [day] that opened at [open] and closed at [close], with wicks
  /// and a volume drawn from the walk's random source in that order.
  Candle _bar(DateTime day, {required double open, required double close}) =>
      Candle(
        time: day,
        open: open,
        high: math.max(open, close) + _wick(),
        low: math.max(_minLow, math.min(open, close) - _wick()),
        close: close,
        volume: _baseVolume + random.nextDouble() * _volumeRange,
      );
}

/// The [series] as a list, with each full 20-bar window of closes averaged
/// into the candle's `ma20`.
List<Candle> _withMovingAverage(Iterable<Candle> series) {
  final bars = series.toList();
  final closes = [for (final bar in bars) bar.close];
  return [
    for (final (index, bar) in bars.indexed)
      if (index < _movingAveragePeriod - 1)
        bar
      else
        bar.copyWith(
          ma20:
              closes
                  .skip(index + 1 - _movingAveragePeriod)
                  .take(_movingAveragePeriod)
                  .fold<double>(0, (sum, value) => sum + value) /
              _movingAveragePeriod,
        ),
  ];
}

/// Generates a synthetic daily OHLCV series (weekends skipped) with a
/// trailing 20-period moving average, for the widgetbook use case.
///
/// [count] is the number of bars, [start] the first day (by default far
/// enough back that the series ends near today) and [seed] makes the walk
/// repeatable. Returns the bars oldest first.
List<Candle> generateDemoCandles({
  int count = 500,
  DateTime? start,
  int seed = 7,
}) {
  final first =
      start ??
      DateTime.now().subtract(
        Duration(
          days: (count * _calendarDaysPerWeek / _tradingDaysPerWeek).ceil(),
        ),
      );
  final walk = _Walk(math.Random(seed), _startPrice);
  return _withMovingAverage(
    _weekdays(first, count, forward: true).map(walk.forward),
  );
}

/// Demo history paging for a [Candle].
extension CandleHistory on Candle {
  /// Generates a page of [count] candles chronologically preceding this one,
  /// for the pagination demo's "load older history" callback. Weekends are
  /// skipped, and the page's last (most recent) close lines up with this
  /// candle's open so the series reads as continuous. [seed] makes the page
  /// repeatable. Returns the page oldest first.
  List<Candle> olderPage({int count = 100, int seed = 11}) {
    final walk = _Walk(math.Random(seed ^ time.millisecondsSinceEpoch), open);
    return List<Candle>.of(
      _weekdays(time, count, forward: false).map(walk.backward),
    ).reversed.toList();
  }
}

/// Advances a live feed by one tick, for the subscription demo. Most ticks
/// update the last candle in place (R-DATA-12: a still-forming bar); every
/// [ticksPerBar]th tick rolls over into a brand-new candle instead
/// (R-DATA-9: appending must not disturb pan/zoom). Returns the updated
/// list and the (possibly reset) tick count.
(List<Candle> candles, int ticksInBar) tickLiveCandles(
  List<Candle> candles, {
  required int ticksInBar,
  required int ticksPerBar,
  required math.Random random,
}) {
  final last = candles.lastOrNull;
  if (last == null) {
    return (candles, ticksInBar);
  }
  final Candle(:time, :high, :low, :close, :volume) = last;
  final newClose = math.max(
    _minLow,
    close + (random.nextDouble() - _liveDriftBias) * _liveDriftScale,
  );
  final nextTicksInBar = ticksInBar + 1;

  if (nextTicksInBar >= ticksPerBar) {
    var nextTime = time.add(_oneDay);
    while (_isWeekend(nextTime)) {
      nextTime = nextTime.add(_oneDay);
    }
    candles.add(
      Candle(
        time: nextTime,
        open: newClose,
        high: newClose,
        low: newClose,
        close: newClose,
        volume: _baseVolume + random.nextDouble() * _liveVolumeRange,
      ),
    );
    return (candles, 0);
  }

  candles
    ..removeLast()
    ..add(
      last.copyWith(
        high: math.max(high, newClose),
        low: math.min(low, newClose),
        close: newClose,
        volume: volume + random.nextDouble() * _liveVolumeStep,
      ),
    );
  return (candles, nextTicksInBar);
}
