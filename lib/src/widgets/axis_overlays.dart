import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/widgets/layer_stack.dart";

/// The layers' overlays on one axis gutter. A layer that follows the crosshair
/// keeps its place even while it draws nothing, so that it can draw later
/// without the chart being rebuilt.
List<Widget> axisOverlays<T>({
  required List<ChartLayer<T>> layers,
  required InteractiveChartContext ctx,
  required Widget? Function(ChartLayer<T> layer) build,
}) => [
  for (final layer in layers)
    if (crosshairChangesFor(layer, ctx) case final changes?)
      Positioned.fill(
        child: RepaintBoundary(
          child: ListenableBuilder(
            listenable: changes,
            builder: (context, _) => build(layer) ?? const SizedBox.shrink(),
          ),
        ),
      )
    else if (build(layer) case final overlay?)
      Positioned.fill(child: overlay),
];
