import "dart:math" as math;

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/time_axis/time_axis_config.dart";
import "package:interactive_chart/src/time_axis/time_axis_gutter.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";
import "package:interactive_chart/src/value_axis/value_axis.dart";
import "package:interactive_chart/src/value_axis/value_axis_config.dart";
import "package:interactive_chart/src/value_axis/value_axis_gutter.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";
import "package:interactive_chart/src/chart_anchor.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/controller.dart";
import "package:interactive_chart/src/gestures/chart_gestures.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/time_axis/slot_times.dart";
import "package:interactive_chart/src/time_axis/time_tick_cache.dart";
import "package:interactive_chart/src/value_axis/value_ticks.dart";
import "package:interactive_chart/src/value_axis/autoscaler.dart";
import "package:interactive_chart/src/widgets/chart_frame.dart";
import "package:interactive_chart/src/widgets/layer_stack.dart";
import "package:interactive_chart/src/typedefs/index_range.dart";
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
  ///
  /// It can be a new list or the same one changed in place, as long as the
  /// chart is rebuilt right after the change.
  final List<T> data;
  final DateTime Function(T datum) timeOf;
  final List<ChartLayer<T>> layers;

  /// Where the chart opens. Read once when the chart is created, and applied
  /// when it first has data, or has data again after it was emptied; changing
  /// it later does not move the view.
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

  /// Called with the range of data that is in view, `start` up to but not
  /// including `end`: once after the first layout, and then whenever it
  /// changes, whether by a pan or zoom, new data or another size. The indexes
  /// also change when older data is put in front of the bars in view.
  final void Function(int start, int end)? onVisibleRangeChanged;
  final void Function(int? index)? onIndexHighlighted;

  @override
  State<InteractiveChart<T>> createState() => _InteractiveChartState<T>();
}

class _InteractiveChartState<T> extends State<InteractiveChart<T>> {
  late final InteractiveChartContext _ctx;
  InteractiveChartController? _ownedController;

  double _valueAxisWidth = 56;
  static const double _timeAxisBaseHeight = 22;

  /// Set at the start of each build so the axis measurements honour the
  /// user's text scale.
  TextScaler _textScaler = TextScaler.noScaling;

  /// The time axis grows with the text scale (never below its base height).
  double get _timeAxisHeight =>
      _timeAxisBaseHeight * math.max(1.0, _textScaler.scale(1));

  // Kept here rather than made in build: what they remember from frame to
  // frame is what keeps a pan or zoom cheap.
  final _autoscaler = Autoscaler<T>();
  final _timeTicks = TimeTickCache<T>();

  /// The first datum at the last update, null if there was none. Kept because
  /// a list that was changed in place no longer has it.
  ({T datum})? _first;

  /// What [InteractiveChart.onVisibleRangeChanged] was last called with.
  IndexRange? _reportedRange;

  SlotTimes<T> get _slotTimes =>
      SlotTimes(data: widget.data, timeOf: widget.timeOf);

  /// Keeps the state inside the viewport (the layers' and a gesture in
  /// progress) when an axis comes, goes or changes sides.
  final _viewportKey = GlobalKey();

