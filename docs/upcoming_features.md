# Upcoming features

Planned changes to the crosshair (`lib/src/layers/crosshair_layer.dart`).
Implemented. See [requirements.md](requirements.md) for the
specification and [improvement_ideas.md](improvement_ideas.md) for the wider
backlog.

| # | Item | Type |
|---|---|---|
| 1 | [Paint the value on the value axis](#1-paint-the-value-on-the-value-axis) | Change request |
| 2 | [Choose what the crosshair snaps to](#2-choose-what-the-crosshair-snaps-to) | Feature |
| 3 | [Solid or dashed lines](#3-solid-or-dashed-lines) | Feature |
| 4 | [Rounded value badge](#4-rounded-value-badge) | Feature |
| 5 | [Four slot builders](#5-four-slot-builders) | Feature |

The crosshair draws only its lines. Every label comes from a slot builder.

```dart
CrosshairLayer<Candle>(
  valueOf: (c) => c.close,
  snapTo: CrosshairSnapTo.free,
  lineStyle: CrosshairLineStyle.dashed,
  dashLength: 4,
  dashGap: 3,
  rightBuilder: (context, tickMark, value) => value == null
      ? const SizedBox.shrink()
      : CrosshairBadge(text: truncateToDecimals(value, 2)),
  bottomBuilder: (context, tickMark, value) =>
      CrosshairBadge(text: CrosshairBadge.formatTime(tickMark.time)),
)
```

## 1. Paint the value on the value axis

A value label inside the viewport covers the newest candles. It should be drawn
on the value axis itself, the way `PriceTagLayer` draws its tag.

- Draw the value axis slot in `buildValueAxisOverlay`, stretched across the
  axis, centred on the horizontal line and kept inside the top and bottom edges.
  `PriceTagLayer`'s layout delegate does this and is shared.
- It works with the axis on the left or the right.
- Without a value axis, the slot stays in the viewport. The layer could not tell
  whether there is an axis, so the context has to expose it.
- The time label is drawn on the time axis the same way, through a new
  `buildTimeAxisOverlay` hook. Without a time axis it stays in the viewport.
- `truncateToDecimals` is exported, so that a label can crop the value as the
  price tag does.

Implementation notes:

- **Rebuilds.** Axis overlays are only built when the view or the data changes,
  so a label would not follow the pointer. Overlays of layers with
  `dependsOnHighlight` need the same `ListenableBuilder` on `highlightChanges`
  that `_buildLayer` uses, without rebuilding the axis labels (R-PERF-4).
- **Axis width.** A builder's widget cannot be measured in advance, so
  `ValueAxisConfig.minWidth` widens the axis for it.
- **Overlap.** Overlays stack in layer order. The crosshair has to come after
  `PriceTagLayer` for its label to be on top.

## 2. Choose what the crosshair snaps to

The vertical line always snaps to a slot's centre. `snapTo` decides what the
horizontal line does.

| `CrosshairSnapTo` | Horizontal line | Value |
|---|---|---|
| `snap` (default) | The datum's value | The datum's value |
| `free` | Follows the pointer | The value at the pointer's height |

In the empty space right of the newest candle, `free` still shows the line and
its value; `snap` shows only the vertical line and the time, as there is no
datum. Over a histogram's strip, `free` reads the value axis there, like the
axis labels do.

Implementation notes:

- The context also needs the pointer position, cleared with the highlight. A
  move within a slot must not call `onIndexHighlighted` again, and only rebuilds
  layers that follow the pointer (`ChartLayer.dependsOnPointer`).
- Panning or zooming under a still mouse reads the slot under it again.
- `free` needs no `valueOf`.
- R-INT-1 and R-TIME-29 have to be reworded to match.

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

`CrosshairBadge` takes a `borderRadius`, `BorderRadius.zero` by default, along
with its text style, background and padding.

## 5. Four slot builders

`leftBuilder` and `rightBuilder` sit at the ends of the horizontal line, and
`topBuilder` and `bottomBuilder` at the ends of the vertical line. All share one
signature:

```dart
typedef CrosshairSlotBuilder = Widget Function(
  BuildContext context, TickMark tickMark, double? value);
```

- `tickMark` describes the highlighted slot (index, time, weight, projected).
- `value` is null when there is no horizontal line. `left` and `right` are not
  built then.
- A slot on the side of an axis is drawn on that axis; the others in the
  viewport.
- A null builder shows nothing, and all are null by default. That goes for the
  value and time labels too.
- `CrosshairBadge` is a stateless widget for a builder to return.
  `CrosshairBadge.formatTime` gives a time at the datum's full precision.
- Slots are kept inside their area.
- All slots ignore pointer events.

## Order of work

1. `CrosshairBadge` and the pointer position (items 2 and 4).
2. The slot builders in the viewport (item 5).
3. The axis overlays (item 1).
4. Dashed lines (item 3).

## Done when

- `test/crosshair_test.dart` covers every `snapTo` mode with mouse and touch,
  both line styles, the border radius and every slot.
- The value badge is tested with the axis on the left, on the right and absent.
  TC-CROSS-01 and TC-CROSS-10, which cover the badges today, are updated where
  the position changed.
- `test/rebuild_scope_test.dart` shows that moving the pointer still rebuilds
  only the crosshair, including its badge on the axis.
- Widgetbook has a control for each new parameter.
- `CHANGELOG.md` and the affected requirements are updated.
