import "package:flutter/foundation.dart" show Key;
import "package:interactive_chart_widgetbook/demos/stress_demo.dart";
import "package:intl/intl.dart";
import "package:widgetbook/widgetbook.dart";

part "stress.stories.g.dart";

const component = ComponentMeta(
  name: "Stress test (performance)",
  path: "InteractiveChart",
);
const meta = Meta(StressDemo.new);

final $Default = _Story(
  args: _Args(
    candleCount: SingleArg(
      1000000,
      name: "Candles",
      values: const [1000000, 250000, 50000, 5000],
      labelBuilder: NumberFormat.decimalPattern("en").format,
    ),
    averages: IntArg(
      8,
      name: "Moving averages",
      style: const SliderIntArgStyle(min: 0, max: 16, divisions: 16),
    ),
    ticksPerSecond: IntArg(
      500,
      name: "Price updates per second",
      style: const SliderIntArgStyle(min: 0, max: 5000, divisions: 50),
    ),
    barsPerSecond: IntArg(
      10,
      name: "New candles per second",
      style: const SliderIntArgStyle(min: 0, max: 120, divisions: 120),
    ),
  ),
);
