import "dart:math" as math;

import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:interactive_chart/src/chart_anchor.dart";
import "package:interactive_chart/src/painting/pixel_snap.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";
import "package:interactive_chart/src/time_axis/time_ticks.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";

/// Shared render/interaction state for one `InteractiveChart`.
///
/// Deliberately generic over nothing: it knows about slots, pixels and
/// timestamps only. Anything datum-shaped (accessors, extents) is computed
/// by the widget/layers and pushed in via the setters below, mirroring the
/// requirements' separation between the context (§5) and layers (§8).
///
/// Listeners of the context itself hear about every change. Two narrower
/// listenables split them by kind, so a change only rebuilds what reads it:
/// [viewChanges] for scroll, zoom and the value extent, and
/// [highlightChanges] for the crosshair's slot. Moving the crosshair then
/// rebuilds the crosshair alone, not every candle on screen.
class InteractiveChartContext extends ChangeNotifier {
  InteractiveChartContext({
    this.initialAnchor = ChartAnchor.right,
    double slotExtent = 8,
    this.minSlotExtent = 1,
    this.maxSlotExtent = 64,
  }) : _slotExtent = slotExtent.clamp(minSlotExtent, maxSlotExtent);

  ChartAnchor initialAnchor;
  final double minSlotExtent;

  final _view = _Signal();
  final _highlight = _Signal();
  final _pointer = _Signal();
  final _range = _Signal();

  /// Notifies when the view changes: scroll, zoom, the value extent or
  /// autoscale. Never for a highlight change.
  Listenable get viewChanges => _view;

  /// Notifies when [highlightedIndex] or [highlightedProjectedTime] changes,
  /// and for nothing else.
  Listenable get highlightChanges => _highlight;

  /// Notifies when [pointer] moves within the highlighted slot.
  Listenable get pointerChanges => _pointer;

  /// Notifies when new data or another size changed the visible range. That
  /// happens during a build, so listeners of the context itself do not hear of
  /// it; a pan or zoom is told to them, and not here.
  Listenable get rangeChanges => _range;

  /// Tells the listeners of [rangeChanges]. Call it after the frame, as a
  /// listener may set state.
  void announceRange() => _range.fire();

  void _notifyView() {
    _view.fire();
    notifyListeners();
  }

  final double maxSlotExtent;

  bool _initialAnchorApplied = false;

  double _slotExtent;
  double get slotExtent => _slotExtent;

  double _scrollOffset = 0;
  double get scrollOffset => _scrollOffset;

  /// Physical pixels per logical pixel, which [snap] rounds to. Set by the
  /// chart on every build.
  double devicePixelRatio = 1;

  /// [value] (logical pixels) rounded to the nearest physical pixel. A thin
  /// line or a rectangle edge drawn there is crisp; between two pixels it is
  /// smeared over both, and shimmers while it moves.
  double snap(double value) => snapToPixel(value, devicePixelRatio);

  /// [scrollOffset] as it is drawn: on a physical pixel, so a pan moves
  /// everything by whole pixels. [scrollOffset] itself stays exact, so nothing
  /// is lost over many small moves.
  double get snappedScrollOffset => snap(_scrollOffset);

  double viewportWidth = 0;
  double viewportHeight = 0;

  int slotCount = 0;

  /// Bumped every time the chart's parent rebuilds it (new data, data edited
  /// in place, or new layers). Anything cached from the data, such as a
  /// layer's painted geometry, is stale once it changes.
  int get dataRevision => _dataRevision;
  int _dataRevision = 0;

  final _caches = <Object, Object?>{};

  /// A value derived from the current data, created by [create] on first use
  /// and kept under [key] until the data changes ([bumpDataRevision]). Layers
  /// use it for indexes over their data, keyed by themselves.
  V cached<V>(Object key, V Function() create) {
    final value = _caches.putIfAbsent(key, create);
    if (value is V) {
      return value;
    }
    throw StateError("The value cached under $key is not a $V");
  }

  /// The data may have changed: bumps [dataRevision] and drops everything
  /// [cached].
  void bumpDataRevision() {
    _dataRevision++;
    _caches.clear();
  }

  /// [visibleStart, visibleEnd) clamped to real data — never includes a
  /// projected slot (R-TIME-27).
  int visibleStart = 0;
  int visibleEnd = 0;

  bool autoscale = true;
  double valueMin = 0;
  double valueMax = 1;

