// SlotTimes: the time of any slot, real or projected, without reading the
// whole series.
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart/src/time_axis/slot_times.dart";

import "support/chart_harness.dart";

SlotTimes<int> _times(List<int> data) =>
    SlotTimes(data: data, timeOf: minuteTime);

void main() {
  test("slots past the end continue at the series' cadence", () {
    final times = _times(intSeries(0, 50));
    expect(times.timeAt(10), minuteTime(10));
    expect(times.timeAt(49), minuteTime(49));
    expect(times.timeAt(50), minuteTime(50));
    expect(times.timeAt(57), minuteTime(57));
    expect(times.projectedTimeAt(57), minuteTime(57));
    expect(times.projectedTimeAt(49), isNull);
  });

  test("a mark knows its weight and whether it is projected", () {
    final times = _times(intSeries(0, 50));
    expect(times.markAt(0).weight, TickMarkWeight.year);
    expect(times.markAt(0).projected, isFalse);
    expect(times.markAt(30).weight, TickMarkWeight.minute30);
    expect(times.markAt(49).projected, isFalse);
    expect(times.markAt(50).projected, isTrue);
    expect(times.markAt(60).weight, TickMarkWeight.hour1);
  });

  test("a projected slot of a long series reads only its end", () {
    var calls = 0;
    final times = SlotTimes<int>(
      data: intSeries(0, 100000),
      timeOf: (i) {
        calls++;
        return minuteTime(i);
      },
    );
    expect(times.projectedTimeAt(100003), minuteTime(100003));
    expect(calls, lessThan(200));
  });

  group("prependedSince", () {
    final old = intSeries(100, 200);

    test("counts the items before the old first one", () {
      expect(_times(intSeries(40, 200)).prependedSince(old), 60);
    });

    test("counts them when newer items arrived too", () {
      expect(_times(intSeries(40, 230)).prependedSince(old), 60);
    });

    test("is zero for anything that is not a prepend", () {
      expect(_times(intSeries(100, 230)).prependedSince(old), 0);
      expect(_times(old).prependedSince(old), 0);
      expect(_times(intSeries(100, 150)).prependedSince(old), 0);
      expect(_times(intSeries(500, 900)).prependedSince(old), 0);
      expect(_times(old).prependedSince(const []), 0);
    });
  });
}
