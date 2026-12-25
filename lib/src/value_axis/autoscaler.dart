import "dart:math" as math;

import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";
import "package:interactive_chart/src/value_axis/block_extents.dart";

/// Fits the value extent to the visible data while autoscale is on.
///
/// The layers are only asked for their extents when something they depend on
/// changed since the last [update]: the visible range, the data, the layers,
/// or autoscale being switched back on.
class Autoscaler<T> {
  int? _start;
  int? _end;
  int _dataLength = -1;
  bool _dirty = true;

  /// Whether autoscale was on at the last [update]. Switching it back on after
  /// a manual extent must recompute even though the range and data are
  /// unchanged.
  bool _wasOn = true;

  /// The data or the layers may have changed, possibly in place, so the next
  /// [update] re-reads the visible values even if the visible range and the
  /// data length are unchanged (R-SCALE-10).
  void markDirty() => _dirty = true;

  /// Sets the value extent and the reserved bottom strip of [ctx], if autoscale
  /// is on and they may be out of date.
  void update({
    required InteractiveChartContext ctx,
    required List<T> data,
    required List<ChartLayer<T>> layers,
  }) {
    final reEnabled = ctx.autoscale && !_wasOn;
    _wasOn = ctx.autoscale;
    if (!ctx.autoscale) {
      ctx.reservedBottomFraction = 0;
      return;
    }
    final start = ctx.visibleStart;
    final end = ctx.visibleEnd;
    if (start == _start &&
        end == _end &&
        data.length == _dataLength &&
        !_dirty &&
        !reEnabled) {
      return;
    }
    _dirty = false;
    _start = start;
    _end = end;
    _dataLength = data.length;

    ValueRange? extent;
    for (final layer in layers) {
      extent = unionExtents(extent, _extentOf(layer, ctx: ctx, data: data));
    }
    var (lo, hi) = extent ?? (0.0, 1.0);
    if (lo == hi) {
      final margin = _flatMargin(lo);
      lo -= margin;
      hi += margin;
    }
    final pad = (hi - lo) * 0.05;
    final top = hi + pad;
    final reserved = extent == null ? 0.0 : _reservedBottomFraction(layers);
    // Stretched downwards, so that `lo - pad` sits on top of the strip.
    ctx
      ..reservedBottomFraction = reserved
      ..setValueExtent(top - (top - (lo - pad)) / (1 - reserved), top);
  }

  /// How far the extent of a flat series reaches to either side of its [value].
  /// Grows with a very large one, as adding a half to that does not change it.
  static double _flatMargin(double value) {
    final margin = math.max(0.5, value.abs() * 1e-12);
    // Next to the largest double there is no room for a margin.
    return (value.abs() + 2 * margin).isFinite ? margin : 0;
  }

  /// The tallest strip a layer reserves at the bottom of the viewport.
  double _reservedBottomFraction(List<ChartLayer<T>> layers) {
    var reserved = 0.0;
    for (final layer in layers) {
      final fraction = layer.reservedBottomFraction;
      if (fraction < 1) {
        reserved = math.max(reserved, fraction);
      }
    }
    return reserved;
  }

  /// [layer]'s extent over the visible range. A very wide range (zoomed out
  /// well past a pixel per slot) is combined from cached per-block extents,
  /// so a pan does not rescan every visible datum.
  ValueRange? _extentOf(
    ChartLayer<T> layer, {
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final start = ctx.visibleStart;
    final end = ctx.visibleEnd;
    if (end - start <= _blockedExtentThreshold) {
      return layer.extentFor(data: data, start: start, end: end);
    }
    return ctx
        .cached(
          (layer, #extent),
          () => BlockExtents(
            (a, b) => layer.extentFor(data: data, start: a, end: b),
          ),
        )
        .over(start, end);
  }

  /// Ranges up to this many slots are always asked of the layer directly.
  static const _blockedExtentThreshold = 4096;
}
