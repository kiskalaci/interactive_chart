import "package:flutter/foundation.dart";

/// Which animations an `InteractiveChart` plays. Each is off by default
/// (`null` or `false`), so a chart without this behaves exactly as before.
/// [ChartAnimations.smooth] turns them all on with sensible durations.
@immutable
class ChartAnimations {
  const ChartAnimations({
    this.autoscale,
    this.fling = false,
    this.reveal,
    this.latest,
  });

  /// No animations: every change shows at once.
  static const none = ChartAnimations();

  /// All animations, at durations that feel responsive without dragging.
  static const smooth = ChartAnimations(
    autoscale: Duration(milliseconds: 250),
    fling: true,
    reveal: Duration(milliseconds: 700),
    latest: Duration(milliseconds: 250),
  );

  /// How long the value axis takes to settle on a new autoscaled extent: when
  /// a pan brings taller bars into view, or a live tick moves the high or low.
  /// The first layout never animates. Null snaps.
  final Duration? autoscale;

  /// Whether a touch drag keeps the chart gliding after the finger lifts,
  /// slowing down by friction and stopping at the edges. A mouse drag never
  /// flings.
  final bool fling;

  /// How long the first appearance takes to sweep in from the left. Null
  /// shows the chart at once.
  final Duration? reveal;

  /// How long the newest candle or line point takes to move to a new value
  /// when a live tick updates the last datum in place. Layers that support
  /// it (`CandleLayer`, `LineLayer`) tween; a new bar appearing, and a
  /// change to any other datum, never animates. Null snaps.
  final Duration? latest;

  @override
  bool operator ==(Object other) =>
      other is ChartAnimations &&
      other.autoscale == autoscale &&
      other.fling == fling &&
      other.reveal == reveal &&
      other.latest == latest;

  @override
  int get hashCode => Object.hash(autoscale, fling, reveal, latest);
}