  /// The share of the viewport's height that the value extent leaves free at
  /// the bottom, for the layers' `reservedBottomFraction`. Zero while
  /// [autoscale] is off: a manual extent can put any value there.
  double reservedBottomFraction = 0;

  /// Where the axes are, null for an axis the chart does not have. Set by the
  /// chart on every build.
  ValueAxisPlacement? valueAxisPlacement;
  TimeAxisPlacement? timeAxisPlacement;

  /// Describes the slot at an index, real or projected. Set by the chart.
  TickMark Function(int index)? tickMarkAt;

  List<double> valueTicks = const [];
  List<TickMark> timeTicks = const [];

  int? highlightedIndex;
  DateTime? highlightedProjectedTime;

  /// Where the pointer that placed the highlight is, in viewport coordinates.
  Offset? pointer;

  /// How far past the newest datum overscroll is allowed (R-SCROLL-4).
  double get maxOverscrollPx => viewportWidth * 0.5;

  /// How many projected (data-less) slots the overscroll region can hold.
  int get projectedSlotCount =>
      minSlotExtent > 0 ? (maxOverscrollPx / minSlotExtent).ceil() : 0;

  double get contentExtent => slotCount * _slotExtent;

  double get minScrollOffset => 0;

  double get maxScrollOffset => math.max(
    minScrollOffset,
    contentExtent - viewportWidth + maxOverscrollPx,
  );

  /// While set, the view is pinned to a position that depends on the viewport
  /// width (the newest datum against the right edge), and is re-applied when
  /// the width changes. Without it, a value-axis gutter that grows after the
  /// view was placed (wider labels for a new range) narrows the viewport and
  /// leaves the newest bar slightly out of view. Any scroll, zoom or data
  /// change drops the pin.
  double Function()? _pin;

  /// Pins the view to the offset [offsetFor] returns, now and whenever the
  /// viewport width changes, until the user or the data moves it.
  // ignore: use_setters_to_change_properties -- pins to a computed offset
  void pinTo(double Function() offsetFor) {
    _pin = offsetFor;
  }

  // ignore: saropa_lints/require_notify_listeners -- runs during layout
  void setViewportSize(double width, double height) {
    if (viewportWidth == width && viewportHeight == height) {
      return;
    }
    viewportHeight = height;
    // Read before the width and the anchor state change below.
    final needsRepin = _initialAnchorApplied && viewportWidth != width;
    viewportWidth = width;
    _applyInitialAnchorIfNeeded();
    if (needsRepin && _pin != null) {
      _scrollOffset = _pin!();
    }
    _clampScroll();
    _recomputeVisibleRange();
  }

  /// How many slots were inserted before the first one so far. A gesture in
  /// progress uses it to follow the content it started on, whose index grows
  /// when older data lands.
  int get prependedSlots => _prependedSlots;
  int _prependedSlots = 0;

  /// [prepended] is how many slots were inserted before the previous first
  /// one (R-DATA-10): the scroll offset moves by that many slots so the
  /// visible candles stay exactly where they were, and the highlight with them.
  /// Follow it with [refreshHighlight].
  // ignore: saropa_lints/require_notify_listeners -- runs during build
  void setSlotCount(int count, {int prepended = 0}) {
    if (slotCount == count) {
      return;
    }
    slotCount = count;
    if (_initialAnchorApplied) {
      _pin = null; // the data moved: the view no longer follows the edge
    }
    if (count == 0) {
      // Nothing is left of the old position, so new data opens like the first.
      _initialAnchorApplied = false;
    }
    if (_initialAnchorApplied && prepended > 0) {
      _scrollOffset += prepended * _slotExtent;
      _prependedSlots += prepended;
      final highlighted = highlightedIndex;
      if (highlighted != null) {
        highlightedIndex = highlighted + prepended;
      }
    }
    _applyInitialAnchorIfNeeded();
    _clampScroll();
    _recomputeVisibleRange();
  }

  /// Scrolls to [initialAnchor] the first time the viewport has a real size
  /// and there is data — i.e. once, so later data changes never reset pan/zoom
  /// (R-DATA-9), unless the data was emptied in between.
  // ignore: saropa_lints/require_notify_listeners -- callers run in build
  void _applyInitialAnchorIfNeeded() {
    if (_initialAnchorApplied || viewportWidth <= 0 || slotCount == 0) {
      return;
    }
    _initialAnchorApplied = true;
    if (initialAnchor == ChartAnchor.left) {
      _scrollOffset = minScrollOffset;
    } else {
      _scrollOffset = maxScrollOffset;
      pinTo(() => maxScrollOffset);
    }
  }

