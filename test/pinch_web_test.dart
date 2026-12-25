// TC-GEST-17: a trackpad pinch as a browser sends it, through Flutter's own
// engine. Only a browser can test that:
//
//   flutter test --platform chrome test/pinch_web_test.dart
@TestOn("browser")
library;

import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:web/web.dart" as web;

import "support/chart_harness.dart";

void main() {
  test("a pinch in the browser zooms the chart, not the page", () async {
    // The real binding: the one for widget tests ignores the browser's events.
    WidgetsFlutterBinding.ensureInitialized();
    final controller = InteractiveChartController();
    addTearDown(controller.dispose);
    runApp(
      Directionality(
        textDirection: TextDirection.ltr,
        child: InteractiveChart<int>(
          controller: controller,
          data: intSeries(0, 500),
          timeOf: minuteTime,
          layers: const [],
        ),
      ),
    );
    await WidgetsBinding.instance.endOfFrame;
    expect(controller.slotExtent, 8);

    // A browser sends a pinch as the wheel with Ctrl.
    final allowed = web.document
        .querySelector("flutter-view")!
        .dispatchEvent(
          web.WheelEvent(
            "wheel",
            web.WheelEventInit(
              deltaY: -20,
              ctrlKey: true,
              clientX: 100,
              clientY: 100,
              bubbles: true,
              cancelable: true,
            ),
          ),
        );
    expect(controller.slotExtent, greaterThan(8));
    expect(allowed, isFalse, reason: "the browser would zoom the page too");
  });
}
