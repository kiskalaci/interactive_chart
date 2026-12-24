import "dart:collection";
import "dart:math" as math;
import "dart:typed_data";

/// A simulated market of one-second bars for the stress demo, stored in
/// columns instead of one object per bar.
///
/// The chart takes any type as its datum, and here that is just the number of
/// a row in the columns: a million bars stay cheap to hold, and a price tick
/// writes a few numbers in place. That keeps the demo's own work out of the
/// frame times it shows.
class StressMarket {
  /// Opens with [count] bars and the moving averages of [periods].
  StressMarket({required int count, required this.periods, int seed = 42})
    : assert(count >= 2, "the chart needs two bars to infer their interval"),
      _random = math.Random(seed),
      _open = Float64List(count + _headroom),
      _high = Float64List(count + _headroom),
      _low = Float64List(count + _headroom),
      _close = Float64List(count + _headroom),
      _volume = Float64List(count + _headroom),
      _averages = [for (final _ in periods) Float64List(count + _headroom)],
      _firstSecond =
          DateTime.now().millisecondsSinceEpoch ~/
              Duration.millisecondsPerSecond -
          count {
    for (var i = 0; i < count; i++) {
      _openBar();
      for (var tick = 0; tick < _seedTicksPerBar; tick++) {
        this.tick();
      }
    }
  }

  /// Rows allocated beyond the ones in use, so that growing, which copies
  /// every column, is rare.
  ///
  /// `1 << 16` is 2 to the power of 16: 65,536 rows. At the default 10 new
  /// candles a second, that lasts almost two hours.
  static const _headroom = 1 << 16;
  static const _startPrice = 100.0;
  static const _seedTicksPerBar = 3.0;

  /// The largest relative step of one tick in a calm market.
  static const _calmStep = 0.0002;

  /// How much the price is drawn back to [_startPrice], so that a long
  /// series stays within a sensible range.
  static const _pull = 0.0000005;

  /// The period of each exponential moving average.
  final List<int> periods;

  final math.Random _random;
  final int _firstSecond;
  Float64List _open;
  Float64List _high;
  Float64List _low;
  Float64List _close;
  Float64List _volume;
  List<Float64List> _averages;
  int _length = 0;

  /// The bars so far, as row numbers. The same list until a bar is added, so
  /// that the chart knows it has seen the times in it. Then a new one, as the
  /// chart tells added data by comparing it with the list it had.
  List<int> get rows =>
      _rows.length == _length ? _rows : _rows = _Rows(_length);
  _Rows _rows = _Rows(0);

  int get length => _length;

  double get lastClose => _close[_length - 1];

  DateTime timeOf(int row) => DateTime.fromMillisecondsSinceEpoch(
    (_firstSecond + row) * Duration.millisecondsPerSecond,
    isUtc: true,
  );
  double openOf(int row) => _open[row];
  double highOf(int row) => _high[row];
  double lowOf(int row) => _low[row];
  double closeOf(int row) => _close[row];
  double volumeOf(int row) => _volume[row];
  bool isUp(int row) => _close[row] >= _open[row];

  /// Reads the moving average of `periods[index]`.
  double Function(int row) averageOf(int index) =>
      (row) => _averages[index][row];

  /// One trade: moves the price of the newest bar. With more trades
  /// [perBar], each one does less, so that a bar moves and trades as much as
  /// the bars before it.
  void tick({double perBar = _seedTicksPerBar}) {
    final row = _length - 1;
    final share = _seedTicksPerBar / perBar;
    // Calm and wild stretches take turns, so the chart has some shape.
    final mood = 1 + 2 * math.pow(math.sin(row / 900), 4);
    final price =
        _close[row] *
            (1 +
                (_random.nextDouble() - 0.5) *
                    2 *
                    _calmStep *
                    mood *
                    math.sqrt(share)) +
        (_startPrice - _close[row]) * _pull;
    _close[row] = price;
    _high[row] = math.max(_high[row], price);
    _low[row] = math.min(_low[row], price);
    _volume[row] += _random.nextDouble() * 10 * mood * share;
    _updateAverages(row);
  }

  /// Closes the newest bar and opens the next one at its price.
  void nextBar() => _openBar();

  void _openBar() {
    if (_length == _open.length) {
      _grow();
    }
    final row = _length++;
    final price = row == 0 ? _startPrice : _close[row - 1];
    _open[row] = price;
    _high[row] = price;
    _low[row] = price;
    _close[row] = price;
    _volume[row] = 0;
    _updateAverages(row);
  }

  void _updateAverages(int row) {
    final close = _close[row];
    for (var i = 0; i < _averages.length; i++) {
      final average = _averages[i];
      final previous = row == 0 ? close : average[row - 1];
      average[row] = previous + (close - previous) * 2 / (periods[i] + 1);
    }
  }

  void _grow() {
    Float64List grown(Float64List column) =>
        Float64List(column.length + _headroom)
          ..setRange(0, column.length, column);
    _open = grown(_open);
    _high = grown(_high);
    _low = grown(_low);
    _close = grown(_close);
    _volume = grown(_volume);
    _averages = [for (final column in _averages) grown(column)];
  }
}

/// The numbers from 0 up to [length], without storing them.
class _Rows extends ListBase<int> {
  _Rows(this._length);

  final int _length;

  @override
  int get length => _length;

  @override
  set length(int value) => throw UnsupportedError("The rows are read-only");

  @override
  int operator [](int index) {
    RangeError.checkValidIndex(index, this, null, _length);
    return index;
  }

  @override
  void operator []=(int index, int value) =>
      throw UnsupportedError("The rows are read-only");
}
