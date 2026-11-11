import "package:flutter/animation.dart";
import "package:flutter/foundation.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/typedefs/index_range.dart";

/// R-API-6 (subset): programmatic read/write access to visible range, zoom,
/// autoscale and highlighted index, plus "jump to latest". Attached to the
/// widget's internal [InteractiveChartContext] once the widget mounts.
class InteractiveChartController extends ChangeNotifier {
  InteractiveChartContext? _ctx;

  void attach(InteractiveChartContext ctx) {
    if (_ctx == ctx) {
      return;
    }
    _ctx?.removeListener(notifyListeners);
    _ctx = ctx;
    ctx.addListener(notifyListeners);
  }

  /// Detaches from [ctx], if this controller is attached to it, so it stops
  /// receiving the chart's events and can be reused with another chart.
  /// Called by the chart when it is replaced or disposed.
  void detach(InteractiveChartContext ctx) {
    if (_ctx != ctx) {
      return;
    }
    ctx.removeListener(notifyListeners);
    _ctx = null;
  }

  bool get isAttached => _ctx != null;

  IndexRange get visibleRange =>
      _ctx == null ? (0, 0) : (_ctx!.visibleStart, _ctx!.visibleEnd);

  double get slotExtent => _ctx?.slotExtent ?? 0;

  bool get autoscale => _ctx?.autoscale ?? true;

  int? get highlightedIndex => _ctx?.highlightedIndex;

  // ignore: avoid_positional_boolean_parameters
  void setAutoscale(bool value) => _ctx?.setAutoscale(value);

  /// Scrolls to the newest data (R-SCROLL-5's manual counterpart: "jump to
  /// latest"). If [slotExtent] is given, zoom is reset to it as well.
  void jumpToLatest({double? slotExtent}) {
    final ctx = _ctx;
    if (ctx == null) {
      return;
    }
    if (slotExtent == null) {
      ctx.jumpTo(ctx.contentExtent - ctx.viewportWidth);
    } else {
      final clamped = slotExtent.clamp(ctx.minSlotExtent, ctx.maxSlotExtent);
      ctx.setSlotExtentAndScroll(
        clamped,
        ctx.slotCount * clamped - ctx.viewportWidth,
      );
    }
    // Stay against the right edge if the viewport narrows afterwards (for
    // example when the value-axis gutter grows for the new range).
    ctx.pinTo(() => ctx.contentExtent - ctx.viewportWidth);
  }

  /// Scrolls to the oldest data, against the left edge.
  void jumpToStart() {
    final ctx = _ctx;
    if (ctx == null) {
      return;
    }
    ctx.jumpTo(ctx.minScrollOffset);
  }

  /// Glides to the newest data over [duration] along [curve], then stays
  /// against the right edge like [jumpToLatest]. Touching the chart, or any
  /// other move of the view, interrupts it where it is. The returned future
  /// completes when the glide has ended, interrupted or not. Without a
  /// mounted chart it does nothing; with a zero [duration] it jumps.
  Future<void> animateToLatest({
    Duration duration = const Duration(milliseconds: 350),
    Curve curve = Curves.easeOutCubic,
  }) async {
    final ctx = _ctx;
    if (ctx == null) {
      return;
    }
    final animator = ctx.scrollAnimator;
    if (animator == null || duration == Duration.zero) {
      jumpToLatest();
      return;
    }
    final arrived = await animator(
      ctx.contentExtent - ctx.viewportWidth,
      duration,
      curve,
    );
    if (arrived && _ctx == ctx) {
      ctx.pinTo(() => ctx.contentExtent - ctx.viewportWidth);
    }
  }

  void clearHighlight() => _ctx?.setHighlighted(null);

  @override
  void dispose() {
    _ctx?.removeListener(notifyListeners);
    super.dispose();
  }
}
