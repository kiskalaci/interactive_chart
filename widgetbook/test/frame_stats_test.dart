import "dart:ui" show FrameTiming;

import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart_widgetbook/stress/frame_stats.dart";

void main() {
  /// Frame [index] of a steady 100 fps, with the given times per thread.
  FrameTiming frame(int index, {int buildUs = 1000, int rasterUs = 2000}) {
    final start = index * 10000;
    return FrameTiming(
      vsyncStart: start,
      buildStart: start,
      buildFinish: start + buildUs,
      rasterStart: start + buildUs,
      rasterFinish: start + buildUs + rasterUs,
      rasterFinishWallTime: start + buildUs + rasterUs,
    );
  }

  testWidgets("reports the rate and the times of the frames", (_) async {
    final stats = FrameStats();
    addTearDown(stats.dispose);
    expect(stats.fps, isNull);

    var notified = 0;
    stats
      ..addListener(() => notified++)
      ..add([for (var i = 0; i < 11; i++) frame(i)]);
    expect(notified, 1);
    expect(stats.fps, closeTo(100, 0.001));
    expect(stats.buildMs, everyElement(1));
    expect(stats.rasterMs, everyElement(2));
    expect(stats.late, 0);
  });

  testWidgets("counts a frame as late when either thread is over budget", (
    _,
  ) async {
    final stats = FrameStats();
    addTearDown(stats.dispose);
    final over = (stats.budgetMs * 1000).ceil() + 1;
    stats.add([frame(0), frame(1, buildUs: over), frame(2, rasterUs: over)]);
    expect(stats.late, 2);
  });

  testWidgets("keeps the newest frames only", (_) async {
    final stats = FrameStats();
    addTearDown(stats.dispose);
    stats
      ..add([frame(0, buildUs: 9000)])
      ..add([for (var i = 1; i <= FrameStats.window; i++) frame(i)]);
    expect(stats.buildMs, hasLength(FrameStats.window));
    expect(stats.buildMs, everyElement(1));
  });
}
