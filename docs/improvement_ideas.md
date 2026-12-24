# Improvement ideas

Ideas for taking the POC further: performance, animation, visual styles and
open spec features. Each section is ordered by priority. See
[poc_notes.md](poc_notes.md) for what is implemented today and
[requirements.md](requirements.md) for the full specification.

Performance items 1–6 and 9 are done; [poc_notes.md](poc_notes.md) describes how
they work. Item 7 (measuring) has a benchmark project but no CI job yet; items
8 to 10 come from what it found. Then smooth autoscale.

## Performance

### 1. Stop rebuilding the whole chart on every change ✅

`_onContextChanged` in `lib/src/interactive_chart_widget.dart` calls
`setState` on any context change. Moving the crosshair therefore rebuilds
every candle, line segment and axis label (TC-PERF-04 already expects this).

- Split the context's notifications into separate listenables: viewport and
  scale, highlight, and data.
- Wrap each layer in a `ListenableBuilder` and a `RepaintBoundary`, with each
  layer declaring which listenables it depends on.
- The crosshair then rebuilds only itself, and hover becomes nearly free.

### 2. Paint the shapes and keep one hit-test layer ✅

Each candle is `Positioned → MouseRegion → GestureDetector → Stack →
2×Positioned → ColoredBox` (`lib/src/layers/candle_layer.dart`). At 1 px slots
on a wide screen that is about 2,000 candles × 7 elements per frame. The
per-item `onTap`/`onHover` API can stay without a widget per item:

- Draw candles with a `CustomPainter`, batched into one path per colour (up
  wicks and bodies, then down wicks and bodies).
- Put one `MouseRegion` and one `GestureDetector` over the viewport, map the
  pointer to an index with `ctx.indexAtViewportX`, and call `onTap(index)`.
- Do the same for `HistogramLayer` and the line layer's hit targets.

### 3. Draw the line as one path ✅

`LineLayer` builds a rotated 1 px `ColoredBox` per segment. This is slow and
also looks worse: no anti-aliasing at the joins, gaps at sharp angles and no
round caps. A single `Path` stroked with `StrokeJoin.round` is faster and
renders better.

### 4. Make panning a translate, not a repaint ✅

Paint content in content coordinates into a picture covering a buffer (for
example 1.5× the viewport). During a horizontal pan only a
`Transform.translate(-scrollOffset)` changes, which is compositing only.
Repaint when the view leaves the buffer, or when the zoom, value extent or
data changes.

### 5. Level of detail when zoomed far out ✅

`minSlotExtent` is 1 px, so the chart cannot zoom out past one bar per pixel.
Aggregating bars per pixel column (min/max/first/last, the M4 approach) would
allow zooming out to years of 1-minute data. Keep per-range extents in a
sparse table or segment tree so autoscale stays fast over large ranges.

### 6. Cache label layout ✅

`TextPainter`s are created in `value_axis.dart`, `time_axis.dart` and
`price_tag_layer.dart`. Reusing laid-out painters keyed by
`(text, style, textScaler)` avoids measuring the same labels again every
frame.

### 7. Measure it in CI (partly done)

The `benchmark/` project runs scripted scenarios in profile mode and writes
frame-time summaries to `build/perf/` (see its README): pan at 1k and 50k
bars, pinch, fully zoomed out, hover, a live feed, and two crypto-style
scenarios (100k one-second bars, about 20 live updates a second, while panning,
hovering, pinching and flinging). It runs on macOS and in the browser (wasm).

Still open:

- Run it in CI and publish the result next to the coverage report.
- Run it on a real phone. The numbers so far are a macOS desktop and headless
  Chrome, and the 8 ms budget refers to a 2020-class mobile device.
- Trust the numbers. A run slows down when its window is covered or the machine
  is busy, and allocation-heavy steps varied from 7 ms to over 50 ms between
  runs of the same code. Compare two versions by running them alternately,
  twice each, on an otherwise idle machine, not by comparing runs made hours
  apart.

### 8. Make tick selection cheaper (partly done)

Done: the selected marks are cached by slot gap, and the sort is gone. Option 2
below is still open.

The time-axis marks are selected again whenever the zoom crosses into a new
bucket (six per doubling). Profiling the pinch (50k bars, macOS) puts
12.5-14 ms of its 13-15 ms slowest build frames in `buildTickMarks`: at a large
slot extent most slots qualify, so it handles tens of thousands of candidates,
allocates as many `TickMark`s and sorts them. Options, in the order to try:

1. Time its parts first (the greedy pass, the sort, creating the marks).
2. Create `TickMark` objects only for marks near the view. The time axis and
   the grid only read the visible slice, so most of the allocations are not
   needed.
