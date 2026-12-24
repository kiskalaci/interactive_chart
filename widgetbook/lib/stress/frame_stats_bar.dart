import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:interactive_chart_widgetbook/color_palette.dart";
import "package:interactive_chart_widgetbook/stress/frame_stats.dart";
import "package:interactive_chart_widgetbook/stress/steady_text.dart";
import "package:material_ui/material_ui.dart";

/// Shows [stats] as numbers and as a small graph with one bar per frame. The
/// numbers keep their place whatever they are, so what is below never moves.
class FrameStatsBar extends StatelessWidget {
  const FrameStatsBar({required this.stats, super.key});

  final FrameStats stats;

  static const _graphSize = Size(180, 32);
  static const _widestTimes = "88.8 ms (worst 888.8)";

  static String _averageAndWorst(List<double> times) {
    if (times.isEmpty) {
      return "–";
    }
    final average = times.reduce((a, b) => a + b) / times.length;
    final worst = times.reduce(math.max);
    return "${average.toStringAsFixed(1)} ms "
        "(worst ${worst.toStringAsFixed(1)})";
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: stats,
    builder: (context, _) {
      final colors = ColorPalette.of(context);
      final build = stats.buildMs;
      final raster = stats.rasterMs;
      final budget = "(over ${stats.budgetMs.toStringAsFixed(1)} ms)";
      return Wrap(
        spacing: 16,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SteadyText(
            "${stats.fps?.round() ?? "–"} fps",
            widest: "888 fps",
            style: Theme.of(context).textTheme.titleLarge,
          ),
          CustomPaint(
            size: _graphSize,
            painter: _FramesPainter(
              build: build,
              raster: raster,
              budgetMs: stats.budgetMs,
              colors: colors,
            ),
          ),
          SteadyText(
            "UI ${_averageAndWorst(build)}",
            widest: "UI $_widestTimes",
          ),
          SteadyText(
            "Raster ${_averageAndWorst(raster)}",
            widest: "Raster $_widestTimes",
          ),
          SteadyText(
            "${stats.late} of ${build.length} frames late $budget",
            widest: "888 of 888 frames late $budget",
          ),
          if (kDebugMode)
            Text(
              "Debug build: run with --profile or --release for real numbers",
              style: TextStyle(color: colors.red),
            ),
        ],
      );
    },
  );
}

/// One bar per frame, as high as its slower thread took: green within the
/// budget, red beyond it. The line across marks the budget.
class _FramesPainter extends CustomPainter {
  const _FramesPainter({
    required this.build,
    required this.raster,
    required this.budgetMs,
    required this.colors,
  });

  final List<double> build;
  final List<double> raster;
  final double budgetMs;
  final ColorPalette colors;

  /// The graph is this many budgets high; slower frames are cut off.
  static const _budgetsHigh = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width / FrameStats.window;
    final perMs = size.height / (budgetMs * _budgetsHigh);
    // The newest frame is at the right.
    final left = size.width - build.length * barWidth;
    final paint = Paint();
    for (var i = 0; i < build.length; i++) {
      final ms = math.max(build[i], raster[i]);
      final height = math.min(size.height, ms * perMs);
      canvas.drawRect(
        Rect.fromLTWH(
          left + i * barWidth,
          size.height - height,
          barWidth,
          height,
        ),
        paint..color = ms > budgetMs ? colors.red : colors.green,
      );
    }
    final y = size.height - budgetMs * perMs;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      paint..color = colors.blue,
    );
  }

  // Only built anew when there are new timings.
  @override
  bool shouldRepaint(_FramesPainter oldDelegate) => true;
}
