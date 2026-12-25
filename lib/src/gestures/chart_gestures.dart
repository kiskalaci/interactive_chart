import "dart:math" as math;

import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/gestures/momentum_pan.dart";
import "package:interactive_chart/src/gestures/pan_zoom_gesture.dart";
import "package:interactive_chart/src/gestures/touch_crosshair.dart";
import "package:interactive_chart/src/gestures/pointer_signal.dart";
import "package:interactive_chart/src/web/scroll_guard.dart";

/// Everything a pointer can do on the viewport: panning, zooming, gliding on
/// and moving the crosshair.
///
/// Each interaction keeps its own state in its own class; this widget feeds
/// them the pointer events and settles which one a touch is for. They act on
/// [ctx], which tells the chart to rebuild. State that only matters here
/// rebuilds this widget alone, and [child] not at all.
class ChartGestures extends StatefulWidget {
  const ChartGestures({
    required this.ctx,
    required this.projectedTimeAt,
    required this.panEnabled,
    required this.momentumEnabled,
    required this.zoomEnabled,
    required this.crosshairEnabled,
    required this.verticalPanThreshold,
    required this.child,
    super.key,
  });

  /// Stays the same for as long as the chart exists.
  final InteractiveChartContext ctx;

  /// The time of a slot past the end of the data, null for one with a datum.
  final DateTime? Function(int index) projectedTimeAt;
  final bool panEnabled;
  final bool momentumEnabled;
  final bool zoomEnabled;
  final bool crosshairEnabled;
  final double verticalPanThreshold;

  /// The layers.
  final Widget child;

  @override
  State<ChartGestures> createState() => _ChartGesturesState();
}

