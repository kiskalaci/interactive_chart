// ChartTheme: one set of colours for the whole chart, used wherever a layer
// or axis was not given its own.
import "package:flutter/gestures.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart" hide testWidgets;
import "package:interactive_chart/interactive_chart.dart";

import "support/chart_harness.dart";
import "support/painted.dart";
import "support/variants.dart";

const _theme = ChartTheme(
  background: Color(0xFF010203),
  grid: Color(0xFF111111),
  up: Color(0xFF121212),
  down: Color(0xFF131313),
  line: Color(0xFF141414),
  volume: Color(0xFF151515),
  axisText: Color(0xFF161616),
  crosshairLine: Color(0xFF171717),
  crosshairLabel: Color(0xFF181818),
  crosshairLabelText: Color(0xFF191919),
  priceTag: Color(0xFF1A1A1A),
  priceTagText: Color(0xFF1B1B1B),
);

final _chartFinder = find.byType(InteractiveChart<int>);

List<ChartLayer<int>> _layers() => [
  const GridLayer<int>(),
  const HistogramLayer<int>(valueOf: _volume),
  CandleLayer<int>(
    openOf: (i) => 10,
    highOf: (i) => 14,
    lowOf: (i) => 8,
    closeOf: (i) => i.isEven ? 12 : 9,
  ),
  const LineLayer<int>(valueOf: _line),
  const PriceTagLayer<int>(valueOf: _line),
  const CrosshairLayer<int>(valueOf: _line, timeOf: minuteTime),
];

double _volume(int i) => 5;
double _line(int i) => 10.0 + i % 3;

Future<ChartHarness<int>> _pump(
  WidgetTester tester,
  ChartTheme? theme, {
  List<ChartLayer<int>> Function()? layers,
  ValueAxisConfig valueAxis = const ValueAxisConfig(),
  TimeAxisConfig timeAxis = const TimeAxisConfig(),
}) async {
  final h = ChartHarness<int>(
    timeOf: minuteTime,
    layers: layers ?? _layers,
    valueAxis: valueAxis,
    timeAxis: timeAxis,
    theme: theme ?? ChartTheme.classic,
  );
  await tester.pumpWidget(h.app(intSeries(0, 60)));
  await tester.pumpAndSettle();
  return h;
}

Future<void> _hover(WidgetTester tester, ChartHarness<int> h) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  final at =
      tester.getTopLeft(_chartFinder) +
      Offset(h.ctx.xOf(5), h.ctx.viewportHeight / 2);
  await mouse.addPointer(location: at);
  await mouse.moveTo(at + const Offset(1, 0));
  await tester.pump();
}

Iterable<Color> _textColors(WidgetTester tester, Finder within) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: within, matching: find.byType(Text)),
  ))
    t.style!.color!,
];

