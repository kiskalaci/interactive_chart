// Labels for a CrosshairLayer under test, which has none of its own.
import "package:flutter/widgets.dart";
import "package:interactive_chart/interactive_chart.dart";

CrosshairSlotBuilder valueLabel({Color background = const Color(0xFF111111)}) =>
    (context, tickMark, value) => value == null
    ? const SizedBox.shrink()
    : CrosshairBadge(
        text: truncateToDecimals(value, 2),
        background: background,
      );

CrosshairSlotBuilder timeLabel({Color background = const Color(0xFF111111)}) =>
    (context, tickMark, value) => CrosshairBadge(
      text: CrosshairBadge.formatTime(tickMark.time),
      background: background,
    );
