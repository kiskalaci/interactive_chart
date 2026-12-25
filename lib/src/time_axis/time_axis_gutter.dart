import "dart:math" as math;

import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/gestures/pointer_signal.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/time_axis/time_axis.dart";
import "package:interactive_chart/src/time_axis/time_axis_config.dart";
import "package:interactive_chart/src/widgets/axis_overlays.dart";

/// The time axis: its labels, what the layers draw on it, and zooming x.
///
/// Zooming here is TradingView-style (R-ZOOM-2, R-SCROLL-6..8): scrolling or dragging
/// zooms x (time).
/// Each event re-anchors on the pointer's *current* position against the
/// *current* context state (like the main viewport's wheel zoom), so there is
/// no gesture-start bookkeeping and no drift across many events.
class TimeAxisGutter<T> extends StatelessWidget {
  const TimeAxisGutter({
    required this.config,
    required this.size,
    required this.zoomEnabled,
    required this.layers,
    required this.ctx,
    required this.data,
    super.key,
  });

  final TimeAxisConfig config;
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
          child: TimeAxisView(ctx: ctx, config: config),
        ),
        ...axisOverlays(
          layers: layers,
          ctx: ctx,
          build: (layer) =>
              layer.buildTimeAxisOverlay(size: size, ctx: ctx, data: data),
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
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: _onDragUpdate,
                child: content,
              ),
            ),
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && event.scrollDelta.dy != 0) {
      takePointerSignal(
        event,
        () => ctx.zoomAt(
          event.localPosition.dx,
          math.exp(-event.scrollDelta.dy * 0.0015),
        ),
      );
    } else if (event is PointerScaleEvent) {
      takePointerSignal(
        event,
        () => ctx.zoomAt(event.localPosition.dx, event.scale),
      );
    }
  }

  void _onDragUpdate(DragUpdateDetails details) =>
      ctx.zoomAt(details.localPosition.dx, math.exp(details.delta.dx * 0.008));
}
