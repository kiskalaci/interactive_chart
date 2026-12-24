import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/main.directories.g.dart";
import "package:intl/intl.dart";
import "package:material_ui/material_ui.dart";
import "package:widgetbook/widgetbook.dart";

/// Opens the use case called [name] in the real Widgetbook, with [knobs] set
/// through the URL.
Future<void> open(
  WidgetTester tester,
  String name, {
  Map<String, String> knobs = const {},
}) async {
  final path = "InteractiveChart/$name".replaceAll(" ", "-").toLowerCase();
  final group = knobs.entries
      .map((e) => "${Uri.encodeComponent(e.key)}:${e.value}")
      .join(",");
  final route = Uri(
    path: "/",
    queryParameters: {"path": path, "knobs": "{$group}"},
  );
  tester.view
    ..physicalSize = const Size(1600, 1000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Widgetbook.material(
      directories: directories,
      initialRoute: "$route",
      addons: [
        ThemeAddon<ThemeData>(
          themes: [WidgetbookTheme(name: "Light", data: ThemeData.light())],
          themeBuilder: (context, theme, child) => Theme(
            data: theme,
            child: Material(child: child),
          ),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  group("Stress test", () {
    const name = "Stress test (performance)";
    const small = {"Candles": "5%2C000"};

    InteractiveChart<int> chart(WidgetTester tester) =>
        tester.widget(find.byType(InteractiveChart<int>));

    testWidgets("the feed adds candles and the autopilot zooms out", (
      tester,
    ) async {
      await open(tester, name, knobs: small);
      final length = chart(tester).data.length;
      final zoom = chart(tester).controller!.slotExtent;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(chart(tester).data.length, greaterThan(length));
      expect(chart(tester).controller!.slotExtent, lessThan(zoom));
      expect(tester.takeException(), isNull);
    });

    testWidgets("touching the chart takes over from the autopilot", (
      tester,
    ) async {
      await open(tester, name, knobs: small);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(InteractiveChart<int>));
      await tester.pump();
      final zoom = chart(tester).controller!.slotExtent;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(chart(tester).controller!.slotExtent, zoom);
      expect(find.text("Start autopilot"), findsOneWidget);
    });

    testWidgets("pausing the feed stops the data", (tester) async {
      await open(tester, name, knobs: small);
      await tester.tap(find.text("Pause feed"));
      await tester.pump();
      final length = chart(tester).data.length;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(chart(tester).data.length, length);
    });
  });

  group("Intraday", () {
    const name = "Intraday (live, 5 minutes)";

    testWidgets("shows a session of 5-minute candles that fills up", (
      tester,
    ) async {
      await open(
        tester,
        name,
        knobs: const {"Market seconds per real second": "300"},
      );
      InteractiveChart<Object?> chart() =>
          tester.widget(find.byWidgetPredicate((w) => w is InteractiveChart));
      List<DateTime> times() => [
        for (final candle in chart().data) (candle as dynamic).time as DateTime,
      ];

      final opened = times();
      expect(DateFormat.Hm().format(opened.first), "09:30");
      for (var i = 1; i < opened.length; i++) {
        expect(opened[i].difference(opened[i - 1]), const Duration(minutes: 5));
      }

      // At this speed a candle opens every second, or every other one.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(times().length, greaterThan(opened.length));

      // The whole session fits, and it starts over after the close.
      for (var i = 0; i < 78; i++) {
        await tester.pump(const Duration(seconds: 1));
        expect(times().length, lessThanOrEqualTo(78));
      }
      expect(DateFormat.Hm().format(times().first), "09:30");
      expect(tester.takeException(), isNull);
    });
  });
}
