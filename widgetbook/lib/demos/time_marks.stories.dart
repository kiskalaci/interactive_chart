import "package:flutter/foundation.dart" show Key;
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/demos/time_marks_demo.dart";
import "package:widgetbook/widgetbook.dart";

part "time_marks.stories.g.dart";

const component = ComponentMeta(
  name: "Time mark weights",
  path: "InteractiveChart",
);
const meta = Meta(TimeMarksDemo.new);

final $Default = _Story(
  args: _Args(
    step: EnumArg(
      TimeMarksStep.hour,
      name: "Candle interval",
      values: TimeMarksStep.values,
      labelBuilder: (step) => step.label,
    ),
    initialSlotExtent: DoubleArg(
      6,
      name: "Initial slot extent",
      style: const SliderDoubleArgStyle(min: 1, max: 64, divisions: 126),
    ),
    showWeights: BoolArg(false, name: "Show weight in label"),
    timeAxisPlacement: EnumArg(
      TimeAxisPlacement.bottom,
      name: "Time axis placement",
      values: TimeAxisPlacement.values,
    ),
    valueAxisPlacement: EnumArg(
      ValueAxisPlacement.right,
      name: "Value axis placement",
      values: ValueAxisPlacement.values,
    ),
  ),
);
