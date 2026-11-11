// Smoke test: every widgetbook use case opens, lays out and settles without
// an exception, at a phone and a desktop size.
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:interactive_chart/candle.dart";
import "package:interactive_chart/interactive_chart.dart";
import "package:interactive_chart_widgetbook/main.directories.g.dart";
import "package:widgetbook/widgetbook.dart";

/// The use cases under [nodes], with the path widgetbook routes them by:
/// the names from the top down, lowercase, with dashes for spaces. (A node's
/// own `path` is only right once widgetbook has mounted the tree.)
Iterable<({String name, String path})> _useCases(
  Iterable<WidgetbookNode> nodes, [
  String prefix = "",
]) sync* {
  for (final node in nodes) {
    final path = "$prefix${node.name}".toLowerCase().replaceAll(" ", "-");
    if (node is WidgetbookUseCase) {
      yield (name: node.name, path: path);
    }
    final children = node.children;
    if (children != null) {
      yield* _useCases(children, "$path/");
    }
  }
}

void main() {
  final useCases = _useCases(directories).toList();

  test("there are use cases to test", () {
    expect(useCases.length, greaterThan(3));
  });

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    for (final useCase in useCases) {
      testWidgets("${useCase.name} at ${size.width.toInt()} px", (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          Widgetbook.material(
            directories: directories,
            initialRoute: "/?path=${Uri.encodeQueryComponent(useCase.path)}",
          ),
        );
        // Several seconds of frames: live feeds and animations get going.
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
        // The route really opened the use case, not just the empty shell.
        expect(
          find.byType(InteractiveChart<Candle>).evaluate().isNotEmpty ||
              useCase.name == "Time mark weights",
          isTrue,
          reason: "no chart for ${useCase.path}",
        );
        // Tear down so timers stop before the test ends.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
