import "dart:ui" show FrameTiming;

import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart_widgetbook/stress/frame_stats.dart";
import "package:interactive_chart_widgetbook/stress/frame_stats_bar.dart";
import "package:interactive_chart_widgetbook/stress/steady_text.dart";
import "package:material_ui/material_ui.dart";

void main() {
  /// Frame [index], which took [us] microseconds on each thread.
  FrameTiming frame(int index, int us) {
    final start = index * 200000;
    return FrameTiming(
      vsyncStart: start,
      buildStart: start,
      buildFinish: start + us,
      rasterStart: start + us,
      rasterFinish: start + 2 * us,
      rasterFinishWallTime: start + 2 * us,
    );
  }

  // At some of these widths the numbers would wrap only when they are long.
  for (var width = 360.0; width <= 1000; width += 40) {
    testWidgets("is as high for any numbers, $width wide", (tester) async {
      tester.view
        ..physicalSize = Size(width, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final stats = FrameStats();
      addTearDown(stats.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: Align(
              alignment: Alignment.topLeft,
              child: FrameStatsBar(stats: stats),
            ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(FrameStatsBar));
      final places = [
        for (final text in tester.widgetList(find.byType(SteadyText)))
          tester.getRect(find.byWidget(text)),
      ];

      for (final us in [100, 99999]) {
        stats.add([for (var i = 0; i < FrameStats.window; i++) frame(i, us)]);
        await tester.pump();
        expect(tester.getSize(find.byType(FrameStatsBar)), size);
        expect([
          for (final text in tester.widgetList(find.byType(SteadyText)))
            tester.getRect(find.byWidget(text)),
        ], places);
      }
      expect(
        find.text("180 of 180 frames late (over 16.7 ms)"),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
