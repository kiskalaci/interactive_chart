import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/theme/interactive_chart_theme_data.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";

/// A visual element built into the viewport (§8), as a real widget tree
/// rather than direct canvas painting — so a layer's per-slot elements can
/// carry their own gesture detectors, hover state, and animations.
abstract class ChartLayer<T> {
  const ChartLayer();

  /// Value extent contributed by this layer over `[start, end)` (R-LAYER-7).
  /// Return null to opt out of autoscale (R-SCALE-9) — the default.
  ///
  /// When very many slots are visible (zoomed out well past a pixel per slot),
  /// the chart asks for consecutive sub-ranges instead, caches them until the
  /// data changes, and combines them with min and max. The extent of a range
  /// must therefore be the union of the extents of its parts, as a min/max
  /// over the data is.
  // ignore: saropa_lints/prefer_static_method, saropa_lints/function_always_returns_null -- overridable defaults
  ValueRange? extentFor({
    required List<T> data,
    required int start,
    required int end,
  }) => null;

  /// The share of the viewport's height, from the bottom, that this layer keeps
  /// for itself, such as a strip of volume bars. While autoscale is on, the
  /// value extent leaves the tallest such strip free, so the layers that
  /// contribute to it are drawn above. A manual extent ignores it.
  ///
  /// Defaults to 0. A value of 1 or more leaves no room for the other layers
  /// and is ignored too.
  double get reservedBottomFraction => 0;

  /// [reservedBottomFraction] for a chart that looks like [theme]. Override
  /// this instead when the strip's height comes from the theme.
  double reservedBottomFractionFor(InteractiveChartThemeData theme) =>
      reservedBottomFraction;

  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  });

  /// Whether [build] reads the highlighted slot
  /// (`ctx.highlightedIndex` or `ctx.highlightedProjectedTime`).
  ///
  /// The chart rebuilds its layers when the view or the data changes, but a
  /// highlight change (the crosshair moving) rebuilds only the layers that
  /// return true here. Each layer also paints in its own repaint boundary, so
  /// the others are not repainted either. Defaults to false; a layer that
  /// draws something for the highlighted slot must override it, or it will
  /// not follow the crosshair.
  bool get dependsOnHighlight => false;

  /// Whether [build] and the axis overlays read the pointer's position
  /// (`ctx.pointer`), and must be rebuilt when it moves within a slot. Defaults
  /// to false.
  bool get dependsOnPointer => false;

  /// Like [buildValueAxisOverlay], on the time-axis gutter. `ctx.xOf` maps a
  /// slot to an x inside it. Not called when the chart has no time axis.
  // ignore: saropa_lints/prefer_static_method, saropa_lints/function_always_returns_null -- overridable defaults
  Widget? buildTimeAxisOverlay({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) => null;

  /// Optional content painted on top of the value-axis gutter, e.g. a price
  /// tag. [size] is the gutter's own size (its width by the viewport's
  /// height), and `ctx.yOf` maps a value to a y inside it, because the gutter
  /// and the viewport share the same vertical extent. Not called when the
  /// chart has no value axis. Return null (the default) to draw nothing.
  ///
  /// The result sits above the axis labels, so make it ignore pointer events
  /// unless it needs them: the gutter handles value-axis zoom gestures.
  // ignore: saropa_lints/prefer_static_method, saropa_lints/function_always_returns_null -- overridable defaults
  Widget? buildValueAxisOverlay({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) => null;

  /// The gutter width [buildValueAxisOverlay] needs, so the value axis can
  /// grow to fit it instead of clipping the overlay. Defaults to 0.
  // ignore: saropa_lints/prefer_static_method -- subclasses override
  double measureValueAxisOverlayWidth({
    required InteractiveChartContext ctx,
    required List<T> data,
    required TextScaler textScaler,
  }) => 0;
}
