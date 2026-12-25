import "dart:js_interop";

import "package:flutter/rendering.dart";
import "package:interactive_chart/src/web/scroll_guard.dart";
import "package:web/web.dart" as web;

class ScrollGuardImpl implements ScrollGuard {
  ScrollGuardImpl(this._getBounds) {
    _listener = ((web.WheelEvent wheel) {
      if (wheel.deltaX == 0) {
        return;
      }
      final bounds = _getBounds();
      if (bounds == null) {
        return;
      }
      if (bounds.contains(
        Offset(wheel.clientX.toDouble(), wheel.clientY.toDouble()),
      )) {
        wheel.preventDefault();
      }
    }).toJS;

    // Capture phase + non-passive: runs before, and is allowed to cancel,
    // the browser's own back/forward-swipe handling for this wheel event.
    web.window.addEventListener(
      "wheel",
      _listener,
      web.AddEventListenerOptions(passive: false, capture: true),
    );
  }

  final Rect? Function() _getBounds;
  late final JSFunction _listener;

  @override
  void dispose() {
    // Without the same `capture` as when it was added, the browser does not
    // find the listener and keeps it.
    web.window.removeEventListener(
      "wheel",
      _listener,
      web.EventListenerOptions(capture: true),
    );
  }
}
