import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";

/// The chart's layers on top of each other, filling the viewport.
///
/// Each is in its own repaint boundary, so repainting one (the crosshair, say)
/// does not repaint the others. A layer that reads the highlight is rebuilt on
/// its own whenever the highlight changes.
class LayerStack<T> extends StatelessWidget {
  const LayerStack({
    required this.layers,
    required this.size,
    required this.ctx,
    required this.data,
    super.key,
  });

  final List<ChartLayer<T>> layers;
  final Size size;
  final InteractiveChartContext ctx;
  final List<T> data;

  @override
  Widget build(BuildContext context) =>
      Stack(children: [for (final layer in layers) _positioned(layer)]);

  Widget _positioned(ChartLayer<T> layer) {
    final changes = crosshairChangesFor(layer, ctx);
    return Positioned.fill(
      child: RepaintBoundary(
        child: changes == null
            ? _content(layer)
            : ListenableBuilder(
                listenable: changes,
                builder: (context, _) => _content(layer),
              ),
      ),
    );
  }

  Widget _content(ChartLayer<T> layer) =>
      layer.build(size: size, ctx: ctx, data: data);
}

/// What to rebuild [layer] on as the crosshair moves, or null if it does not
/// follow the crosshair.
Listenable? crosshairChangesFor(
  ChartLayer<Object?> layer,
  InteractiveChartContext ctx,
) {
  if (layer.dependsOnPointer) {
    return Listenable.merge([ctx.highlightChanges, ctx.pointerChanges]);
  }
  return layer.dependsOnHighlight ? ctx.highlightChanges : null;
}
