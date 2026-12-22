import "package:flutter/rendering.dart";
import "package:interactive_chart/src/web/scroll_guard.dart";

class ScrollGuardImpl implements ScrollGuard {
  // ignore: avoid_unused_constructor_parameters, saropa_lints/avoid_unused_constructor_parameters_skip_private -- must match the web one
  ScrollGuardImpl(Rect? Function() getBounds);

  @override
  void dispose() {}
}
