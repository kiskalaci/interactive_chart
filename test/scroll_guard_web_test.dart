// The scroll guard's listener on the page. Only a browser has one:
//
//   flutter test --platform chrome test/scroll_guard_web_test.dart
@TestOn("browser")
library;

import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/src/web/scroll_guard.dart";
import "package:web/web.dart" as web;

/// Scrolls sideways at (5, 5). Whether the browser may still navigate.
bool _swipe() => web.window.dispatchEvent(
  web.WheelEvent(
    "wheel",
    web.WheelEventInit(deltaX: 10, clientX: 5, clientY: 5, cancelable: true),
  ),
);

void main() {
  test("the guard stops listening once it is disposed", () {
    var asked = 0;
    final guard = ScrollGuard(() {
      asked++;
      return const Rect.fromLTWH(0, 0, 100, 100);
    });
    expect(_swipe(), isFalse);
    expect(asked, 1);

    guard.dispose();
    expect(_swipe(), isTrue);
    expect(asked, 1);
  });
}
