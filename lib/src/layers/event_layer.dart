// ignore_for_file: saropa_lints/require_hover_states -- no hover styling here

import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/typedefs/chart_event.dart";
import "package:interactive_chart/src/typedefs/event_overlay_config.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/widgets/event_card.dart";

export "package:interactive_chart/src/typedefs/chart_event.dart";
export "package:interactive_chart/src/typedefs/event_overlay_config.dart";

/// Marks financial events on the chart with small icons, one per event, at
/// the day they happened on. Tapping an icon opens a card in the middle of
/// the chart with the event's title and description and a close button.
///
/// Icons rest on the bottom of the viewport, [bottomInsetFraction] of its
/// height up, so they can sit just above a bottom strip such as a
/// `HistogramLayer`'s (pass its `heightFraction`). Several events on the same
/// day stack upwards. When the chart is zoomed out so far that the icons of
/// neighbouring days would overlap, those icons are hidden until it is zoomed
/// back in. Put the layer after the other layers, so its icons and
/// card are drawn on top of them.
///
/// A day with no datum (a weekend, say) gets no marker, and events outside
/// the visible range are not built. Purely additive: it does not take part in
/// autoscale. The open card is remembered by the event, so it survives pans,
/// zooms and new data, and closes if its event is removed from [events].
class EventLayer<T> extends ChartLayer<T> {
  const EventLayer({
    required this.events,
    required this.timeOf,
    this.bottomInsetFraction = 0,
    this.iconSize = 14,
    this.iconColor = const Color(0xFFFFFFFF),
    this.overlay = const EventOverlayConfig(),
    this.overlayBuilder,
    this.onEventTap,
  }) : assert(
         bottomInsetFraction >= 0 && bottomInsetFraction < 1,
         "bottomInsetFraction must be in [0, 1)",
       );

  /// Key of the card (default or custom) while it is open.
  static const overlayKey = ValueKey("chart-event-overlay");

  /// Key of the default card's close button.
  static const closeButtonKey = ValueKey("chart-event-close");

  /// The events to mark, in any order.
  final List<ChartEvent> events;

  /// The time of a datum, to find the datum of an event's day.
  final DateTime Function(T datum) timeOf;

  /// How far above the bottom of the viewport the lowest icon rests, as a
  /// fraction of the viewport height.
  final double bottomInsetFraction;

  /// Size of the glyph inside the marker. The marker is a little larger.
  final double iconSize;

  /// Colour of the glyph.
  final Color iconColor;

  /// Look of the default details card.
  final EventOverlayConfig overlay;

  /// Builds the card in place of the default one, for full control. Call
  /// `close` to dismiss it. The dimmed barrier is still drawn around it.
  final Widget Function(
    BuildContext context,
    ChartEvent event,
    VoidCallback close,
  )?
  overlayBuilder;

  /// Called when a marker is tapped, before the card opens.
  final void Function(ChartEvent event)? onEventTap;

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) => _EventLayerView<T>(layer: this, size: size, ctx: ctx, data: data);

  /// Index of the first datum on the same calendar day as [day], or null.
  int? _slotOfDay(List<T> data, DateTime day) {
    int key(DateTime t) => t.year * 10000 + t.month * 100 + t.day;
    final target = key(day);
    var lo = 0;
    var hi = data.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (key(timeOf(data[mid])) < target) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo < data.length && key(timeOf(data[lo])) == target ? lo : null;
  }
}

class _EventLayerView<T> extends StatefulWidget {
  const _EventLayerView({
    required this.layer,
    required this.size,
    required this.ctx,
    required this.data,
  });

  final EventLayer<T> layer;
  final Size size;
  final InteractiveChartContext ctx;
  final List<T> data;

  @override
  State<_EventLayerView<T>> createState() => _EventLayerViewState<T>();
}

class _EventLayerViewState<T> extends State<_EventLayerView<T>> {
  /// The event whose card is open. A notifier, so that opening and closing
  /// the card does not rebuild the markers.
  final _selected = ValueNotifier<ChartEvent?>(null);

  void _open(ChartEvent event) {
    widget.layer.onEventTap?.call(event);
    _selected.value = event;
  }

  void _close() => _selected.value = null;

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layer = widget.layer;
    final ctx = widget.ctx;
    final size = widget.size;

    final markerSize = layer.iconSize + 8;
    const gap = 2.0;
    final baseline = size.height * (1 - layer.bottomInsetFraction);

    // Events by slot, in the order given, so same-day events stack stably.
    final bySlot = <int, List<ChartEvent>>{};
    for (final event in layer.events) {
      final slot = layer._slotOfDay(widget.data, event.time);
      if (slot != null) {
        (bySlot[slot] ??= []).add(event);
      }
    }

    // Zoomed out far enough, neighbouring days' icons would overlap. Those
    // are left out (all the icons that touch, not just some of them), so the
    // result depends only on the zoom, never on where the chart is panned.
    final slots = bySlot.keys.toList()..sort();
    final crowded = <int>{};
    for (var i = 1; i < slots.length; i++) {
      if ((slots[i] - slots[i - 1]) * ctx.slotExtent < markerSize) {
        crowded
          ..add(slots[i - 1])
          ..add(slots[i]);
      }
    }

    final markers = <Widget>[];
    for (final MapEntry(key: slot, value: stack) in bySlot.entries) {
      if (crowded.contains(slot) ||
          slot < ctx.visibleStart - 1 ||
          slot > ctx.visibleEnd) {
        continue;
      }
      final x = ctx.xOf(slot);
      final copies = <ChartEvent, int>{};
      for (final (k, event) in stack.indexed) {
        // The same event can be in the list twice; keys must still differ.
        final copy = copies[event] = (copies[event] ?? -1) + 1;
        markers.add(
          // ignore: saropa_lints/prefer_positioned_directional -- chart x, no RTL
          Positioned(
            key: copy == 0 ? ValueKey(event) : ValueKey((event, copy)),
            left: x - markerSize / 2,
            top: baseline - (k + 1) * markerSize - k * gap,
            width: markerSize,
            height: markerSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _open(event),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: event.color,
                ),
                alignment: Alignment.center,
                child: Icon(
                  event.icon,
                  size: layer.iconSize,
                  color: layer.iconColor,
                  semanticLabel: event.title,
                ),
              ),
            ),
          ),
        );
      }
    }

    return Stack(
      children: [
        ...markers,
        // Empty while no card is open, and then lets pointers through.
        Positioned.fill(
          child: ValueListenableBuilder<ChartEvent?>(
            valueListenable: _selected,
            builder: (context, selected, _) =>
                selected != null && layer.events.contains(selected)
                ? _buildOverlay(context, selected)
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  Widget _buildOverlay(BuildContext context, ChartEvent event) {
    final layer = widget.layer;
    final config = layer.overlay;
    final card =
        layer.overlayBuilder?.call(context, event, _close) ??
        EventCard(
          event: event,
          config: config,
          onClose: _close,
          closeButtonKey: EventLayer.closeButtonKey,
        );
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: config.dismissOnBarrierTap ? _close : null,
            child: ColoredBox(color: config.barrierColor),
          ),
        ),
        Center(
          // Swallows taps on the card, so they do not reach the barrier.
          child: GestureDetector(
            key: EventLayer.overlayKey,
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            // Nor does the wheel zoom the chart behind a card that scrolls.
            child: Listener(
              onPointerSignal: widget.ctx.claimSignal,
              child: card,
            ),
          ),
        ),
      ],
    );
  }
}
