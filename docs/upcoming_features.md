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
| 5 | [Five slot builders](#5-five-slot-builders) | Feature |

With the defaults, items 2 to 5 change nothing for existing charts; item 1
moves the value badge to the value axis and the time badge to the time axis.

```dart
CrosshairLayer<Candle>(
  valueOf: (c) => c.close,
  timeOf: (c) => c.time,
  snapTo: CrosshairSnapTo.free,
  lineStyle: CrosshairLineStyle.dashed,
  dashLength: 4,
  dashGap: 3,
  labelBorderRadius: const BorderRadius.all(Radius.circular(4)),
  centerBuilder: (context, tickMark, value) => const Icon(Icons.add, size: 16),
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
- The time badge is drawn on the time axis the same way, through a new
  `buildTimeAxisOverlay` hook. Without a time axis it stays in the viewport.
- Crop the value with `truncateToDecimals` instead of rounding it, as the price
  tag does. Otherwise the same price could read differently in the two tags.
  The number of decimals still follows the axis labels.

Implementation notes:

- **Rebuilds.** Axis overlays are only built when the view or the data changes,
  so the badge would not follow the pointer. Overlays of layers with
  `dependsOnHighlight` need the same `ListenableBuilder` on `highlightChanges`
  that `_buildLayer` uses, without rebuilding the axis labels (R-PERF-4).
- **Axis width.** The axis only grows, and is not measured on a highlight
  change. `measureValueAxisOverlayWidth` reserves room for both ends of the
  axis, which a free-roaming pointer can reach. Custom widgets cannot be
  measured in advance, so `ValueAxisConfig.minWidth` widens the axis for them.
- **Overlap.** Overlays stack in layer order. The crosshair has to come after
  `PriceTagLayer` for its badge to be on top.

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

`labelBorderRadius`, a `BorderRadius` that defaults to `BorderRadius.zero`,
rounds the corners of the value badge, both on the axis and in the viewport
fallback. The time badge uses it too, so the two match.

## 5. Five slot builders

`leftBuilder` and `rightBuilder` sit at the ends of the horizontal line,
`topBuilder` and `bottomBuilder` at the ends of the vertical line, and
`centerBuilder` where they cross. All share one signature:

```dart
typedef CrosshairSlotBuilder = Widget Function(
  BuildContext context, TickMark tickMark, double? value);
```

- `tickMark` describes the highlighted slot (index, time, weight, projected).
- `value` is null when there is no horizontal line. `left`, `right` and
  `center` are not built then.
- A slot on the side of an axis is drawn on that axis; the others in the
  viewport.
- The value axis slot and the time axis slot default to `CrosshairBadge`, a
  stateless widget. Without that axis, `right` or `bottom` takes its place. The
  other slots default to nothing.
- The centre widget is clipped at the viewport's edges; the others are kept
  inside their area.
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
