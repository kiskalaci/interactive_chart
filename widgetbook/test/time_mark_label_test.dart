import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/time_mark_label.dart";
import "package:material_ui/material_ui.dart";

void main() {
  group("formatTimeMark", () {
    final time = DateTime(2026, 2, 3, 9, 2, 20);

    test("shows seconds on a second-level mark only", () {
      expect(formatTimeMark(time, TickMarkWeight.second), "09:02:20");
      for (final weight in TickMarkWeight.values) {
        if (weight >= TickMarkWeight.minute1 && weight < TickMarkWeight.day) {
          expect(formatTimeMark(time, weight), "09:02", reason: weight.name);
        }
      }
    });

    test("shows the day, month or year on coarser marks", () {
      expect(formatTimeMark(time, TickMarkWeight.day), "3");
      expect(formatTimeMark(time, TickMarkWeight.month), "Feb");
      expect(formatTimeMark(time, TickMarkWeight.year), "2026");
    });
  });

  // Zoomed in on bars shorter than a minute, several marks fall within the
  // same minute. Without seconds they all read the same.
  for (final slotExtent in [8.0, 20.0, 30.0, 60.0]) {
    testWidgets("10-second bars have no two labels alike at $slotExtent px", (
      tester,
    ) async {
      final start = DateTime(2026, 2, 3, 9, 1, 40);
      await tester.pumpWidget(
        MaterialApp(
          home: InteractiveChart<int>(
            data: List.generate(300, (i) => i),
            timeOf: (i) => start.add(Duration(seconds: 10 * i)),
            initialSlotExtent: slotExtent,
            timeAxis: const TimeAxisConfig(formatter: formatTimeMark),
            layers: const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final labels = [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          text.data,
      ];
      expect(labels.length, greaterThan(3));
      expect(labels.toSet(), hasLength(labels.length), reason: "$labels");
    });
  }
}
