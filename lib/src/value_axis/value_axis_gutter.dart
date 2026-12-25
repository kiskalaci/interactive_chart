import "dart:math" as math;

import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/gestures/pointer_signal.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/value_axis/value_axis.dart";
import "package:interactive_chart/src/value_axis/value_axis_config.dart";
import "package:interactive_chart/src/widgets/axis_overlays.dart";

/// The value axis: its labels, what the layers draw on it, and zooming y.
///
/// Zooming here is TradingView-style (R-ZOOM-2, R-SCROLL-6..8): scrolling or dragging
/// zooms y (value) and switches autoscale off; a double tap restores it.
/// Each event re-anchors on the pointer's *current* position against the
/// *current* context state (like the main viewport's wheel zoom), so there is
/// no gesture-start bookkeeping and no drift across many events.
class ValueAxisGutter<T> extends StatelessWidget {
  const ValueAxisGutter({
    required this.config,
    required this.size,
    required this.zoomEnabled,
    required this.layers,
    required this.ctx,
    required this.data,
    super.key,
  });

  final ValueAxisConfig config;
  final Size size;
  final bool zoomEnabled;
  final List<ChartLayer<T>> layers;
  final InteractiveChartContext ctx;
  final List<T> data;

  @override
  Widget build(BuildContext context) {
    final content = Stack(
      children: [
        Positioned.fill(
          child: ValueAxisView(ctx: ctx, config: config),
        ),
        ...axisOverlays(
          layers: layers,
          ctx: ctx,
          build: (layer) =>
              layer.buildValueAxisOverlay(size: size, ctx: ctx, data: data),
        ),
      ],
    );
    return SizedBox.fromSize(
      size: size,
      child: !zoomEnabled
          ? content
          : Listener(
              behavior: HitTestBehavior.opaque,
              onPointerSignal: _onPointerSignal,
              // ignore: saropa_lints/avoid_gesture_only_interactions -- drag zoom is pointer only
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: _onDragUpdate,
                onDoubleTap: () => ctx.setAutoscale(true),
                child: content,
              ),
            ),
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && event.scrollDelta.dy != 0) {
      takePointerSignal(
        event,
        () => _zoomAt(
          event.localPosition.dy,
          math.exp(event.scrollDelta.dy * 0.0015),
        ),
      );
    } else if (event is PointerScaleEvent) {
      takePointerSignal(
        event,
        () => _zoomAt(event.localPosition.dy, 1 / event.scale),
      );
    }
  }

  void _onDragUpdate(DragUpdateDetails details) =>
      _zoomAt(details.localPosition.dy, math.exp(-details.delta.dy * 0.008));

  void _zoomAt(double focalY, double factor) =>
      ctx.zoomValueExtent(factor, ctx.valueOfViewportY(focalY));
}
