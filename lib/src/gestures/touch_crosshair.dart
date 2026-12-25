import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";

/// Places the crosshair by touch: a tap puts it down; a long press shows it
/// and then follows the finger until release.
///
/// This uses raw pointer events rather than gesture recognisers on purpose: a
/// recogniser that is hit everywhere joins every touch's gesture arena and
/// delays pan and pinch recognition by a touch slop. While the crosshair is
/// being dragged ([isDragging]), pan and zoom updates are ignored instead.
class TouchCrosshair {
  TouchCrosshair({required this.onPlace, required this.onClear});

  /// Puts the crosshair at a position in the viewport.
  final ValueChanged<Offset> onPlace;
  final VoidCallback onClear;

  Timer? _longPressTimer;

  /// The first touch, from when it goes down until it lifts or a second finger
  /// joins.
  PointerDownEvent? _down;

  /// The touches that are down.
  final _touches = <int>{};

  /// The long press has been recognised, and the crosshair follows the finger.
  bool get isDragging => _isDragging;
  bool _isDragging = false;

  void pointerDown(PointerDownEvent event) {
    if (event.kind == PointerDeviceKind.mouse) {
      return;
    }
    _touches.add(event.pointer);
    if (_touches.length > 1) {
      // Another finger: this is a pinch, not a crosshair gesture. It stays one
      // until all are lifted, also when a finger is put down again.
      if (_down != null) {
        _end(clear: true);
      }
      return;
    }
    _down = event;
    _longPressTimer = Timer(kLongPressTimeout, () {
      _isDragging = true;
      onPlace(event.localPosition);
    });
  }

  void pointerMove(PointerMoveEvent event) {
    final down = _down;
    if (down == null || event.pointer != down.pointer) {
      return;
    }
    if (_isDragging) {
      onPlace(event.localPosition);
    } else if (_hasMoved(down, event)) {
      _cancelLongPress(); // it is a drag, not a long press
    }
  }

  /// [canTap] is false for a touch that already did something else.
  void pointerUp(PointerUpEvent event, {required bool canTap}) {
    _touches.remove(event.pointer);
    final down = _down;
    if (down == null || event.pointer != down.pointer) {
      return;
    }
    final wasDragging = _isDragging;
    final quick = event.timeStamp - down.timeStamp < kLongPressTimeout;
    _end(clear: wasDragging);
    if (canTap && !wasDragging && quick && !_hasMoved(down, event)) {
      onPlace(event.localPosition);
    }
  }

  void pointerCancel(PointerCancelEvent event) {
    _touches.remove(event.pointer);
    if (event.pointer == _down?.pointer) {
      _end(clear: _isDragging);
    }
  }

  /// Forgets a touch that could still become a tap or a long press. One that
  /// is dragging already goes on until it lifts, so that it does not turn into
  /// a pan halfway.
  void cancelPending() {
    if (!_isDragging) {
      _end(clear: false);
    }
  }

  bool _hasMoved(PointerDownEvent down, PointerEvent now) =>
      (now.localPosition - down.localPosition).distance > kTouchSlop;

  void _end({required bool clear}) {
    _cancelLongPress();
    _down = null;
    _isDragging = false;
    if (clear) {
      onClear();
    }
  }

  void _cancelLongPress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  void dispose() => _cancelLongPress();
}
