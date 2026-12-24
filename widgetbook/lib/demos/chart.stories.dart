import "package:flutter/foundation.dart" show Key;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/demos/chart_demo.dart";
import "package:widgetbook/widgetbook.dart";

part "chart.stories.g.dart";

const component = ComponentMeta(
  name: "Chart (subscription + pagination)",
  path: "InteractiveChart",
);
const meta = Meta(ChartDemo.new);

final $Default = _Story(
  args: _Args(
    initialAnchor: EnumArg(
      ChartAnchor.right,
      name: "Initial anchor",
      values: ChartAnchor.values,
    ),
    valueAxisPlacement: EnumArg(
      ValueAxisPlacement.right,
      name: "Value axis placement",
      values: ValueAxisPlacement.values,
    ),
    timeAxisPlacement: EnumArg(
      TimeAxisPlacement.bottom,
      name: "Time axis placement",
      values: TimeAxisPlacement.values,
    ),
    initialSlotExtent: DoubleArg(
      8,
      name: "Initial slot extent",
      style: const SliderDoubleArgStyle(min: 1, max: 64, divisions: 126),
    ),
    // Below 1, zooming out merges the candles of each pixel column into one.
    minSlotExtent: DoubleArg(
      1,
      name: "Min slot extent",
      style: const SliderDoubleArgStyle(min: 0.05, max: 1, divisions: 19),
    ),
    showVolume: BoolArg(true, name: "Show volume"),
    showMovingAverage: BoolArg(true, name: "Show MA 20"),
    showPriceTag: BoolArg(true, name: "Show price tag"),
    priceTagPrecision: IntArg(
      2,
      name: "Price tag precision",
      style: const SliderIntArgStyle(min: 0, max: 6, divisions: 6),
    ),
    panEnabled: BoolArg(true, name: "Pan enabled"),
    verticalPanThreshold: DoubleArg(
      16,
      name: "Vertical pan threshold",
      style: const SliderDoubleArgStyle(min: 0, max: 80, divisions: 80),
    ),
    zoomEnabled: BoolArg(true, name: "Zoom enabled"),
    crosshairEnabled: BoolArg(true, name: "Crosshair enabled"),
    snapTo: EnumArg(
      CrosshairSnapTo.snap,
      name: "Crosshair snaps to",
      values: CrosshairSnapTo.values,
    ),
    lineStyle: EnumArg(
      CrosshairLineStyle.solid,
      name: "Crosshair line",
      values: CrosshairLineStyle.values,
    ),
    dashLength: DoubleArg(
      4,
      name: "Dash length",
      style: const SliderDoubleArgStyle(min: 1, max: 16, divisions: 30),
    ),
    dashGap: DoubleArg(
      3,
      name: "Dash gap",
      style: const SliderDoubleArgStyle(min: 0, max: 16, divisions: 32),
    ),
    labelRadius: DoubleArg(
      0,
      name: "Crosshair label radius",
      style: const SliderDoubleArgStyle(min: 0, max: 12, divisions: 24),
    ),
  ),
);