void main() {
  group("ChartTheme", () {
    test("classic is the look of a chart without a theme", () {
      expect(ChartTheme.classic.up, const Color(0xFF22C55E));
      expect(ChartTheme.classic.down, const Color(0xFFEF4444));
      expect(ChartTheme.classic.line, const Color(0xFF3B82F6));
      expect(ChartTheme.classic.grid, const Color(0x1F000000));
      expect(ChartTheme.classic.background, isNull);
      // An equal instance built separately.
      // ignore: use_named_constants
      expect(ChartTheme.classic, const ChartTheme());
    });

    test("presets differ, and compare by value", () {
      final presets = [
        ChartTheme.classic,
        ChartTheme.dark,
        ChartTheme.midnight,
        ChartTheme.monochrome,
        ChartTheme.neon,
      ];
      for (var a = 0; a < presets.length; a++) {
        for (var b = 0; b < presets.length; b++) {
          expect(presets[a] == presets[b], a == b);
        }
      }
      expect(ChartTheme.dark.hashCode, ChartTheme.dark.hashCode);
    });

    test("copyWith replaces only what it is given", () {
      final changed = ChartTheme.neon.copyWith(up: const Color(0xFF123456));
      expect(changed.up, const Color(0xFF123456));
      expect(changed.down, ChartTheme.neon.down);
      expect(changed.background, ChartTheme.neon.background);
      expect(changed, isNot(ChartTheme.neon));
      expect(ChartTheme.neon.copyWith(), ChartTheme.neon);
    });

    test("forBrightness", () {
      expect(ChartTheme.forBrightness(Brightness.light), ChartTheme.classic);
      expect(ChartTheme.forBrightness(Brightness.dark), ChartTheme.dark);
    });

    test("axisStyle colours the default style and styles without a colour", () {
      const base = TextStyle(fontSize: 11, color: Color(0xFF757575));
      final themed = ChartTheme.neon.axisStyle(base, base);
      expect(themed.color, ChartTheme.neon.axisText);
      expect(themed.fontSize, 11);
      expect(
        ChartTheme.neon.axisStyle(const TextStyle(fontSize: 14), base).color,
        ChartTheme.neon.axisText,
      );
      const own = TextStyle(color: Color(0xFFABCDEF));
      expect(ChartTheme.neon.axisStyle(own, base), own);
    });
  });

  group("a chart uses its theme", () {
    testWidgets("layers take their colours from it", (tester) async {
      final h = await _pump(tester, _theme);
      final candles = candlePainters(tester).single;
      expect(candles.upColor, _theme.up);
      expect(candles.downColor, _theme.down);
      expect(barPainters(tester).single.color, _theme.volume);
      expect(paintedLineColors(tester), [_theme.line]);
      // Grid lines.
      expect(
        find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == _theme.grid,
        ),
        findsWidgets,
      );
      // The price line.
      expect(
        find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == _theme.priceTag,
        ),
        findsWidgets,
      );
      // The price tag and its text.
      final tag = find.byWidgetPredicate(
        (w) => w is Container && w.color == _theme.priceTag,
      );
      expect(tag, findsOneWidget);
      expect(_textColors(tester, tag), [_theme.priceTagText]);
      expect(h.ctx.theme, _theme);
    });

    testWidgets("the background is painted behind everything", (tester) async {
      await _pump(tester, _theme);
      final background = find.descendant(
        of: _chartFinder,
        matching: find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == _theme.background,
        ),
      );
      expect(background, findsOneWidget);
      expect(tester.getSize(background), tester.getSize(_chartFinder));
    });

    testWidgets("no background without one", (tester) async {
      await _pump(tester, ChartTheme.classic);
      expect(
        find.descendant(
          of: _chartFinder,
          matching: find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == _theme.background,
          ),
        ),
        findsNothing,
      );
    });

    testWidgets("the crosshair uses its colours", (tester) async {
      final h = await _pump(tester, _theme);
      await _hover(tester, h);
      expect(
        find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == _theme.crosshairLine,
        ),
        findsWidgets,
      );
      final badges = find.byWidgetPredicate(
        (w) => w is Container && w.color == _theme.crosshairLabel,
      );
      expect(badges, findsWidgets);
      expect(_textColors(tester, badges).toSet(), {_theme.crosshairLabelText});
    });

    testWidgets("axis labels take the axis text colour", (tester) async {
      await _pump(tester, _theme);
      final valueAxis = find.byType(ValueAxisView);
      final timeAxis = find.byType(TimeAxisView);
      expect(_textColors(tester, valueAxis).toSet(), {_theme.axisText});
      expect(_textColors(tester, timeAxis).toSet(), {_theme.axisText});
      // An axis style of its own keeps its colour; one without takes the
      // theme's.
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        _theme,
        valueAxis: const ValueAxisConfig(
          textStyle: TextStyle(color: Color(0xFFABCDEF)),
        ),
        timeAxis: const TimeAxisConfig(textStyle: TextStyle(fontSize: 13)),
      );
      expect(_textColors(tester, find.byType(ValueAxisView)).toSet(), {
        const Color(0xFFABCDEF),
      });
      expect(_textColors(tester, find.byType(TimeAxisView)).toSet(), {
        _theme.axisText,
      });
    });

    testWidgets("a colour given to a layer wins over the theme", (
      tester,
    ) async {
      const mine = Color(0xFFAA00AA);
      await _pump(
        tester,
        _theme,
        layers: () => [
          const GridLayer<int>(color: mine),
          CandleLayer<int>(
            openOf: (i) => 10,
            highOf: (i) => 14,
            lowOf: (i) => 8,
            closeOf: (i) => 12,
            upColor: mine,
          ),
          const LineLayer<int>(valueOf: _line, color: mine),
        ],
      );
      expect(
        find.byWidgetPredicate((w) => w is ColoredBox && w.color == mine),
        findsWidgets,
      );
      expect(candlePainters(tester).single.upColor, mine);
      expect(candlePainters(tester).single.downColor, _theme.down);
      expect(paintedLineColors(tester), [mine]);
    });

    testWidgets("changing the theme restyles the chart in place", (
      tester,
    ) async {
      final h = await _pump(tester, ChartTheme.classic);
      final scroll = h.ctx.scrollOffset;
      expect(candlePainters(tester).single.upColor, ChartTheme.classic.up);
      h.controller.setAutoscale(true);

      final other = ChartHarness<int>(
        timeOf: minuteTime,
        layers: _layers,
        theme: _theme,
      );
      await tester.pumpWidget(other.app(intSeries(0, 60)));
      await tester.pumpAndSettle();
      expect(candlePainters(tester).single.upColor, _theme.up);
      expect(paintedLineColors(tester), [_theme.line]);
      expect(barPainters(tester).single.color, _theme.volume);
      expect(other.ctx.scrollOffset, scroll);
    });

    testWidgets("without a theme the defaults are unchanged", (tester) async {
      await _pump(tester, null);
      expect(candlePainters(tester).single.upColor, const Color(0xFF22C55E));
      expect(paintedLineColors(tester), [const Color(0xFF3B82F6)]);
      expect(barPainters(tester).single.color, const Color(0x803B82F6));
      expect(_textColors(tester, find.byType(ValueAxisView)).toSet(), {
        const Color(0xFF757575),
      });
    });
  });
}
