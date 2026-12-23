import "dart:math" as math;

import "package:flutter/gestures.dart";
import "package:interactive_chart/src/chart_context.dart";

/// Turns drags and pinches on the viewport into pans and zooms.
///
/// A scale gesture is measured from where it started, not from its last
/// update, so a pan combined with a pinch never drifts. The raw pointer events
/// tell it where a finger first touched, which the scale gesture itself only
/// reports once the finger has moved past Flutter's slop.
class PanZoomGesture {
  PanZoomGesture(this.ctx);

  final InteractiveChartContext ctx;

  /// Where the scale gesture in progress started, or null between gestures.
  _Start? _start;

  /// Where the most recent single pointer went down. A one-finger drag starts
  /// from here rather than from where Flutter's slop ends, so the chart
  /// follows the finger from the first pixel.
  Offset? _firstDownPosition;

  /// Pointers currently down on the viewport.
  int _activePointers = 0;

  /// Whether a second pointer has joined since the first one went down. The
  /// scale gesture restarts when a finger is added or lifted, and after that
  /// the touch-down position is no longer where the remaining finger is.
  bool _multiTouchSinceFirstDown = false;

  /// What the current gesture is made with, which decides if it can glide.
  PointerDeviceKind? _kind;

  /// Whether the current gesture is a plain pan so far: it moved the chart,
  /// and neither zoomed it nor dragged the crosshair.
  bool _isPlainPan = false;

  /// How much vertical movement has already been applied to the value extent.
  double _appliedDy = 0;

  /// Whether the current drag has moved far enough vertically to pan the
  /// value axis. Until then a drag only scrolls (and zooms) horizontally, so
  /// the small vertical wobble of a horizontal swipe cannot switch autoscale
  /// off. Once engaged it stays engaged until the gesture ends.
  bool _verticalPanEngaged = false;

  /// Vertical travel must also reach this fraction of the horizontal travel,
  /// so a long horizontal swipe that drifts a little still counts as
  /// horizontal. 0.5 is a drag steeper than about 27 degrees.
  static const _verticalPanDominance = 0.5;

  // --- raw pointers -------------------------------------------------------

  void pointerDown(PointerDownEvent event) {
    _activePointers++;
    _kind = event.kind;
    _multiTouchSinceFirstDown = _activePointers > 1;
    if (!_multiTouchSinceFirstDown) {
      _firstDownPosition = event.localPosition;
    }
  }

  /// A pointer was lifted or cancelled.
  void pointerGone() => _activePointers = math.max(0, _activePointers - 1);

  void trackpadStart(PointerPanZoomStartEvent event) {
    _kind = event.kind;
    _multiTouchSinceFirstDown = false;
  }

  // --- the scale gesture --------------------------------------------------

  void start(ScaleStartDetails details) {
    // A lone finger's recorded touch-down is the focal point the gesture
    // started from, before the slop was crossed. It is only valid for a
    // gesture that has been a single pointer throughout: once a pinch has
    // happened, the finger left on screen has moved on, and the live focal
    // point is the right one.
    final downPosition = details.pointerCount == 1 && !_multiTouchSinceFirstDown
        ? _firstDownPosition
        : null;
    final focal = downPosition ?? details.localFocalPoint;
    _start = _Start(
      focal: focal,
      slotExtent: ctx.slotExtent,
      indexAtFocal: ctx.fractionalIndexAtViewportX(focal.dx),
      prependedSlots: ctx.prependedSlots,
    );
    _appliedDy = 0;
    _verticalPanEngaged = false;
    _isPlainPan = false;
  }

  void update(
    ScaleUpdateDetails details, {
    required bool panEnabled,
    required bool zoomEnabled,
    required double verticalPanThreshold,
  }) {
    final start = _start;
    if (start == null) {
      return;
    }
    final newSlotExtent = zoomEnabled
        ? ctx.clampSlotExtent(start.slotExtent * details.scale)
        : start.slotExtent;

    // With panning on, the content under the gesture's start focal point
    // follows the fingers. With panning off, a zoom stays anchored at the
    // *start* focal point, so a one-finger drag (scale 1) cannot scroll.
    final focalX = panEnabled ? details.localFocalPoint.dx : start.focal.dx;
    // Older data landing mid-gesture gives the content under the focal point
    // a higher index. Without following it, the view would snap back.
    final indexAtFocal =
        start.indexAtFocal + (ctx.prependedSlots - start.prependedSlots);
    ctx.setSlotExtentAndScroll(
      newSlotExtent,
      indexAtFocal * newSlotExtent - focalX,
    );
    _isPlainPan = panEnabled && newSlotExtent == start.slotExtent;

    if (panEnabled) {
      _panValue(details.localFocalPoint - start.focal, verticalPanThreshold);
    }
  }

  /// Pans the value axis to follow [travel], the movement since the gesture's
  /// start, once it is deliberately vertical.
  void _panValue(Offset travel, double threshold) {
    final dy = travel.dy;
    if (!_verticalPanEngaged) {
      if (dy.abs() <
          math.max(threshold, travel.dx.abs() * _verticalPanDominance)) {
        return;
      }
      _verticalPanEngaged = true;
      // The first stretch, up to the minimum, is not applied: the pan starts
      // smoothly instead of jumping to catch up. Anything beyond it (a fast
      // flick can cover a lot in one update) is.
      _appliedDy = dy.sign * math.min(dy.abs(), threshold);
    }
    ctx.panValueByPixels(dy - _appliedDy);
    _appliedDy = dy;
  }

  /// The gesture moved something other than the chart, so it is no longer a
  /// plain pan.
  void ignoreUpdate() => _isPlainPan = false;

  /// Ends the gesture. Returns the horizontal speed the chart was let go at if
  /// it should glide on, or null.
  double? end(ScaleEndDetails details) {
    // A finger lifted from a pinch ends a gesture too, and the ones left
    // start the next: only the last one to go can throw the chart.
    final glides =
        _isPlainPan &&
        details.pointerCount == 0 &&
        !_multiTouchSinceFirstDown &&
        _kind != PointerDeviceKind.mouse;
    _start = null;
    _verticalPanEngaged = false;
    _isPlainPan = false;
    return glides ? details.velocity.pixelsPerSecond.dx : null;
  }
}

/// The chart as it was when a gesture started.
class _Start {
  const _Start({
    required this.focal,
    required this.slotExtent,
    required this.indexAtFocal,
    required this.prependedSlots,
  });

  final Offset focal;
  final double slotExtent;

  /// The fractional slot index under [focal].
  final double indexAtFocal;

  /// [InteractiveChartContext.prependedSlots] at the start.
  final int prependedSlots;
}
