import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart_widgetbook/stress/stress_market.dart";

void main() {
  group("StressMarket", () {
    test("opens with the bars asked for, one second apart", () {
      final market = StressMarket(count: 100, periods: const [5]);
      expect(market.rows, hasLength(100));
      expect(market.rows.first, 0);
      expect(market.rows.last, 99);
      for (var row = 1; row < market.length; row++) {
        expect(
          market.timeOf(row).difference(market.timeOf(row - 1)),
          const Duration(seconds: 1),
        );
      }
    });

    test("every bar stays within its low and high", () {
      final market = StressMarket(count: 1000, periods: const []);
      for (final row in market.rows) {
        for (final price in [market.openOf(row), market.closeOf(row)]) {
          expect(
            price,
            inInclusiveRange(market.lowOf(row), market.highOf(row)),
          );
        }
      }
    });

    test("a tick changes the newest bar only", () {
      final market = StressMarket(count: 10, periods: const []);
      final before = [for (final row in market.rows) market.closeOf(row)];
      market.tick();
      final after = [for (final row in market.rows) market.closeOf(row)];
      expect(after.sublist(0, 9), before.sublist(0, 9));
      expect(after.last, isNot(before.last));
    });

    test("rows handed out earlier keep their length when a bar opens", () {
      final market = StressMarket(count: 10, periods: const []);
      final before = market.rows;
      market.tick();
      expect(market.rows, same(before));
      market.nextBar();
      expect(before, hasLength(10));
      expect(market.rows, hasLength(11));
      expect(market.openOf(10), market.closeOf(9));
    });

    test("a bar of many trades is much like a bar of few", () {
      final market = StressMarket(count: 2000, periods: const []);
      for (var bar = 0; bar < 2000; bar++) {
        market.nextBar();
        for (var i = 0; i < 50; i++) {
          market.tick(perBar: 50);
        }
      }
      double total(double Function(int row) valueOf, int from) =>
          [for (var row = from; row < from + 2000; row++) valueOf(row)]
              .reduce((a, b) => a + b);
      double moved(int row) => (market.closeOf(row) - market.openOf(row)).abs();
      for (final valueOf in [market.volumeOf, moved]) {
        final ratio = total(valueOf, 2000) / total(valueOf, 0);
        expect(ratio, inInclusiveRange(0.5, 2));
      }
    });

    test("an average follows the closes", () {
      const period = 3;
      final market = StressMarket(count: 50, periods: const [period]);
      final average = market.averageOf(0);
      for (var row = 1; row < market.length; row++) {
        final expected =
            average(row - 1) +
            (market.closeOf(row) - average(row - 1)) * 2 / (period + 1);
        expect(average(row), closeTo(expected, 1e-9));
      }
    });

    test("keeps its data when it outgrows the allocated rows", () {
      final market = StressMarket(count: 10, periods: const [5]);
      final average = market.averageOf(0);
      final close = market.closeOf(5);
      final averaged = average(5);
      for (var i = 0; i < 70000; i++) {
        market.nextBar();
      }
      expect(market.length, 70010);
      expect(market.closeOf(5), close);
      expect(average(5), averaged);
      expect(market.closeOf(70009), market.closeOf(9));
    });
  });
}