  /// Sets slot extent (zoom) and scroll offset together, anchored — the
  /// caller is expected to have derived both from a single gesture-start
  /// reference (see the widget's scale-gesture handler) so a combined
  /// pan+pinch never drifts.
  void setSlotExtentAndScroll(double newSlotExtent, double newScrollOffset) {
    _pin = null;
    _jumps++;
    _slotExtent = clampSlotExtent(newSlotExtent);
    _scrollOffset = newScrollOffset;
    _clampScroll();
    _recomputeVisibleRange();
    _notifyView();
  }

  /// [extent] within the zoom limits.
  double clampSlotExtent(double extent) =>
      extent.clamp(minSlotExtent, maxSlotExtent);

  /// Zooms x by [factor], keeping the content under the viewport x [focalX]
  /// where it is. `factor > 1` widens the slots (zoom in).
  void zoomAt(double focalX, double factor) {
    final indexAtFocal = fractionalIndexAtViewportX(focalX);
    final newSlotExtent = clampSlotExtent(_slotExtent * factor);
    setSlotExtentAndScroll(
      newSlotExtent,
      indexAtFocal * newSlotExtent - focalX,
    );
  }

  /// Whether [panBy] would move the view, which it does not at either end.
  bool canPanBy(double deltaContentPx) =>
      _withinScrollLimits(_scrollOffset + deltaContentPx) != _scrollOffset;

  void panBy(double deltaContentPx) {
    _pin = null;
    _scrollOffset += deltaContentPx;
    _clampScroll();
    _recomputeVisibleRange();
    _notifyView();
  }

  /// Pans the value extent by a screen-space pixel delta, switching out of
  /// autoscale into a manual extent — the value-axis counterpart of [panBy].
  /// Positive [deltaPx] (pointer/content moving down) shifts the visible
  /// value window down, matching direct-manipulation drag semantics.
  void panValueByPixels(double deltaPx) {
    final span = valueMax - valueMin;
    // A purely horizontal drag has no vertical movement and must not drop
    // the chart out of autoscale.
    if (deltaPx == 0 || span <= 0 || viewportHeight <= 0) {
      return;
    }
    final deltaValue = deltaPx / viewportHeight * span;
    autoscale = false;
    valueMin += deltaValue;
    valueMax += deltaValue;
    _notifyView();
  }

  /// How often the view was placed somewhere ([jumpTo], or a zoom) rather than
  /// moved along ([panBy]). A momentum pan stops when this changes: something
  /// else has taken over the view.
  int get jumps => _jumps;
  int _jumps = 0;

  void jumpTo(double offset) {
    _pin = null;
    _jumps++;
    _scrollOffset = offset;
    _clampScroll();
    _recomputeVisibleRange();
    _notifyView();
  }

  void setHighlighted(int? index, {DateTime? projectedTime, Offset? pointer}) {
    final at = index == null ? null : pointer;
    final moved = this.pointer != at;
    this.pointer = at;
    if (highlightedIndex == index &&
        highlightedProjectedTime == projectedTime) {
      if (moved) {
        _pointer.fire();
      }
      return;
    }
    highlightedIndex = index;
    highlightedProjectedTime = projectedTime;
    _highlight.fire();
    notifyListeners();
  }

  // Public API mirrors Controller.setAutoscale.
  void setAutoscale(bool value) {
    if (autoscale == value) {
      return;
    }
    autoscale = value;
    _notifyView();
  }

  void setValueExtent(double min, double max) {
    valueMin = min;
    valueMax = max;
  }

  /// Zooms the value extent by [factor] around [anchorValue], switching out
  /// of autoscale into a manual extent (R-SCROLL-7) — the value-axis
  /// counterpart of [setSlotExtentAndScroll]'s anchored x zoom. `factor < 1`
  /// shrinks the range (zoom in); `factor > 1` grows it (zoom out). Zooming in
  /// stops at [_minRelativeSpan].
  void zoomValueExtent(double factor, double anchorValue) {
    autoscale = false;
    final limited = factor < 1 ? math.max(factor, _strongestZoomIn()) : factor;
    valueMin = anchorValue - (anchorValue - valueMin) * limited;
    valueMax = anchorValue + (valueMax - anchorValue) * limited;
    _notifyView();
  }

  /// The narrowest value extent that can be zoomed to, as a fraction of the
  /// values in it. Much narrower, and a double cannot tell the axis' ticks
  /// apart.
  static const _minRelativeSpan = 1e-8;

