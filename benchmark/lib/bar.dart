import "dart:math" as math;

/// The benchmark's own datum, so the results do not depend on the package's
/// demo code.
class Bar {
  const Bar({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;
}

/// A random-walk series with a bar every [step], deterministic for a given
/// [seed].
List<Bar> generateBars(
  int count, {
  int seed = 1,
  int from = 0,
  Duration step = const Duration(minutes: 1),
}) {
  final random = math.Random(seed);
  final start = DateTime(2024);
  var price = 100.0;
  return [
    for (var i = from; i < from + count; i++)
      () {
        final open = price;
        final close = open + (random.nextDouble() - 0.5) * 2;
        price = close;
        return Bar(
          time: start.add(step * i),
          open: open,
          high: math.max(open, close) + random.nextDouble(),
          low: math.min(open, close) - random.nextDouble(),
          close: close,
          volume: 500 + random.nextDouble() * 1000,
        );
      }(),
  ];
}
