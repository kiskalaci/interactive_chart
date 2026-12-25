import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";

/// Runs [onScroll] for a wheel [event], unless a widget further in took it
/// already, and keeps everything around the chart from using it too, such as
/// the page the chart is on. Only for an event the chart has a use for: any
/// other must be left to the page.
void takeWheelScroll(PointerScrollEvent event, VoidCallback onScroll) =>
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      // In a browser, the page around the Flutter view must not scroll either.
      event.respond(allowPlatformDefault: false);
      onScroll();
    });
