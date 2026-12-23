import "dart:async";
import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter/physics.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/widgets.dart";
import "package:interactive_chart/src/time_axis/time_axis.dart";
import "package:interactive_chart/src/time_axis/time_axis_config.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";
import "package:interactive_chart/src/value_axis/value_axis.dart";
import "package:interactive_chart/src/value_axis/value_axis_config.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";
import "package:interactive_chart/src/chart_anchor.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/controller.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/time_axis/tick_mark_weight.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";
import "package:interactive_chart/src/value_axis/value_ticks.dart";
import "package:interactive_chart/src/typedefs/value_range.dart";
import "package:interactive_chart/src/value_axis/block_extents.dart";
import "package:interactive_chart/src/web/scroll_guard.dart";
import "package:interactive_chart/src/theme/interactive_chart_theme.dart";
import "package:interactive_chart/src/theme/interactive_chart_theme_data.dart";
export "package:interactive_chart/src/time_axis/time_axis.dart";
export "package:interactive_chart/src/time_axis/time_axis_config.dart";
export "package:interactive_chart/src/time_axis/time_axis_placement.dart";
export "package:interactive_chart/src/value_axis/value_axis.dart";
export "package:interactive_chart/src/value_axis/value_axis_config.dart";
export "package:interactive_chart/src/value_axis/value_axis_placement.dart";
export "package:interactive_chart/src/chart_anchor.dart";
export "package:interactive_chart/src/typedefs/index_range.dart";
export "package:interactive_chart/src/typedefs/value_range.dart";
export "package:interactive_chart/src/controller.dart";
export "package:interactive_chart/src/layer.dart";

/// A pan/zoom two-dimensional chart viewport, generic over a caller-owned
/// datum type `T` (R-DATA-1, R-API-1).
///
/// This is a proof-of-concept implementation of
/// `lib/interactive_chart/docs/requirements.md` — see
/// `lib/interactive_chart/docs/poc_notes.md` for what is and isn't covered.
class InteractiveChart<T> extends StatefulWidget {
  const InteractiveChart({
    required this.data,
    required this.timeOf,
    required this.layers,
    this.initialAnchor = ChartAnchor.right,
    this.initialSlotExtent = 8,
    this.minSlotExtent = 1,
    this.maxSlotExtent = 64,
    this.valueAxis,
    this.timeAxis,
    this.controller,
    this.panEnabled = true,
    this.momentumEnabled = true,
    this.zoomEnabled = true,
    this.crosshairEnabled = true,
    this.verticalPanThreshold = 16,
    this.onVisibleRangeChanged,
    this.onIndexHighlighted,
    super.key,
  }) : assert(
         verticalPanThreshold >= 0,
         "verticalPanThreshold must not be negative",
       );

  /// The series, sorted oldest to newest by [timeOf]. Appending, updating the
  /// last datum and prepending older data keep the current pan and zoom.
  /// Unsorted data does not throw, but axis labels, projected slots and
  /// prepend detection are undefined.
  final List<T> data;
  final DateTime Function(T datum) timeOf;
  final List<ChartLayer<T>> layers;

  /// Where the chart opens. Read once when the chart is first laid out;
  /// changing it later does not move the view.
  final ChartAnchor initialAnchor;

  /// The zoom the chart opens at. Read once; changing it later does not
  /// re-zoom. Use [InteractiveChartController.jumpToLatest] with `slotExtent`
  /// to reset zoom programmatically.
  final double initialSlotExtent;

  /// The zoom limits. Read once when the chart is created; changing them
  /// later has no effect.
  final double minSlotExtent;
  final double maxSlotExtent;

  /// Null means "no value axis" (R-API-3) — the viewport reclaims the gutter.
  final ValueAxisConfig? valueAxis;

  /// Null means "no time axis".
  final TimeAxisConfig? timeAxis;
  final InteractiveChartController? controller;
  final bool panEnabled;

  /// Whether the chart keeps gliding, slower and slower, when it is let go
  /// while still moving. Applies to touch, stylus and trackpad drags; a mouse
  /// drag always stops where it is released. Touching the chart, zooming or
  /// jumping stops the glide. Has no effect while [panEnabled] is off.
  final bool momentumEnabled;
  final bool zoomEnabled;
  final bool crosshairEnabled;

  /// How far, in logical pixels, a drag must travel vertically before it pans
  /// the value axis (which switches autoscale off). Until then a drag only
  /// scrolls and zooms horizontally, so the vertical wobble of a horizontal
  /// swipe leaves autoscale alone. The vertical travel must also reach half
  /// the horizontal travel, so a long swipe that drifts still counts as
  /// horizontal. Raise it to make accidental switching harder, lower it (0
  /// disables the minimum) for a more eager vertical pan. Does not affect
  /// wheel or trackpad scrolling.
  final double verticalPanThreshold;
  final void Function(int start, int end)? onVisibleRangeChanged;
  final void Function(int? index)? onIndexHighlighted;

  @override
  State<InteractiveChart<T>> createState() => _InteractiveChartState<T>();
}

