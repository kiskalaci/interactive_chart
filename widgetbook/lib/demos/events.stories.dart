import "package:flutter/foundation.dart" show Key;
import "package:interactive_chart_widgetbook/demos/events_demo.dart";
import "package:widgetbook/widgetbook.dart";

part "events.stories.g.dart";

const component = ComponentMeta(name: "Events", path: "InteractiveChart");
const meta = Meta(EventsDemo.new);

final $Default = _Story(
  args: _Args(
    showDividends: BoolArg(true, name: "Show dividends"),
    showEarnings: BoolArg(true, name: "Show earnings"),
    showRevenue: BoolArg(true, name: "Show revenue"),
    dismissOnBarrierTap: BoolArg(true, name: "Dismiss on outside tap"),
    initialSlotExtent: DoubleArg(
      12,
      name: "Initial slot extent",
      style: const SliderDoubleArgStyle(min: 2, max: 64, divisions: 124),
    ),
  ),
);
