import "package:flutter/foundation.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/typedefs/index_range.dart";

/// R-API-6 (subset): programmatic read/write access to visible range, zoom,
/// autoscale and highlighted index, plus "jump to latest". Attached to the
/// widget's internal [InteractiveChartContext] once the widget mounts.
class InteractiveChartController extends ChangeNotifier {
  InteractiveChartContext? _ctx;

  // ignore: saropa_lints/require_notify_listeners -- runs during build
  void attach(InteractiveChartContext ctx) {
    if (_ctx == ctx) {
      return;
    }
    _stopListening();
    _ctx = ctx;
    ctx.addListener(notifyListeners);
    ctx.rangeChanges.addListener(notifyListeners);
  }

  // ignore: saropa_lints/require_notify_listeners -- nothing changed
  void _stopListening() {
    _ctx?.removeListener(notifyListeners);
    _ctx?.rangeChanges.removeListener(notifyListeners);
  }

  /// Detaches from [ctx], if this controller is attached to it, so it stops
  /// receiving the chart's events and can be reused with another chart.
  /// Called by the chart when it is replaced or disposed.
  // ignore: saropa_lints/require_notify_listeners -- runs during teardown
  void detach(InteractiveChartContext ctx) {
    if (_ctx != ctx) {
      return;
    }
    _stopListening();
    _ctx = null;
  }

  bool get isAttached => _ctx != null;

  /// The range of data that is in view, from the first index up to but not
  /// including the second. Listeners are told when it changes, also by new data
  /// or another size of the chart.
  IndexRange get visibleRange =>
      _ctx == null ? (0, 0) : (_ctx!.visibleStart, _ctx!.visibleEnd);

  double get slotExtent => _ctx?.slotExtent ?? 0;

  bool get autoscale => _ctx?.autoscale ?? true;

  int? get highlightedIndex => _ctx?.highlightedIndex;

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

  void clearHighlight() => _ctx?.setHighlighted(null);

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }
}
