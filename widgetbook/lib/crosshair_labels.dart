import "package:flutter/widgets.dart";
import "package:interactive_chart/interactive_chart.dart";

/// The value label of the demos' crosshairs, cut off after [decimals] places.
CrosshairSlotBuilder valueLabel({
  int decimals = 2,
  BorderRadius borderRadius = BorderRadius.zero,
}) =>
    (context, tickMark, value) => value == null
    ? const SizedBox.shrink()
    : CrosshairBadge(
        text: truncateToDecimals(value, decimals),
        borderRadius: borderRadius,
      );

/// The time label of the demos' crosshairs.
CrosshairSlotBuilder timeLabel({
  BorderRadius borderRadius = BorderRadius.zero,
}) =>
    (context, tickMark, value) => CrosshairBadge(
      text: CrosshairBadge.formatTime(tickMark.time),
      borderRadius: borderRadius,
    );