3. Cache the selected marks per zoom bucket, selecting with a fixed
   representative extent per bucket. A pinch revisits the same buckets, and the
   marks would no longer depend on which extent first entered a bucket.

Changing which labels appear near the edges of the view is the risk: keep the
"same marks as a fresh chart" tests (`test/time_ticks_cache_test.dart`,
`test/tick_selection_test.dart`) passing.

### 9. Make appending a bar O(new bars) ✅

A new bar regrouped the whole series and selected its marks again. An earlier
attempt (`a09f1a8`, reverted in `4e4e577`) only made the grouping incremental;
the selection still went over the whole series. Now both are (`TickCandidates`,
`TickSelection`), and the marks before the changed end are shared with the
lists handed out earlier, which never change. With a new bar on every frame at
100k bars, the average build went from 3.0 to 0.6 ms (macOS, profile).

Still O(series): a zoom to a new slot gap right after a price update that comes
as a new list, because every bar is mapped to see whether the times are the
same. Comparing only a sample would avoid that, but could miss an edit.

### 10. Draw lines more cheaply when zoomed far out (✅ in browsers)

In Chrome, outlining and filling a line with up to four points per pixel column
took most of the frame: the stress test in the Widgetbook ran at 22 fps zoomed
all the way out. There, `LinePainter` now draws such a line as triangles
(`lib/src/painting/line_mesh.dart`), and it runs at 60.

Tried in Chrome in the same view, frames per second: bevel or mitre joins 25,
`drawRawPoints` 40, one filled shape around each column's range 38, the path in
pieces of 32 segments 50, triangles 60.

On macOS triangles do not help: rasterizing takes as long, and building the
mesh for eight lines adds 2 ms to the UI thread, so other platforms keep the
path. Not measured on phones. A translucent line is a path everywhere.

## Animations

- **Smooth autoscale.** Ease `valueMin`/`valueMax` towards the target with a
  short spring instead of snapping on each new visible range. The most
  noticeable polish item.
- **Momentum pan.** ✅ Touch and trackpad drags glide on when let go. It stops
  dead at the ends of the range; a bounce there would feel more native.
- **Animated jump.** `animateToLatest({duration, curve})` on the controller,
  alongside `jumpToLatest`.
- **Live ticks.**
  - Tween the last candle's close and the line's endpoint between updates.
  - Briefly flash the `PriceTagLayer` green or red on an up or down tick.
  - Optional countdown to bar close under the tag.
- **Entrance (opt-in).** The line draws itself in (trimmed with `PathMetric`)
  and candles grow from their open price.
- **Crosshair.** Ease the snap between slots and fade the badges in and out.

## Visual styles

- **Theming first.** About 40 colours are hardcoded as layer defaults. A
  `ChartTheme` (a `ThemeExtension` or `InheritedWidget`) with light and dark
  presets would let every layer pick up colours automatically. Possible
  presets: Classic, Midnight, Monochrome and Neon (glow from a blurred stroke
  underneath).
- **Candle styles.** Hollow candles, Heikin-Ashi (a data transform
  plus the same layer), rounded bodies, volume-weighted body width.
- **Line styles.**
  - Step line.
  - Smoothed line, using monotone cubic so it never overshoots real highs and
    lows.
  - Dashed projection.
  - Stroke gradient by value.
- **Baseline chart.** Two-tone fill above and below a reference level such as
  the previous close, building on `_AreaFillPainter`.
- **Band layer.** Fill between two series, for Bollinger bands, ranges and
  confidence intervals. With an MA/EMA line this covers most indicators.
- **Background layers.** Session shading for pre- and after-market hours,
  alternating grid bands, a dashed grid, and a faint watermark (symbol or
  interval) behind the data.

## Open features from the spec

- **Follow mode (R-SCROLL-5).** While the view is at the right edge, keep
  following new bars as they are appended.
- **Value scales.** Log scale (R-SCALE-5) and a percentage mode for comparing
  several symbols.
- **Sub-panes (R-LAYOUT-4/5)** with their own value axis, instead of
  `HistogramLayer`'s fixed bottom strip.
- **Keyboard navigation (R-INT-5)** (arrows, +/−, Home/End) and accessibility
  semantics.

## Housekeeping

- `pubspec.yaml` still has `description: "A new Flutter package project."`
  and `flutter: ">=1.17.0"`. The code uses null-aware collection elements and
  needs Dart ^3.12, so the Flutter lower bound should match.
- `web: 1.1.2` is pinned exactly. A caret range (`^1.1.2`) avoids clashes
  with apps that also depend on `web`.
- Golden tests (TC-GOLD) would catch visual regressions once themes and
  styles are added.
