import "package:flutter/foundation.dart" show Key;
import "package:interactive_chart_widgetbook/demos/intraday_demo.dart";
import "package:widgetbook/widgetbook.dart";

part "intraday.stories.g.dart";

const component = ComponentMeta(
  name: "Intraday (live, 5 minutes)",
  path: "InteractiveChart",
);
const meta = Meta(IntradayDemo.new);

final $Default = _Story(
  args: _Args(
    secondsPerTick: IntArg(
      15,
      name: "Market seconds per real second",
      style: const SliderIntArgStyle(min: 1, max: 300, divisions: 299),
    ),
    series: EnumArg(
      IntradaySeries.candles,
      name: "Series",
      values: IntradaySeries.values,
    ),
    showVolume: BoolArg(true, name: "Show volume"),
  ),
);