  /// The smallest factor that keeps the value extent from getting narrower
  /// than [_minRelativeSpan]: 1 if it already is, as autoscale may set it.
  double _strongestZoomIn() {
    final span = valueMax - valueMin;
    final narrowest =
        math.max(valueMin.abs(), valueMax.abs()) * _minRelativeSpan;
    return span > narrowest ? narrowest / span : 1;
  }

  /// Lets the owning widget announce state that changed outside of a
  /// gesture (e.g. the very first layout) to controller/callback listeners.
  void announce() => _notifyView();

  /// Brings the highlight in line with a new slot count: it goes if its datum
  /// did, and a projected slot may have a datum by now. Like the other changes
  /// made during a build it tells nobody; see [announceHighlight].
  // ignore: saropa_lints/require_notify_listeners -- runs during build
  void refreshHighlight(DateTime? Function(int index) projectedTimeAt) {
    final index = highlightedIndex;
    if (index == null) {
      return;
    }
    if (highlightedProjectedTime == null && index >= slotCount) {
      dropHighlight();
    } else {
      highlightedProjectedTime = projectedTimeAt(index);
    }
  }

  /// Removes the highlight during a build, without telling anybody.
  // ignore: saropa_lints/require_notify_listeners -- runs during build
  void dropHighlight() {
    highlightedIndex = null;
    highlightedProjectedTime = null;
    pointer = null;
  }

  /// The last wheel or trackpad event that something on top of the chart took.
  PointerEvent? _claimedSignal;

  /// Keeps the chart from zooming or panning on [event]. For something on top
  /// of the layers that scrolls itself, which gets the event first.
  // ignore: use_setters_to_change_properties -- stores the original event
  void claimSignal(PointerSignalEvent event) =>
      _claimedSignal = event.original ?? event;

  bool isClaimed(PointerSignalEvent event) =>
      identical(_claimedSignal, event.original ?? event);

  /// Like [announce], for a highlight that changed during a build. Call it
  /// after the frame, as a listener may set state.
  void announceHighlight() {
    _highlight.fire();
    notifyListeners();
  }

  /// The single `xOf` every layer must use (R-SCALE-2) — index to viewport
  /// pixel, centred on the slot. Time always runs left-to-right; only the
  /// initial scroll position depends on [initialAnchor]. Follows
  /// [snappedScrollOffset], so it is within half a physical pixel of the exact
  /// position.
  double xOf(int index) {
    final contentPixel = index * _slotExtent + _slotExtent / 2;
    return contentPixel - snappedScrollOffset;
  }

  double yOf(double value) {
    final span = valueMax - valueMin;
    if (span <= 0) {
      return viewportHeight / 2;
    }
    return viewportHeight - (value - valueMin) / span * viewportHeight;
  }

  double valueOfViewportY(double viewportY) {
    final span = valueMax - valueMin;
    return valueMin + (viewportHeight - viewportY) / viewportHeight * span;
  }

  /// Fractional index under a viewport-space x — used to anchor zoom.
  double fractionalIndexAtViewportX(double viewportX) =>
      (_scrollOffset + viewportX) / _slotExtent;

  int indexAtViewportX(double viewportX) =>
      fractionalIndexAtViewportX(viewportX).floor();

  // ignore: saropa_lints/require_notify_listeners -- callers notify
  void _clampScroll() => _scrollOffset = _withinScrollLimits(_scrollOffset);

  double _withinScrollLimits(double offset) =>
      offset.clamp(minScrollOffset, math.max(minScrollOffset, maxScrollOffset));

  void _recomputeVisibleRange() {
    if (slotCount == 0 || viewportWidth == 0) {
      visibleStart = 0;
      visibleEnd = 0;
      return;
    }
    // Slot i covers content pixels [i * extent, (i + 1) * extent). It is in
    // view when that interval overlaps [offset, offset + width), so the last
    // slot is the one holding the viewport's right edge — a slot that merely
    // starts at the edge is not visible.
    final first = (_scrollOffset / _slotExtent).floor();
    final end = ((_scrollOffset + viewportWidth) / _slotExtent).ceil();
    visibleStart = first.clamp(0, math.max(0, slotCount - 1));
    visibleEnd = end.clamp(visibleStart, slotCount);
  }

  @override
  void dispose() {
    _view.dispose();
    _highlight.dispose();
    _pointer.dispose();
    _range.dispose();
    super.dispose();
  }
}

/// A [ChangeNotifier] that can be fired from outside.
class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}