class _InteractiveChartState<T> extends State<InteractiveChart<T>>
    with SingleTickerProviderStateMixin {
  late final InteractiveChartContext _ctx;
  InteractiveChartController? _ownedController;

  /// The value axis' width once it has grown past the theme's initial one.
  double? _grownValueAxisWidth;

  double get _valueAxisWidth =>
      _grownValueAxisWidth ?? _ctx.theme.valueAxis.initialWidth;

  /// Set at the start of each build so the axis measurements honour the
  /// user's text scale.
  TextScaler _textScaler = TextScaler.noScaling;

  /// The time axis grows with the text scale (never below its base height).
  double get _timeAxisHeight =>
      _ctx.theme.timeAxis.height * math.max(1.0, _textScaler.scale(1));

  int? _lastAutoscaleStart;
  int? _lastAutoscaleEnd;
  int _lastDataLength = -1;

  /// Set whenever the parent rebuilds this widget (new data, in-place edits
  /// or different layers), so autoscale re-reads the visible values even if
  /// the visible range and the data length are unchanged (R-SCALE-10).
  bool _autoscaleDirty = true;

  /// Whether autoscale was on at the last check. Switching it back on after
  /// a manual extent must recompute even though the range and data are
  /// unchanged.
  bool _wasAutoscaling = true;

  // The tick marks are cached on two levels (see [_maybeRebuildTimeTicks]):
  // the marks themselves are selected again only when one of these three
  // values changes, and the time-tick source they are selected from (below)
  // only when the data or the projected count changes.

  /// The zoom bucket (see [_quantizeSlotExtent]) the marks were selected for.
  double? _lastTickSlotExtentBucket;

  /// The data length the marks were selected for.
  int _lastTickSlotCount = -1;

  /// The projected-slot count the marks were selected for.
  int _lastTickProjectedCount = -1;

  // What the marks are selected from, the "time-tick source". It depends on
  // the data and the projected count, not on the zoom, so a zoom step selects
  // marks again from it instead of mapping the whole series through `timeOf`
  // and weighing it each time. [_refreshTickSource] keeps it current, and
  // reuses as much of it as the new data allows.

  /// `timeOf` of every datum, in order. Owned by the chart and extended in
  /// place when bars are appended, so it is never shared with the caller.
  List<DateTime>? _tickReal;

  /// The weight of every slot of [_tickReal], kept in step with it.
  late List<TickMarkWeight> _tickRealWeights;

  /// [_tickReal] followed by the projected times (R-TIME-9/24): everything a
  /// mark can sit on. A new list on every refresh, because the projected
  /// part changes with the last real time.
  List<DateTime> _tickTimes = const [];

  /// The weights of all of [_tickTimes], grouped for selection.
  TickCandidates? _tickCandidates;

  /// How many of [_tickTimes] are real data, as opposed to projected.
  int _tickRealCount = 0;

  /// The data list the source was built from. An identical list of the same
  /// length is taken to hold the same times; see [_refreshTickSource].
  List<T>? _tickSource;

  /// The projected-slot count the source was built with.
  int _tickSourceProjected = -1;

  /// The marks already selected from the current source, by the slot gap they
  /// were selected for ([tickIndexGap]). Several zoom buckets share a gap, and
  /// a pinch passes the same ones on its way back, so most zoom steps find
  /// their marks here. Oldest first, at most [_maxCachedTickSelections].
  final _tickMarksByGap = <int, List<TickMark>>{};

  /// Enough for the gaps of a pinch across usual zooms. Bounded because the
  /// marks of a small gap are a good part of the series.
  static const _maxCachedTickSelections = 12;

  double? _gestureStartSlotExtent;
  double? _gestureStartContentPixelAtFocal;
  double? _gestureStartFocalX;

  /// Viewport x of the most recent pointer-down. A one-finger drag starts
  /// from here rather than from where Flutter's slop ends, so the chart
  /// follows the finger from the first pixel.
  double? _lastPointerDownX;
  double? _lastPointerDownY;

  /// Pointers currently down on the viewport.
  int _activePointers = 0;

  /// Whether a second pointer has joined since the first one went down. The
  /// scale gesture restarts when a finger is added or lifted, and after that
  /// the touch-down position is no longer where the remaining finger is.
  bool _multiTouchSinceFirstDown = false;

  /// Where the current gesture started vertically, and how much vertical
  /// movement has already been applied to the value extent.
  double? _gestureStartFocalY;
  double _appliedDy = 0;

  /// Whether the current drag has moved far enough vertically to pan the
  /// value axis. Until then a drag only scrolls (and zooms) horizontally, so
  /// the small vertical wobble of a horizontal swipe cannot switch autoscale
  /// off. Once engaged it stays engaged until the gesture ends.
  bool _verticalPanEngaged = false;

  /// Vertical travel must also reach this fraction of the horizontal travel,
  /// so a long horizontal swipe that drifts a little still counts as
  /// horizontal. 0.5 is a drag steeper than about 27 degrees.
  static const _verticalPanDominance = 0.5;

  /// What the current gesture is made with, which decides if it can glide.
  PointerDeviceKind? _gestureKind;

  /// Whether the current gesture is a plain pan so far: it moved the chart,
  /// and neither zoomed it nor dragged the crosshair.
  bool _isPlainPan = false;

  // A momentum pan (see [_startMomentum]) follows [_momentum] on [_ticker].
  // It moves the view by how far the simulation got since the last frame,
  // never to an absolute offset, so a page of older data arriving under it
  // neither stops it nor makes it jump (R-PAGE-13).
  late final Ticker _ticker;
  Simulation? _momentum;
  double _momentumPosition = 0;
  int _momentumJumps = 0;

  /// Whether the touch in progress began by stopping a momentum pan. It must
  /// not count as a tap.
  bool _touchStoppedMomentum = false;

  /// The fraction of its speed a momentum pan has left after a second, the
  /// same as Flutter's bouncing scrollables.
  static const _momentumDrag = 0.135;

  /// Slower than this, in logical pixels a second, a momentum pan ends. It
  /// would only crawl a few more pixels.
  static const _momentumEndSpeed = 8.0;

  final _viewportKey = GlobalKey();
  late final ScrollGuard _scrollGuard;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onMomentumTick);
    _ctx = InteractiveChartContext(
      initialAnchor: widget.initialAnchor,
      slotExtent: widget.initialSlotExtent,
      minSlotExtent: widget.minSlotExtent,
      maxSlotExtent: widget.maxSlotExtent,
    );
    _ctx
      ..setSlotCount(widget.data.length)
      ..addListener(_onContextChanged);
    _ctx.viewChanges.addListener(_onViewChanged);
    _ctx.tickMarkAt = _tickMarkAt;
    _attachController();
    // Prevents the browser's native "swipe to navigate back/forward" for
    // horizontal trackpad scroll while the pointer is over the chart —
    // otherwise panning with a trackpad can kick the user off the page.
    // No-op outside of a web build.
    _scrollGuard = ScrollGuard(_viewportBounds);
    // The very first layout doesn't go through a gesture, so _ctx never
    // calls notifyListeners() for it (see _recomputeDerivedState) — nudge
    // once, post-frame, so a controller/onVisibleRangeChanged listener sees
    // the initial range instead of the pre-layout default.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _ctx.announce();
      }
    });
  }

  void _attachController() {
    var controller = widget.controller;
    if (controller == null) {
      controller = InteractiveChartController();
      _ownedController = controller;
    }
    controller.attach(_ctx);
  }

  @override
  void didUpdateWidget(covariant InteractiveChart<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _autoscaleDirty = true;
    _ctx.bumpDataRevision();
    if (widget.data.length != oldWidget.data.length) {
      // R-DATA-9: appending/changing data must not reset pan/zoom.
      final prepended = _prependedCount(oldWidget.data, widget.data);
      _ctx.setSlotCount(widget.data.length, prepended: prepended);
      final startExtent = _gestureStartSlotExtent;
      final startPixel = _gestureStartContentPixelAtFocal;
      if (prepended > 0 && startExtent != null && startPixel != null) {
        // A gesture in progress measures from the content pixel under its
        // start focal point. Older data moved that pixel right by the
        // prepended width, so move the reference too, or the next update
        // would snap the view back by that amount.
        _gestureStartContentPixelAtFocal = startPixel + prepended * startExtent;
      }
    }
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.detach(_ctx);
      _ownedController?.dispose();
      _ownedController = null;
      _attachController();
    }
  }

  /// How many items were inserted before the old first datum (R-DATA-10),
  /// found by binary-searching the old first timestamp in the new, ascending
  /// data. Zero unless older data really was prepended.
  int _prependedCount(List<T> oldData, List<T> newData) {
    if (oldData.isEmpty || newData.length <= oldData.length) {
      return 0;
    }
    final target = widget.timeOf(oldData.first);
    var lo = 0;
    var hi = newData.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (widget.timeOf(newData[mid]).isBefore(target)) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final found = lo < newData.length && widget.timeOf(newData[lo]) == target;
    return found ? lo : 0;
  }

  void _onContextChanged() {
    widget.onVisibleRangeChanged?.call(_ctx.visibleStart, _ctx.visibleEnd);
    // R-TIME-29: a projected (data-less) slot has no datum to report.
    widget.onIndexHighlighted?.call(
      _ctx.highlightedProjectedTime == null ? _ctx.highlightedIndex : null,
    );
  }

  /// Scroll, zoom or the value extent changed: the axes and every layer must
  /// be rebuilt. A highlight change does not come through here; only the
  /// layers that depend on it rebuild (see [_buildLayer]).
  void _onViewChanged() {
    // A still mouse is over another slot once the view has moved under it.
    final hover = _hoverPosition;
    if (hover != null) {
      _updateHighlight(hover);
    }
    // POC simplification of R-PERF-1/R-LAYOUT-2: a real implementation keeps
    // this to render-object markNeedsPaint and never rebuilds the widget
    // tree. Rebuilding here is simple and correct but costs more than
    // necessary on every pan/zoom frame.
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _longPressTimer?.cancel();
    _longPressTimer = null;
    widget.controller?.detach(_ctx);
    _ctx.removeListener(_onContextChanged);
    _ctx.viewChanges.removeListener(_onViewChanged);
    _ownedController?.dispose();
    _ownedController = null;
    _ctx.dispose();
    _scrollGuard.dispose();
    super.dispose();
  }

  Rect? _viewportBounds() {
    final renderObject = _viewportKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  /// Takes on [theme], and recomputes what was derived from the old one.
  void _applyTheme(InteractiveChartThemeData theme) {
    final old = _ctx.theme;
    if (old == theme) {
      return;
    }
    _ctx.theme = theme;
    _autoscaleDirty = true;
    if (old.timeAxis.minLabelSpacing != theme.timeAxis.minLabelSpacing) {
      _lastTickSlotExtentBucket = null;
      _tickMarksByGap.clear();
    }
    // The axis only ever grows, so smaller labels need it to start over.
    if (old.valueAxis.textStyle != theme.valueAxis.textStyle ||
        old.valueAxis.labelPadding != theme.valueAxis.labelPadding ||
        old.valueAxis.initialWidth != theme.valueAxis.initialWidth) {
      _grownValueAxisWidth = null;
    }
  }

  void _recomputeDerivedState() {
    _maybeAutoscale();
    _maybeRebuildTimeTicks();
    _maybeGrowValueAxisWidth();
  }

  void _maybeAutoscale() {
    final reEnabled = _ctx.autoscale && !_wasAutoscaling;
    _wasAutoscaling = _ctx.autoscale;
    if (_ctx.autoscale) {
      final s = _ctx.visibleStart;
      final e = _ctx.visibleEnd;
      if (s != _lastAutoscaleStart ||
          e != _lastAutoscaleEnd ||
          widget.data.length != _lastDataLength ||
          _autoscaleDirty ||
          reEnabled) {
        _autoscaleDirty = false;
        _lastAutoscaleStart = s;
        _lastAutoscaleEnd = e;
        _lastDataLength = widget.data.length;

        final extent = _combinedExtent(start: s, end: e);
        var (lo, hi) = extent ?? (0.0, 1.0);
        if (lo == hi) {
          lo -= 0.5;
          hi += 0.5;
        }
        final pad = (hi - lo) * _ctx.theme.autoscalePadding;
        final top = hi + pad;
        final reserved = extent == null ? 0.0 : _reservedBottomFraction();
        // Stretched downwards, so that `lo - pad` sits on top of the strip.
        _ctx
          ..reservedBottomFraction = reserved
          ..setValueExtent(top - (top - (lo - pad)) / (1 - reserved), top);
      }
    } else {
      _ctx.reservedBottomFraction = 0;
    }
    _ctx.valueTicks = niceValueTicks(
      _ctx.valueMin,
      _ctx.valueMax,
      targetCount: _ctx.theme.valueAxis.tickCount,
    );
  }

  /// The union of every layer's extent over `[start, end)`, or null if none
  /// contributes one.
  ValueRange? _combinedExtent({required int start, required int end}) {
    double? lo, hi;
    for (final layer in widget.layers) {
      final r = _extentOf(layer: layer, start: start, end: end);
      if (r == null) {
        continue;
      }
      lo = lo == null ? r.$1 : math.min(lo, r.$1);
      hi = hi == null ? r.$2 : math.max(hi, r.$2);
    }
    return lo == null || hi == null ? null : (lo, hi);
  }

  /// The tallest strip a layer reserves at the bottom of the viewport.
  double _reservedBottomFraction() {
    var reserved = 0.0;
    for (final layer in widget.layers) {
      final fraction = layer.reservedBottomFractionFor(_ctx.theme);
      if (fraction < 1) {
        reserved = math.max(reserved, fraction);
      }
    }
    return reserved;
  }

  /// [layer]'s extent over `[start, end)`. A very wide range (zoomed out
  /// well past a pixel per slot) is combined from cached per-block extents,
  /// so a pan does not rescan every visible datum.
  ValueRange? _extentOf({
    required ChartLayer<T> layer,
    required int start,
    required int end,
  }) {
    if (end - start <= _blockedExtentThreshold) {
      return layer.extentFor(data: widget.data, start: start, end: end);
    }
    final data = widget.data;
    return _ctx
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

  static double _quantizeSlotExtent(double slotExtent) {
    // R-TIME-11: quantise to steps-per-doubling so a sustained pinch doesn't
    // flicker the tick set every frame.
    const stepsPerDoubling = 6.0;
    final log2 = math.log(slotExtent) / math.ln2;
    return (log2 * stepsPerDoubling).round() / stepsPerDoubling;
  }

  /// Selects the time marks (R-TIME-7) for the current zoom, if anything they
  /// depend on changed since they were last selected: the zoom bucket, the
  /// data length or the projected-slot count. Panning and value-axis changes
  /// leave them alone.
  ///
  /// When the data changed, the time-tick source is brought up to date first
  /// ([_refreshTickSource]), and only then are the marks selected again. A
  /// pure zoom therefore costs one selection pass and no `timeOf` calls, and a
  /// bar appended by a live feed maps only that bar.
  void _maybeRebuildTimeTicks() {
    if (widget.data.isEmpty) {
      _ctx.timeTicks = const [];
      return;
    }
    final bucket = _quantizeSlotExtent(_ctx.slotExtent);
    // The overscroll region grows and shrinks with the viewport width, so the
    // projected marks must follow (a window made wider needs labels further
    // right). Rounded up to a multiple of 16 so a continuous resize does not
    // rebuild the whole set on every pixel.
    final projectedCount = (_ctx.projectedSlotCount + 15) ~/ 16 * 16;
    if (bucket == _lastTickSlotExtentBucket &&
        widget.data.length == _lastTickSlotCount &&
        projectedCount == _lastTickProjectedCount) {
      return;
    }
    _lastTickSlotExtentBucket = bucket;
    _lastTickSlotCount = widget.data.length;
    _lastTickProjectedCount = projectedCount;

    final data = widget.data;
    if (!identical(_tickSource, data) ||
        _tickRealCount != data.length ||
        _tickSourceProjected != projectedCount) {
      _refreshTickSource(data, projectedCount);
    }
    _ctx.timeTicks = _tickMarksAt(_ctx.slotExtent);
  }

  /// The marks for [slotExtent], selected from the current source unless they
  /// already were for its slot gap.
  List<TickMark> _tickMarksAt(double slotExtent) {
    final spacing = _ctx.theme.timeAxis.minLabelSpacing;
    final gap = tickIndexGap(slotExtent, minLabelSpacingPx: spacing);
    final known = _tickMarksByGap[gap];
    if (known != null) {
      return known;
    }
    if (_tickMarksByGap.length >= _maxCachedTickSelections) {
      _tickMarksByGap.remove(_tickMarksByGap.keys.firstOrNull);
    }
    final marks = buildTickMarks(
      times: _tickTimes,
      realCount: _tickRealCount,
      slotExtent: slotExtent,
      minLabelSpacingPx: spacing,
      candidates: _tickCandidates,
    );
    _tickMarksByGap[gap] = marks;
    return marks;
  }

  /// Brings the time-tick source ([_tickTimes] and [_tickCandidates]) up to
  /// date with [data] and [projectedCount], doing as little as the change
  /// allows:
  ///
  /// - the same list of the same length (only the projected count changed):
  ///   the real times and weights are reused as they are;
  /// - the old series with bars added at its end: only the new bars are
  ///   mapped through `timeOf` and weighed;
  /// - a new list with the same times (a live price, delivered as a new list):
  ///   every bar is mapped to find that out, and nothing else is done;
  /// - anything else (a prepend, a shorter or different series): every bar is
  ///   mapped and weighed again.
  ///
  /// Otherwise the projected times, their weights and the candidate grouping
  /// are recomputed, since they depend on the end of the series, and the
  /// marks selected so far are dropped.
  ///
  /// "Same series" and "appended" are judged without scanning the data. A list
  /// is the same series when it is the very same instance and length. It is
  /// an append when its first bar and the last bar already known have the
  /// times they had, and it is longer. An edit that changes neither of those
  /// two times, inside a list that stays the same instance or that grows,
  /// goes unnoticed, as it did before this cache existed (ticks were only
  /// rebuilt on a length or zoom change); a caller that rewrites times in the
  /// middle of a series should pass a series of a different length or start.
  void _refreshTickSource(List<T> data, int projectedCount) {
    final known = _tickReal;
    final sameSeries =
        known != null &&
        identical(_tickSource, data) &&
        known.length == data.length;
    // Appended: the same first and last-known bars, and more after them.
    final appended =
        known != null &&
        known.isNotEmpty &&
        data.length > known.length &&
        widget.timeOf(data.first) == known.first &&
        widget.timeOf(data[known.length - 1]) == known.last;
    final List<DateTime> real;
    if (appended) {
      real = known;
      for (var i = known.length; i < data.length; i++) {
        known.add(widget.timeOf(data[i]));
      }
    } else if (sameSeries) {
      real = known;
    } else {
      real = [for (final d in data) widget.timeOf(d)];
      if (projectedCount == _tickSourceProjected && listEquals(real, known)) {
        _tickSource = data;
        return;
      }
      _tickReal = real;
      _tickRealWeights = [];
    }
    final realWeights = _tickRealWeights
      ..addAll(tickWeightsFrom(times: real, start: _tickRealWeights.length));

    final times = [...real, ...projectTimes(real, projectedCount)];
    final weights = [
      ...realWeights,
      ...tickWeightsFrom(times: times, start: realWeights.length),
    ];
    _tickTimes = times;
    _tickCandidates = TickCandidates.fromWeights(weights);
    _tickRealCount = real.length;
    _tickSource = data;
    _tickSourceProjected = projectedCount;
    _tickMarksByGap.clear();
  }

  void _maybeGrowValueAxisWidth() {
    if (widget.valueAxis == null) {
      return;
    }
    var measured = math.max(
      widget.valueAxis!.minWidth ?? _ctx.theme.valueAxis.minWidth,
      measureValueAxisWidth(_ctx, widget.valueAxis!, textScaler: _textScaler),
    );
    for (final layer in widget.layers) {
      measured = math.max(
        measured,
        layer.measureValueAxisOverlayWidth(
          ctx: _ctx,
          data: widget.data,
          textScaler: _textScaler,
        ),
      );
    }
    if (measured > _valueAxisWidth) {
      // Grow-only (R-AXIS-5); scheduled post-frame since this mutates state
      // read during the layout pass currently in progress.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _grownValueAxisWidth = measured);
        }
      });
    }
  }

  // --- gestures -------------------------------------------------------

  void _onScaleStart(ScaleStartDetails details) {
    _gestureStartSlotExtent = _ctx.slotExtent;
    // A lone finger's recorded touch-down is the focal point the gesture
    // started from, before the slop was crossed. It is only valid for a
    // gesture that has been a single pointer throughout: once a pinch has
    // happened, the finger left on screen has moved on, and the live focal
    // point is the right one.
    final singlePointerGesture =
        details.pointerCount == 1 && !_multiTouchSinceFirstDown;
    final focalX = singlePointerGesture && _lastPointerDownX != null
        ? _lastPointerDownX!
        : details.localFocalPoint.dx;
    _gestureStartFocalX = focalX;
    _gestureStartFocalY = singlePointerGesture && _lastPointerDownY != null
        ? _lastPointerDownY!
        : details.localFocalPoint.dy;
    _appliedDy = 0;
    _verticalPanEngaged = false;
    _isPlainPan = false;
    _gestureStartContentPixelAtFocal = _ctx.scrollOffset + focalX;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_crosshairActive) {
      _isPlainPan = false;
      return; // the finger is dragging the crosshair, not the chart
    }
    final startExtent = _gestureStartSlotExtent;
    final startContentPixel = _gestureStartContentPixelAtFocal;
    if (startExtent == null || startContentPixel == null) {
      return;
    }

    final domainIndexAtFocal = startContentPixel / startExtent;
    final newSlotExtent = widget.zoomEnabled
        ? (startExtent * details.scale).clamp(
            widget.minSlotExtent,
            widget.maxSlotExtent,
          )
        : startExtent;

    // With panning on, the content under the gesture's start focal point
    // follows the fingers. With panning off, a zoom stays anchored at the
    // *start* focal point, so a one-finger drag (scale 1) cannot scroll.
    final focalX = widget.panEnabled
        ? details.localFocalPoint.dx
        : (_gestureStartFocalX ?? details.localFocalPoint.dx);
    final newContentPixelAtFocal = domainIndexAtFocal * newSlotExtent;
    final newScrollOffset = newContentPixelAtFocal - focalX;

    _ctx.setSlotExtentAndScroll(newSlotExtent, newScrollOffset);
    _isPlainPan = widget.panEnabled && newSlotExtent == startExtent;

    if (widget.panEnabled) {
      // Cumulative from the gesture's start.
      final total =
          details.localFocalPoint.dy -
          (_gestureStartFocalY ?? details.localFocalPoint.dy);
      if (!_verticalPanEngaged) {
        final horizontal =
            (details.localFocalPoint.dx -
                    (_gestureStartFocalX ?? details.localFocalPoint.dx))
                .abs();
        if (total.abs() >=
            math.max(
              widget.verticalPanThreshold,
              horizontal * _verticalPanDominance,
            )) {
          _verticalPanEngaged = true;
          // The first stretch, up to the minimum, is not applied: the pan
          // starts smoothly instead of jumping to catch up. Anything beyond
          // it (a fast flick can cover a lot in one update) is.
          _appliedDy =
              total.sign * math.min(total.abs(), widget.verticalPanThreshold);
        }
      }
      if (_verticalPanEngaged) {
        _ctx.panValueByPixels(total - _appliedDy);
        _appliedDy = total;
      }
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _gestureStartSlotExtent = null;
    _gestureStartFocalX = null;
    _gestureStartFocalY = null;
    _verticalPanEngaged = false;
    _gestureStartContentPixelAtFocal = null;
    // A finger lifted from a pinch ends a gesture too, and the ones left
    // start the next: only the last one to go can throw the chart.
    if (_isPlainPan &&
        details.pointerCount == 0 &&
        !_multiTouchSinceFirstDown &&
        _gestureKind != PointerDeviceKind.mouse) {
      _startMomentum(details.velocity.pixelsPerSecond.dx);
    }
    _isPlainPan = false;
  }

  // --- momentum -----------------------------------------------------------

  /// Lets the chart glide on at [velocity], the horizontal speed it was let go
  /// at in logical pixels a second, until it runs out of speed, reaches the
  /// end of the scroll range or something else moves the view.
  void _startMomentum(double velocity) {
    if (!widget.momentumEnabled || velocity.abs() < kMinFlingVelocity) {
      return;
    }
    // Content follows the finger, so the scroll offset moves the other way.
    _momentum = FrictionSimulation(
      _momentumDrag,
      0,
      -velocity.clamp(-kMaxFlingVelocity, kMaxFlingVelocity),
      tolerance: const Tolerance(velocity: _momentumEndSpeed),
    );
    _momentumPosition = 0;
    _momentumJumps = _ctx.jumps;
    _ticker
      ..stop()
      ..start();
  }

  void _onMomentumTick(Duration elapsed) {
    final momentum = _momentum;
    if (momentum == null ||
        !widget.panEnabled ||
        !widget.momentumEnabled ||
        _ctx.jumps != _momentumJumps) {
      _stopMomentum();
      return;
    }
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final position = momentum.x(seconds);
    final delta = position - _momentumPosition;
    _momentumPosition = position;
    final target = _ctx.scrollOffset + delta;
    if (delta != 0) {
      _ctx.panBy(delta);
    }
    final hitEnd = (_ctx.scrollOffset - target).abs() > 1e-6;
    if (hitEnd || momentum.isDone(seconds)) {
      _stopMomentum();
    }
  }

  /// Ends a momentum pan where it is, if there is one.
  void _stopMomentum() {
    if (_momentum == null) {
      return;
    }
    _ticker.stop();
    // Rebuilt so the layers take taps again (see [_buildLayers]).
    setState(() => _momentum = null);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollInertiaCancelEvent) {
      _stopMomentum(); // fingers put back on the trackpad
    }
    if (event is! PointerScrollEvent) {
      return;
    }
    _stopMomentum();
    final dx = event.scrollDelta.dx;
    final dy = event.scrollDelta.dy;
    // TradingView-style: a vertical-dominant wheel/trackpad scroll zooms x,
    // anchored at the pointer — this is the primary way to zoom, no modifier
    // needed. A horizontal-dominant scroll (trackpad, or shift+wheel) pans x
    // instead; vertical panning stays drag-only (see _onScaleUpdate).
    if (widget.zoomEnabled && dy != 0 && dy.abs() >= dx.abs()) {
      final factor = math.exp(-dy * 0.0015);
      final focalX = event.localPosition.dx;
      final domainIndexAtFocal = _ctx.fractionalIndexAtViewportX(focalX);
      final newSlotExtent = (_ctx.slotExtent * factor).clamp(
        widget.minSlotExtent,
        widget.maxSlotExtent,
      );
      final newScrollOffset = domainIndexAtFocal * newSlotExtent - focalX;
      _ctx.setSlotExtentAndScroll(newSlotExtent, newScrollOffset);
    } else if (widget.panEnabled) {
      // Zoom disabled, or a horizontal-dominant scroll: pan instead, falling
      // back to `dy` for mice with no horizontal scroll axis.
      _ctx.panBy(dx != 0 ? dx : dy);
    }
  }

  // --- touch crosshair ---------------------------------------------------
  //
  // A tap places the crosshair; a long press shows it and then follows the
  // finger until release. This uses raw pointer events rather than gesture
  // recognisers on purpose: a recogniser that is hit everywhere joins every
  // touch's gesture arena and delays pan and pinch recognition by a touch
  // slop. While the crosshair is being dragged, pan and zoom updates are
  // ignored instead.

  Timer? _longPressTimer;
  int? _touchPointer;
  Offset? _touchDownPosition;
  Duration? _touchDownTime;
  bool _crosshairActive = false;

  /// Where the mouse is over the viewport, if it is.
  Offset? _hoverPosition;

  void _onTouchDown(PointerDownEvent event) {
    if (!mounted) {
      return; // a gesture that began before this chart was removed
    }
    if (!widget.crosshairEnabled || event.kind == PointerDeviceKind.mouse) {
      return;
    }
    if (_touchPointer != null) {
      // A second finger: this is a pinch, not a crosshair gesture.
      _endTouchCrosshair(clear: true);
      return;
    }
    _touchPointer = event.pointer;
    _touchDownPosition = event.localPosition;
    _touchDownTime = event.timeStamp;
    _longPressTimer = Timer(kLongPressTimeout, () {
      final at = _touchDownPosition;
      if (at != null && mounted) {
        _crosshairActive = true;
        _updateHighlight(at);
      }
    });
  }

  void _onTouchMove(PointerMoveEvent event) {
    if (!mounted) {
      return; // a gesture that began before this chart was removed
    }
    if (event.pointer != _touchPointer) {
      return;
    }
    final downAt = _touchDownPosition;
    if (_crosshairActive) {
      _updateHighlight(event.localPosition);
    } else if (downAt != null &&
        (event.localPosition - downAt).distance > kTouchSlop) {
      _longPressTimer?.cancel(); // it is a drag, not a long press
      _longPressTimer = null;
    }
  }

  void _onTouchUp(PointerUpEvent event) {
    if (!mounted) {
      return; // a gesture that began before this chart was removed
    }
    if (event.pointer != _touchPointer) {
      return;
    }
    final downAt = _touchDownPosition;
    final downTime = _touchDownTime;
    if (downAt == null || downTime == null) {
      return; // both are set together with the tracked pointer
    }
    final wasActive = _crosshairActive;
    final moved = (event.localPosition - downAt).distance > kTouchSlop;
    final quick = event.timeStamp - downTime < kLongPressTimeout;
    _endTouchCrosshair(clear: wasActive);
    if (!wasActive && !moved && quick && !_touchStoppedMomentum) {
      _updateHighlight(event.localPosition); // a tap
    }
  }

  void _onTouchCancel(PointerCancelEvent event) {
    if (!mounted) {
      return; // a gesture that began before this chart was removed
    }
    if (event.pointer == _touchPointer) {
      _endTouchCrosshair(clear: _crosshairActive);
    }
  }

  void _endTouchCrosshair({required bool clear}) {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _touchPointer = null;
    _touchDownPosition = null;
    _touchDownTime = null;
    _crosshairActive = false;
    if (clear) {
      _clearHighlight();
    }
  }

  void _updateHighlight(Offset localPosition) {
    if (!widget.crosshairEnabled) {
      return;
    }
    final index = _ctx.indexAtViewportX(localPosition.dx);
    if (index < 0) {
      _ctx.setHighlighted(null);
      return;
    }
    if (index < widget.data.length) {
      _ctx.setHighlighted(index, pointer: localPosition);
    } else {
      final projected = projectTimes(
        _tailTimes(),
        index - widget.data.length + 1,
      );
      _ctx.setHighlighted(
        index,
        projectedTime: projected.lastOrNull,
        pointer: localPosition,
      );
    }
  }

  /// The slot at [index] as a tick mark, whether or not it has a label.
  TickMark _tickMarkAt(int index) {
    final time = _timeAt(index);
    return TickMark(
      index: index,
      time: time,
      // R-TIME-2: the first datum opens with maximum context.
      weight: index <= 0
          ? TickMarkWeight.year
          : timeWeight(_timeAt(index - 1), time),
      projected: index >= widget.data.length,
    );
  }

  DateTime _timeAt(int index) {
    final data = widget.data;
    if (index < data.length) {
      return widget.timeOf(data[index]);
    }
    final projected = projectTimes(_tailTimes(), index - data.length + 1);
    return projected.lastOrNull ?? DateTime.now();
  }

  /// The times of the newest data, as many as [projectTimes] reads to infer
  /// the cadence. Mapping the whole series on every hover move would make the
  /// crosshair cost grow with the data length.
  List<DateTime> _tailTimes() {
    final data = widget.data;
    final from = math.max(0, data.length - _projectionSampleSize - 1);
    return [for (var i = from; i < data.length; i++) widget.timeOf(data[i])];
  }

  /// How many intervals [projectTimes] samples to infer the cadence (its
  /// default `sampleSize`).
  static const _projectionSampleSize = 100;

  void _clearHighlight() => _ctx.setHighlighted(null);

  // --- axis gutter scroll/drag-to-zoom (R-ZOOM-2, R-SCROLL-6..8) --------
  //
  // TradingView-style: scrolling or dragging on the time axis zooms x
  // (time); scrolling or dragging on the value axis zooms y (value),
  // switching autoscale off; double-tapping the value axis restores it.
  // Each event re-anchors on the pointer's *current* position against the
  // *current* _ctx state (like the main viewport's plain-wheel zoom), so
  // there is no gesture-start bookkeeping and no drift across many events.

  void _zoomTimeAxisAt(double focalX, double factor) {
    final domainIndexAtFocal = _ctx.fractionalIndexAtViewportX(focalX);
    final newSlotExtent = (_ctx.slotExtent * factor).clamp(
      widget.minSlotExtent,
      widget.maxSlotExtent,
    );
    final newContentPixelAtFocal = domainIndexAtFocal * newSlotExtent;
    final newScrollOffset = newContentPixelAtFocal - focalX;
    _ctx.setSlotExtentAndScroll(newSlotExtent, newScrollOffset);
  }

  void _onTimeAxisPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) {
      return;
    }
    _zoomTimeAxisAt(
      event.localPosition.dx,
      math.exp(-event.scrollDelta.dy * 0.0015),
    );
  }

  void _onTimeAxisDragUpdate(DragUpdateDetails details) {
    _zoomTimeAxisAt(
      details.localPosition.dx,
      math.exp(details.delta.dx * 0.008),
    );
  }

  void _zoomValueAxisAt(double focalY, double factor) {
    _ctx.zoomValueExtent(factor, _ctx.valueOfViewportY(focalY));
  }

  void _onValueAxisPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) {
      return;
    }
    _zoomValueAxisAt(
      event.localPosition.dy,
      math.exp(event.scrollDelta.dy * 0.0015),
    );
  }

  void _onValueAxisDragUpdate(DragUpdateDetails details) {
    _zoomValueAxisAt(
      details.localPosition.dy,
      math.exp(-details.delta.dy * 0.008),
    );
  }

  Widget _wrapTimeAxisGutter(Widget child) {
    if (!widget.zoomEnabled) {
      return child;
    }
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerSignal: _onTimeAxisPointerSignal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: _onTimeAxisDragUpdate,
        child: child,
      ),
    );
  }

  Widget _wrapValueAxisGutter(Widget child) {
    if (!widget.zoomEnabled) {
      return child;
    }
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerSignal: _onValueAxisPointerSignal,
      // ignore: saropa_lints/avoid_gesture_only_interactions -- drag zoom is pointer only
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: _onValueAxisDragUpdate,
        onDoubleTap: () => _ctx.setAutoscale(true),
        child: child,
      ),
    );
  }

  // --- build ------------------------------------------------------------

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // ignore: saropa_lints/avoid_assert_in_production -- debug-only hint
      assert(() {
        if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
          throw FlutterError.fromParts([
            ErrorSummary("InteractiveChart was given unbounded constraints."),
            ErrorDescription(
              "It fills the space it is given, so it needs a bounded width "
              "and height, but it received $constraints.",
            ),
            ErrorHint(
              "Wrap it in a SizedBox, Expanded, Flexible or AspectRatio, or "
              "give its scrollable parent a fixed extent.",
            ),
          ]);
        }
        return true;
      }(), "InteractiveChart requires bounded constraints.");
      _textScaler = MediaQuery.textScalerOf(context);
      _applyTheme(InteractiveChartTheme.of(context));
      // An axis is only laid out when the chart is big enough to hold it and
      // still leave a viewport; in a tiny (or animating-from-zero) chart it
      // is dropped rather than overflowing.
      final valueAxis = widget.valueAxis;
      final timeAxis = widget.timeAxis;
      final showValueAxis =
          widget.valueAxis != null && constraints.maxWidth > _valueAxisWidth;
      final showTimeAxis =
          widget.timeAxis != null && constraints.maxHeight > _timeAxisHeight;
      final valueAxisWidth = showValueAxis ? _valueAxisWidth : 0.0;
      final timeAxisHeight = showTimeAxis ? _timeAxisHeight : 0.0;
      final viewportWidth = math.max<double>(
        0,
        constraints.maxWidth - valueAxisWidth,
      );
      final viewportHeight = math.max<double>(
        0,
        constraints.maxHeight - timeAxisHeight,
      );

      _ctx
        ..valueAxisPlacement = showValueAxis ? valueAxis?.placement : null
        ..timeAxisPlacement = showTimeAxis ? timeAxis?.placement : null
        ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
        ..setViewportSize(viewportWidth, viewportHeight);
      _recomputeDerivedState();

      final viewport = SizedBox(
        key: _viewportKey,
        width: viewportWidth,
        height: viewportHeight,
        child: ClipRect(child: _buildLayers(viewportWidth, viewportHeight)),
      );

      final valueAxisWidget = !showValueAxis || valueAxis == null
          ? null
          : SizedBox(
              width: _valueAxisWidth,
              height: viewportHeight,
              child: _wrapValueAxisGutter(
                Stack(
                  children: [
                    Positioned.fill(
                      child: ValueAxisView(ctx: _ctx, config: valueAxis),
                    ),
                    ..._axisOverlays(
                      (layer) => layer.buildValueAxisOverlay(
                        size: Size(_valueAxisWidth, viewportHeight),
                        ctx: _ctx,
                        data: widget.data,
                      ),
                    ),
                  ],
                ),
              ),
            );

      final timeAxisWidget = !showTimeAxis || timeAxis == null
          ? null
          : SizedBox(
              height: _timeAxisHeight,
              width: viewportWidth,
              child: _wrapTimeAxisGutter(
                Stack(
                  children: [
                    Positioned.fill(
                      child: TimeAxisView(ctx: _ctx, config: timeAxis),
                    ),
                    ..._axisOverlays(
                      (layer) => layer.buildTimeAxisOverlay(
                        size: Size(viewportWidth, _timeAxisHeight),
                        ctx: _ctx,
                        data: widget.data,
                      ),
                    ),
                  ],
                ),
              ),
            );

      final valueOnRight =
          (widget.valueAxis?.placement ?? ValueAxisPlacement.right) ==
          ValueAxisPlacement.right;
      final timeOnBottom =
          (widget.timeAxis?.placement ?? TimeAxisPlacement.bottom) ==
          TimeAxisPlacement.bottom;

      Widget row(Widget middle) => Row(
        children: [
          if (!valueOnRight) SizedBox(width: valueAxisWidth),
          Expanded(child: middle),
          if (valueOnRight) SizedBox(width: valueAxisWidth),
        ],
      );

      final mainRow = Row(
        children: [
          if (!valueOnRight && valueAxisWidget != null) valueAxisWidget,
          Expanded(child: viewport),
          if (valueOnRight && valueAxisWidget != null) valueAxisWidget,
        ],
      );

      return SizedBox(
        width: constraints.maxWidth,
        height: constraints.maxHeight,
        child: DecoratedBox(
          // Paints nothing without a colour, and stays in the tree either way.
          decoration: BoxDecoration(color: _ctx.theme.backgroundColor),
          child: Column(
            children: [
              if (!timeOnBottom && timeAxisWidget != null) row(timeAxisWidget),
              Expanded(child: mainRow),
              if (timeOnBottom && timeAxisWidget != null) row(timeAxisWidget),
            ],
          ),
        ),
      );
    },
  );

  /// One layer in its own repaint boundary, so repainting one (the
  /// crosshair, say) does not repaint the others. A layer that reads the
  /// highlight is rebuilt on its own whenever the highlight changes.
  Widget _buildLayer(ChartLayer<T> layer, Size size) => RepaintBoundary(
    child: _follows(layer)
        ? ListenableBuilder(
            listenable: _changesFor(layer),
            builder: (context, _) =>
                layer.build(size: size, ctx: _ctx, data: widget.data),
          )
        : layer.build(size: size, ctx: _ctx, data: widget.data),
  );

  /// Whether [layer] is rebuilt as the crosshair moves.
  bool _follows(ChartLayer<T> layer) =>
      layer.dependsOnHighlight || layer.dependsOnPointer;

  Listenable _changesFor(ChartLayer<T> layer) => layer.dependsOnPointer
      ? Listenable.merge([_ctx.highlightChanges, _ctx.pointerChanges])
      : _ctx.highlightChanges;

  /// The layers' overlays on one axis gutter. A layer that follows the
  /// crosshair keeps its place even while it draws nothing, so that it can
  /// draw later without the chart being rebuilt.
  List<Widget> _axisOverlays(Widget? Function(ChartLayer<T> layer) build) => [
    for (final layer in widget.layers)
      if (_follows(layer))
        Positioned.fill(
          child: RepaintBoundary(
            child: ListenableBuilder(
              listenable: _changesFor(layer),
              builder: (context, _) => build(layer) ?? const SizedBox.shrink(),
            ),
          ),
        )
      else if (build(layer) case final overlay?)
        Positioned.fill(child: overlay),
  ];

  Widget _buildLayers(double width, double height) {
    final size = Size(width, height);
    // While the chart glides, a touch stops it and is not meant for whatever
    // happens to pass under the finger, as in any Flutter scrollable.
    Widget stack = IgnorePointer(
      ignoring: _momentum != null,
      child: Stack(
        children: [
          for (final layer in widget.layers)
            Positioned.fill(child: _buildLayer(layer, size)),
        ],
      ),
    );

    if (widget.crosshairEnabled) {
      // ignore: saropa_lints/avoid_hover_only -- Listener below handles touch
      stack = MouseRegion(
        onHover: (event) {
          _hoverPosition = event.localPosition;
          _updateHighlight(event.localPosition);
        },
        onExit: (_) {
          _hoverPosition = null;
          _clearHighlight();
        },
        child: stack,
      );
    }

    return Listener(
      onPointerSignal: _onPointerSignal,
      onPointerDown: (event) {
        if (!mounted) {
          return;
        }
        _activePointers++;
        _gestureKind = event.kind;
        _touchStoppedMomentum = _momentum != null;
        _stopMomentum();
        if (_activePointers == 1) {
          _lastPointerDownX = event.localPosition.dx;
          _lastPointerDownY = event.localPosition.dy;
          _multiTouchSinceFirstDown = false;
        } else {
          _multiTouchSinceFirstDown = true;
        }
        _onTouchDown(event);
      },
      onPointerPanZoomStart: (event) {
        _gestureKind = event.kind;
        _multiTouchSinceFirstDown = false;
        _stopMomentum();
      },
      onPointerMove: _onTouchMove,
      onPointerUp: (event) {
        _activePointers = math.max(0, _activePointers - 1);
        _onTouchUp(event);
      },
      onPointerCancel: (event) {
        _activePointers = math.max(0, _activePointers - 1);
        _onTouchCancel(event);
      },
      child: GestureDetector(
        // Opaque so pan and zoom work anywhere in the viewport. The default
        // defers to the children, which left empty space dead whenever the
        // crosshair's mouse region (itself always hit) was not present.
        behavior: HitTestBehavior.opaque,
        onScaleStart: (widget.panEnabled || widget.zoomEnabled)
            ? _onScaleStart
            : null,
        onScaleUpdate: (widget.panEnabled || widget.zoomEnabled)
            ? _onScaleUpdate
            : null,
        onScaleEnd: (widget.panEnabled || widget.zoomEnabled)
            ? _onScaleEnd
            : null,
        child: stack,
      ),
    );
  }
}