class _ChartGesturesState extends State<ChartGestures>
    with SingleTickerProviderStateMixin {
  late final PanZoomGesture _panZoom;
  late final MomentumPan _momentum;
  late final TouchCrosshair _touchCrosshair;
  late final ScrollGuard _scrollGuard;

  /// Where the mouse is over the viewport, if it is.
  Offset? _hoverPosition;

  /// Whether the touch in progress began by stopping a glide. It must not
  /// count as a tap.
  bool _touchStoppedMomentum = false;

  InteractiveChartContext get _ctx => widget.ctx;

  @override
  void initState() {
    super.initState();
    _panZoom = PanZoomGesture(_ctx);
    _momentum = MomentumPan(
      vsync: this,
      ctx: _ctx,
      isAllowed: () => widget.panEnabled && widget.momentumEnabled,
      // Rebuilt so the layers take taps again, or stop taking them.
      onActiveChanged: () => setState(() {}),
    );
    _touchCrosshair = TouchCrosshair(
      onPlace: _placeCrosshair,
      onClear: _clearCrosshair,
    );
    _ctx.viewChanges.addListener(_onViewChanged);
    // Prevents the browser's native "swipe to navigate back/forward" for
    // horizontal trackpad scroll while the pointer is over the chart —
    // otherwise panning with a trackpad can kick the user off the page.
    // No-op outside of a web build.
    _scrollGuard = ScrollGuard(_bounds);
  }

  @override
  void didUpdateWidget(ChartGestures oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.crosshairEnabled && oldWidget.crosshairEnabled) {
      // The chart itself removes the crosshair that is there.
      _hoverPosition = null;
      _touchCrosshair.cancelPending();
    }
  }

  @override
  void dispose() {
    _scrollGuard.dispose();
    _ctx.viewChanges.removeListener(_onViewChanged);
    _touchCrosshair.dispose();
    _momentum.dispose();
    super.dispose();
  }

  /// Where the viewport is on the screen.
  Rect? _bounds() {
    final renderObject = mounted ? context.findRenderObject() : null;
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  // --- crosshair ----------------------------------------------------------

  void _onViewChanged() {
    // A still mouse is over another slot once the view has moved under it.
    final hover = _hoverPosition;
    if (hover != null) {
      _placeCrosshair(hover);
    }
  }

  void _placeCrosshair(Offset position) {
    if (!widget.crosshairEnabled) {
      return;
    }
    final index = _ctx.indexAtViewportX(position.dx);
    if (index < 0) {
      _clearCrosshair();
      return;
    }
    _ctx.setHighlighted(
      index,
      projectedTime: widget.projectedTimeAt(index),
      pointer: position,
    );
  }

  void _clearCrosshair() => _ctx.setHighlighted(null);

  void _onHover(PointerHoverEvent event) {
    _hoverPosition = event.localPosition;
    _placeCrosshair(event.localPosition);
  }

  void _onHoverExit(PointerExitEvent _) {
    _hoverPosition = null;
    _clearCrosshair();
  }

  // --- raw pointers -------------------------------------------------------
  //
  // Events of a touch that began before the chart was removed still arrive
  // afterwards, hence the `mounted` checks.

  void _onPointerDown(PointerDownEvent event) {
    if (!mounted) {
      return;
    }
    _touchStoppedMomentum = _momentum.isActive;
    _momentum.stop();
    _panZoom.pointerDown(event);
    if (widget.crosshairEnabled) {
      _touchCrosshair.pointerDown(event);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (mounted) {
      _touchCrosshair.pointerMove(event);
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _panZoom.pointerGone();
    if (mounted) {
      _touchCrosshair.pointerUp(event, canTap: !_touchStoppedMomentum);
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _panZoom.pointerGone();
    if (mounted) {
      _touchCrosshair.pointerCancel(event);
    }
  }

  void _onTrackpadStart(PointerPanZoomStartEvent event) {
    _panZoom.trackpadStart(event);
    _momentum.stop();
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollInertiaCancelEvent) {
      _momentum.stop(); // fingers put back on the trackpad
    }
    if (_ctx.isClaimed(event)) {
      return;
    }
    if (event is PointerScaleEvent && widget.zoomEnabled) {
      // A browser's trackpad pinch, or its wheel with Ctrl held. Elsewhere a
      // pinch comes as a scale gesture.
      takePointerSignal(event, () {
        _momentum.stop();
        _ctx.zoomAt(event.localPosition.dx, event.scale);
      });
    }
    if (event is! PointerScrollEvent) {
      return;
    }
    final dx = event.scrollDelta.dx;
    final dy = event.scrollDelta.dy;
    // TradingView-style: a vertical-dominant wheel/trackpad scroll zooms x,
    // anchored at the pointer — this is the primary way to zoom, no modifier
    // needed. A horizontal-dominant scroll (trackpad, or shift+wheel) pans x
    // instead; vertical panning stays drag-only (see PanZoomGesture).
    if (widget.zoomEnabled && dy != 0 && dy.abs() >= dx.abs()) {
      takePointerSignal(event, () {
        _momentum.stop();
        _ctx.zoomAt(event.localPosition.dx, math.exp(-dy * 0.0015));
      });
      return;
    }
    // Zoom disabled, or a horizontal-dominant scroll: pan instead, falling
    // back to `dy` for mice with no horizontal scroll axis. At its end the
    // chart lets the page have the scroll, as nested scrollables do.
    final delta = dx != 0 ? dx : dy;
    if (widget.panEnabled && _ctx.canPanBy(delta)) {
      takePointerSignal(event, () {
        _momentum.stop();
        _ctx.panBy(delta);
      });
    }
  }

  // --- pan and zoom -------------------------------------------------------

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_touchCrosshair.isDragging) {
      _panZoom.ignoreUpdate();
      return; // the finger is dragging the crosshair, not the chart
    }
    _panZoom.update(
      details,
      panEnabled: widget.panEnabled,
      zoomEnabled: widget.zoomEnabled,
      verticalPanThreshold: widget.verticalPanThreshold,
    );
  }

  void _onScaleEnd(ScaleEndDetails details) {
    final velocity = _panZoom.end(details);
    if (velocity != null) {
      _momentum.start(velocity);
    }
  }

  @override
  Widget build(BuildContext context) {
    // While the chart glides, a touch stops it and is not meant for whatever
    // happens to pass under the finger, as in any Flutter scrollable.
    Widget child = IgnorePointer(
      ignoring: _momentum.isActive,
      child: widget.child,
    );
    if (widget.crosshairEnabled) {
      // ignore: saropa_lints/avoid_hover_only -- Listener below handles touch
      child = MouseRegion(
        onHover: _onHover,
        onExit: _onHoverExit,
        child: child,
      );
    }
    final movesView = widget.panEnabled || widget.zoomEnabled;
    return Listener(
      onPointerSignal: _onPointerSignal,
      onPointerDown: _onPointerDown,
      onPointerPanZoomStart: _onTrackpadStart,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: GestureDetector(
        // Opaque so pan and zoom work anywhere in the viewport. The default
        // defers to the children, which left empty space dead whenever the
        // crosshair's mouse region (itself always hit) was not present.
        behavior: HitTestBehavior.opaque,
        onScaleStart: movesView ? _panZoom.start : null,
        onScaleUpdate: movesView ? _onScaleUpdate : null,
        onScaleEnd: movesView ? _onScaleEnd : null,
        child: child,
      ),
    );
  }
}
