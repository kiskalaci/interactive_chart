# Upcoming features

Planned changes to the crosshair (`lib/src/layers/crosshair_layer.dart`).
Nothing here is implemented yet. See [requirements.md](requirements.md) for the
specification and [improvement_ideas.md](improvement_ideas.md) for the wider
backlog.

| # | Item | Type |
|---|---|---|
| 1 | [Paint the value on the value axis](#1-paint-the-value-on-the-value-axis) | Change request |
| 2 | [Choose what the crosshair snaps to](#2-choose-what-the-crosshair-snaps-to) | Feature |
| 3 | [Solid or dashed lines](#3-solid-or-dashed-lines) | Feature |
| 4 | [Rounded value badge](#4-rounded-value-badge) | Feature |
| 5 | [Custom widget at the centre](#5-custom-widget-at-the-centre) | Feature |

Names and defaults below are proposals. With the defaults, items 2 to 5 change
nothing for existing charts; item 1 moves the value badge.

```dart
CrosshairLayer<Candle>(
  valueOf: (c) => c.close,
  timeOf: (c) => c.time,
  snapTo: CrosshairSnapTo.x,
  lineStyle: CrosshairLineStyle.dashed,
  dashLength: 4,
  dashGap: 3,
  labelBorderRadius: const BorderRadius.all(Radius.circular(4)),
  centerBuilder: (context) => const Icon(Icons.add, size: 16),
)
```

## 1. Paint the value on the value axis

Today the value badge is drawn inside the viewport, against its right edge, so
it covers the newest candles. It should be drawn on the value axis itself, the
way `PriceTagLayer` draws its tag.

- Draw the badge in `buildValueAxisOverlay`, stretched across the axis, centred
  on the horizontal line and kept inside the top and bottom edges.
  `PriceTagLayer`'s `_TagLayoutDelegate` already does this and can be shared.
- It works with the axis on the left or the right.
- Without a value axis, keep the badge in the viewport as it is now (R-INT-2).
  The layer cannot currently tell whether there is an axis, so the context has
  to expose it.
- The time badge stays where it is.
- Crop the value with `truncateToDecimals` instead of rounding it, as the price
  tag does. Otherwise the same price could read differently in the two tags.
  The number of decimals still follows the axis labels.

Implementation notes:

- **Rebuilds.** Axis overlays are only built when the view or the data changes,
  so the badge would not follow the pointer. Overlays of layers with
  `dependsOnHighlight` need the same `ListenableBuilder` on `highlightChanges`
  that `_buildLayer` uses, without rebuilding the axis labels (R-PERF-4).
- **Axis width.** The axis only grows, and is not measured on a highlight
  change. `measureValueAxisOverlayWidth` should reserve room for the widest
  value in the visible range, so the axis does not widen during a hover.
- **Overlap.** Overlays stack in layer order. The crosshair has to come after
  `PriceTagLayer` for its badge to be on top.

## 2. Choose what the crosshair snaps to

A `snapTo` parameter decides which lines snap to the data and which follow the
pointer.

| `CrosshairSnapTo` | Vertical line | Horizontal line | Value shown |
|---|---|---|---|
| `both` (default, as today) | Slot centre | The datum's value | The datum's value |
| `x` | Slot centre | Pointer | Value at the pointer's height |
| `y` | Pointer | The datum's value | The datum's value |
| `none` (free roaming) | Pointer | Pointer | Value at the pointer's height |

The time badge always shows the time of the slot under the pointer, because
there is no time between two slots. It is centred on the vertical line.

In the empty space right of the newest candle, `x` and `none` still show the
horizontal line and its value, which helps with reading price levels. `both`
and `y` show only the vertical line and the time there, as today, because there
is no datum to read.

Implementation notes:

- The context stores only the highlighted slot, and `setHighlighted` ignores
  moves within the same slot. It also needs the pointer position, cleared
  together with the highlight. `ctx.valueOfViewportY` turns it into a value.
- A move within a slot should fire `highlightChanges` only.
  `notifyListeners` would also call `onIndexHighlighted` again for the same
  slot.
- Zooming or panning under a still pointer must keep the lines, the value and
  the time in agreement.
- `x` and `none` need no `valueOf`, since the value comes from the pointer.
- R-INT-1 requires horizontal snapping. It has to be reworded to make that the
  default rather than the only behaviour.
- R-TIME-29 forbids a value readout over a projected slot. It has to be reworded
  to forbid only a datum's value, not the value at the pointer.

## 3. Solid or dashed lines

| Parameter | Default | Meaning |
|---|---|---|
| `lineStyle` | `CrosshairLineStyle.solid` | `solid` or `dashed` |
| `dashLength` | `4` | Length of a dash, in logical pixels |
| `dashGap` | `3` | Space between two dashes, in logical pixels |

- Both lines use the same style. `dashLength` must be positive and `dashGap`
  must not be negative.
- Dashes need a `CustomPainter` in place of the current `ColoredBox`. Lines
  stay on physical pixels through `ctx.snap`.
- Keep the painter reusable: a dashed grid and a dashed projection line are
  also in [improvement_ideas.md](improvement_ideas.md).

## 4. Rounded value badge

`labelBorderRadius`, a `BorderRadius` that defaults to `BorderRadius.zero`,
rounds the corners of the value badge, both on the axis and in the viewport
fallback. The time badge uses it too, so the two match.

## 5. Custom widget at the centre

`centerBuilder`, a `WidgetBuilder?` that defaults to null, builds a widget where
the two lines cross, such as an icon or a ring.

- The widget is centred on the crossing point at its own size, above the lines.
  Near an edge it stays centred and is clipped by the viewport.
- It is not built when there is no horizontal line to cross.
- It ignores pointer events, like the rest of the crosshair, so it never blocks
  a pan or a tap.

## Order of work

1. Item 1, because it changes how the badge is built.
2. Item 2, which adds the pointer position to the context.
3. Items 3 to 5, in any order.

## Done when

- `test/crosshair_test.dart` covers every `snapTo` mode with mouse and touch,
  both line styles, the border radius and the centre widget.
- The value badge is tested with the axis on the left, on the right and absent.
  TC-CROSS-01 and TC-CROSS-10, which cover the badges today, are updated where
  the position changed.
- `test/rebuild_scope_test.dart` shows that moving the pointer still rebuilds
  only the crosshair, including its badge on the axis.
- Widgetbook has a control for each new parameter.
- `CHANGELOG.md` and the affected requirements are updated.
