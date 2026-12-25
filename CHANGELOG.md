## Unreleased

* Fixed a trackpad pinch over a chart in a browser doing nothing, and the wheel with Ctrl held on Windows and Linux. Both now zoom, on the axes too.
* Fixed the value axis having no labels, and not zooming, for a flat series of very large values (from about 9e15).
* Fixed missing or wrong value labels when the range of values is about 1e20 or more.
* Fixed the wheel scrolling the page as well as zooming or panning a chart on it. The page now only gets a scroll the chart has no use for, for example when `zoomEnabled` is off and the chart is at its end.
* Fixed `onVisibleRangeChanged` being called for crosshair moves, and not when new data or another size changed the range. It is now called whenever the range changes, and only then.
* Fixed listeners of `InteractiveChartController` not being told when new data or another size changed `visibleRange`.
* Fixed the crosshair staying on screen after `crosshairEnabled` was switched off.
* Fixed `onIndexHighlighted` reporting an index past the end of the data after bars were removed, and not reporting a new bar that arrived under the crosshair.
* Fixed the crosshair showing up when a finger was lifted and put down again during a pinch.
* Fixed the card of `EventLayer` overflowing when the description is too long for the chart. The description now scrolls, and the wheel over a card no longer zooms the chart behind it.
* Fixed the crosshair moving to another bar when older data was loaded in front of the highlighted one. `onIndexHighlighted` and the controller now report the bar's new index.
* Fixed an error when `EventLayer.events` held the same event twice. Each now gets its own icon.
* Fixed the app hanging until it ran out of memory when the value axis was zoomed in very far. Zooming in now stops while the axis labels can still be told apart.
* Fixed a `RangeError`, or new bars not showing, when the `data` list was changed in place instead of being replaced.
* Fixed a chart that was opened without data showing the oldest bars once it had some. `initialAnchor` now applies when data first arrives, and again after the data was emptied.
* Fixed the time labels staying those of the old series when the data was replaced by a series of the same length, such as another interval, or one with other times only in the middle.
* Fixed the days shown past the newest bar always skipping weekends. A daily series now skips only the weekend days its history has no bars on, so a market that is always open gets every day.
* Fixed those days being an hour off, or one of them showing twice, after the clocks change when the times are local.
* Fixed every chart in a browser leaving its wheel listener on the page after it was removed.
* Fixed the time labels staying away after the data was emptied and filled again with the same number of items at the same zoom.
* Stopping a glide no longer rebuilds the layers.
* A new bar at the end of a long series costs little more than in a short one.
* Zoomed out past a pixel per slot, candles, OHLC bars, lines and histogram bars no longer read all their data again when the value extent changes or the view moves on.
* In a browser, lines are drawn much faster when zoomed out past a pixel per slot.
* Fixed zooming drifting away from the pointer when `minSlotExtent` or `maxSlotExtent` was changed after the chart was created. The limits are still read once.
* `GridLayer.axis` draws only the horizontal or only the vertical grid lines. Null, the default, draws both.
* **Breaking:** `CrosshairLayer` draws only its lines unless given label builders. `timeOf`, `timeFormatter`, `labelStyle` and `labelBackground` are removed.
* `CrosshairLayer`: `snapTo` (`snap` or `free`), dashed lines (`lineStyle`, `dashLength`, `dashGap`) and four slot builders (`leftBuilder`, `rightBuilder`, `topBuilder`, `bottomBuilder`) that get the highlighted `TickMark` and value. The ones on the sides of the axes draw on them. `CrosshairBadge` is a ready-made label, with `CrosshairBadge.formatTime` for times, and `truncateToDecimals` is exported. A still mouse now follows the slots under it on pan and zoom.
* New `ChartLayer.buildTimeAxisOverlay` and `dependsOnPointer`, and `ValueAxisConfig.minWidth`.
* While autoscale is on, candles, lines and the shading under a line stay above a `HistogramLayer`'s strip instead of being painted over its bars. With autoscale off nothing changes. Custom layers can reserve room at the bottom the same way with the new `ChartLayer.reservedBottomFraction`.
* **Breaking:** `HistogramLayer.contributesToExtent` is removed. A histogram never affects autoscale: its bars are scaled to their own strip, so making room for them on the value axis only flattened the other series.
* `HistogramLayer.color` can be null, which leaves out the stripe along the top of the strip. The bars then need a `colorOf`.
* `OhlcLayer`: OHLC bars, a stem from low to high with a tick at the open (left) and at the close (right). `colorOfStem` picks the colour of the whole bar per datum, grey by default, and `barWidthRatio` (0.7) sets its width. Taps, hovers and zooming far out work as in `CandleLayer`.
* **Breaking:** `CandleLayer.upColor` and `downColor` are removed. Use `colorOf` instead, e.g. `colorOf: (c) => c.close >= c.open ? Colors.teal : Colors.pink`.
* **Breaking:** candle stems (the wicks from low to high) are grey by default instead of following the body. The new `CandleLayer.colorOfStem` resolver picks their colour per datum; pass the same function as `colorOf` for the old look.
* `CandleLayer.colorOf` and `HistogramLayer.colorOf`: optional resolvers that pick the colour of each candle body or bar from its datum. The new `upDownColor` helper makes one that is green when the datum closed at or above its open and red otherwise. Without a resolver, bodies and bars look the same as before.
* The chart glides on when a touch, stylus or trackpad drag is let go while moving. Touching it, zooming or jumping stops it. New `momentumEnabled` (default true) switches it off; mouse drags never glide.
* Candles, bars, the grid, the crosshair and the price line are drawn on physical pixels, so edges are crisp and candles keep an even width and spacing while panning. `xOf` follows the drawn position; positions of custom layers can use `ctx.snap`.
* Zooming reselects the time marks only when the slot gap between labels changes, and reuses the marks of gaps already seen.
* **Breaking:** `ChartLayer.extentFor`, `build`, `buildValueAxisOverlay` and `measureValueAxisOverlayWidth` take named parameters (`data`, `start`, `end`, `size`, `ctx`, `textScaler`). Custom layers must update their overrides.
* `LineLayer(fill: true)` now shades the area under the line with a gradient, strongest at the top and transparent at the bottom, instead of flat strips. New `fillTopOpacity` (0.4) and `fillBottomOpacity` (0) set the two ends.
* Fixed the chart jumping after a two-finger pinch: once one finger lifted, the gesture restarted from the other finger's original touch-down point instead of where it is now.
* `EventLayer` and `ChartEvent`: small icons for financial events (dividends, earnings, revenue) at the day they happened on. Tapping one opens a configurable card (`EventOverlayConfig`, or `overlayBuilder`) with the event's title and description and a close button. Icons that would overlap when zoomed out are hidden.
* A drag only pans the value axis (switching autoscale off) once its vertical travel reaches `verticalPanThreshold` (new parameter, default 16 px) and half its horizontal travel, so horizontal swipes no longer turn autoscale off by accident.
* `PriceTagLayer`: a horizontal line at the latest value of the dataset and a tag with that value on the value axis. The value is cropped, not rounded, to `precision` decimals (default 2).
* `ChartLayer.buildValueAxisOverlay` and `ChartLayer.measureValueAxisOverlayWidth`: optional hooks for layers that draw on the value-axis gutter.
* **Breaking:** time-axis tick weights are now the exported `TickMarkWeight` enum (each member has a `double value`) instead of `int`. `TimeAxisConfig.formatter` takes `(DateTime, TickMarkWeight)`.
* Added the intraday tick tiers `minute5`, `minute30`, `hour3`, `hour6` and `hour12`, matching TradingView's weights.
* `LineLayer.latestPointBuilder`: optional widget drawn on the series' latest point.
* `InteractiveChartController.jumpToLatest({slotExtent})`: optionally resets zoom too.
* Prepending older data keeps the viewport stationary (R-DATA-10).
* Interval inference for projected time slots works in seconds, so sub-minute bars are supported.
* A horizontal drag no longer switches autoscale off.
* Added a standalone `widgetbook/` project with an "Interactive chart" use case.

## 0.0.1

* TODO: Describe initial release.