  @override
  void initState() {
    super.initState();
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
    _ctx.tickMarkAt = (index) => _slotTimes.markAt(index);
    _rememberFirst();
    _attachController();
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

  void _rememberFirst() {
    final data = widget.data;
    _first = data.isEmpty ? null : (datum: data.first);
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
    _autoscaler.markDirty();
    _ctx.bumpDataRevision();
    final highlight = (_ctx.highlightedIndex, _ctx.highlightedProjectedTime);
    // Compared with what the chart last saw, not with the old widget's data:
    // that is the same list when it was changed in place.
    if (widget.data.length != _ctx.slotCount) {
      // R-DATA-9: appending/changing data must not reset pan/zoom.
      final first = _first;
      final prepended = first == null
          ? 0
          : _slotTimes.prependedSince(
              oldFirst: first.datum,
              oldLength: _ctx.slotCount,
            );
      _ctx
        ..setSlotCount(widget.data.length, prepended: prepended)
        ..refreshHighlight(_slotTimes.projectedTimeAt);
    }
    if (!widget.crosshairEnabled && oldWidget.crosshairEnabled) {
      _ctx.dropHighlight();
    }
    if (highlight != (_ctx.highlightedIndex, _ctx.highlightedProjectedTime)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _ctx.announceHighlight();
        }
      });
    }
    _rememberFirst();
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.detach(_ctx);
      _ownedController?.dispose();
      _ownedController = null;
      _attachController();
    }
  }

  void _onContextChanged() {
    _reportVisibleRange();
    // R-TIME-29: a projected (data-less) slot has no datum to report.
    widget.onIndexHighlighted?.call(
      _ctx.highlightedProjectedTime == null ? _ctx.highlightedIndex : null,
    );
  }

  void _reportVisibleRange() {
    final range = (_ctx.visibleStart, _ctx.visibleEnd);
    if (range != _reportedRange) {
      _reportedRange = range;
      widget.onVisibleRangeChanged?.call(range.$1, range.$2);
    }
  }

  /// Reports a range that new data or another size changed. After the frame,
  /// as a listener may set state.
  void _reportVisibleRangeAfterBuild() {
    if ((_ctx.visibleStart, _ctx.visibleEnd) != _reportedRange) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Unless something else reported it since.
        if (mounted && (_ctx.visibleStart, _ctx.visibleEnd) != _reportedRange) {
          _reportVisibleRange();
          _ctx.announceRange();
        }
      });
    }
  }

  /// Scroll, zoom or the value extent changed: the axes and every layer must
  /// be rebuilt. A highlight change does not come through here; only the
  /// layers that depend on it rebuild (see [LayerStack]).
  void _onViewChanged() {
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
    widget.controller?.detach(_ctx);
    _ctx.removeListener(_onContextChanged);
    _ctx.viewChanges.removeListener(_onViewChanged);
    _ownedController?.dispose();
    _ownedController = null;
    _ctx.dispose();
    super.dispose();
  }

  /// Brings everything derived from the data and the view up to date: the
  /// value extent, the marks on both axes and the gutter width. In this order,
  /// as each step reads what the one before it set.
  void _recomputeDerivedState() {
    _autoscaler.update(ctx: _ctx, data: widget.data, layers: widget.layers);
    _ctx
      ..valueTicks = niceValueTicks(_ctx.valueMin, _ctx.valueMax)
      ..timeTicks = _timeTicks.marksFor(
        data: widget.data,
        timeOf: widget.timeOf,
        dataRevision: _ctx.dataRevision,
        slotExtent: _ctx.slotExtent,
        projectedSlotCount: _ctx.projectedSlotCount,
      );
    _maybeGrowValueAxisWidth();
  }

  void _maybeGrowValueAxisWidth() {
    if (widget.valueAxis == null) {
      return;
    }
    var measured = math.max(
      widget.valueAxis!.minWidth,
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
          setState(() => _valueAxisWidth = measured);
        }
      });
    }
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
      _reportVisibleRangeAfterBuild();

      final viewportSize = Size(viewportWidth, viewportHeight);
      return SizedBox(
        width: constraints.maxWidth,
        height: constraints.maxHeight,
        child: ChartFrame(
          viewport: SizedBox.fromSize(
            key: _viewportKey,
            size: viewportSize,
            child: ClipRect(
              child: ChartGestures(
                ctx: _ctx,
                projectedTimeAt: (index) => _slotTimes.projectedTimeAt(index),
                panEnabled: widget.panEnabled,
                momentumEnabled: widget.momentumEnabled,
                zoomEnabled: widget.zoomEnabled,
                crosshairEnabled: widget.crosshairEnabled,
                verticalPanThreshold: widget.verticalPanThreshold,
                child: LayerStack<T>(
                  layers: widget.layers,
                  size: viewportSize,
                  ctx: _ctx,
                  data: widget.data,
                ),
              ),
            ),
          ),
          valueAxis: !showValueAxis || valueAxis == null
              ? null
              : ValueAxisGutter<T>(
                  config: valueAxis,
                  size: Size(valueAxisWidth, viewportHeight),
                  zoomEnabled: widget.zoomEnabled,
                  layers: widget.layers,
                  ctx: _ctx,
                  data: widget.data,
                ),
          valueAxisWidth: valueAxisWidth,
          valueAxisPlacement: valueAxis?.placement ?? ValueAxisPlacement.right,
          timeAxis: !showTimeAxis || timeAxis == null
              ? null
              : TimeAxisGutter<T>(
                  config: timeAxis,
                  size: Size(viewportWidth, timeAxisHeight),
                  zoomEnabled: widget.zoomEnabled,
                  layers: widget.layers,
                  ctx: _ctx,
                  data: widget.data,
                ),
          timeAxisPlacement: timeAxis?.placement ?? TimeAxisPlacement.bottom,
        ),
      );
    },
  );
}
