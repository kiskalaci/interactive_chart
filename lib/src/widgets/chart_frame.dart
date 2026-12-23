import "package:flutter/widgets.dart";
import "package:interactive_chart/src/time_axis/time_axis_placement.dart";
import "package:interactive_chart/src/value_axis/value_axis_placement.dart";

/// Places the axis gutters around the viewport.
///
/// The viewport moves within the tree when an axis comes, goes or changes
/// sides, so it needs a [GlobalKey] to keep the state inside it.
class ChartFrame extends StatelessWidget {
  const ChartFrame({
    required this.viewport,
    required this.valueAxis,
    required this.valueAxisWidth,
    required this.valueAxisPlacement,
    required this.timeAxis,
    required this.timeAxisPlacement,
    super.key,
  });

  final Widget viewport;

  /// Null for a chart that shows no value axis.
  final Widget? valueAxis;

  /// The width of [valueAxis], kept free next to the time axis too. Zero
  /// without a value axis.
  final double valueAxisWidth;
  final ValueAxisPlacement valueAxisPlacement;

  /// Null for a chart that shows no time axis.
  final Widget? timeAxis;
  final TimeAxisPlacement timeAxisPlacement;

  @override
  Widget build(BuildContext context) {
    final valueAxis = this.valueAxis;
    final timeAxis = this.timeAxis;
    final timeRow = timeAxis == null
        ? null
        : _row(
            middle: timeAxis,
            side: SizedBox(width: valueAxisWidth),
          );
    final timeOnBottom = timeAxisPlacement == TimeAxisPlacement.bottom;
    return Column(
      children: [
        if (!timeOnBottom && timeRow != null) timeRow,
        Expanded(
          child: _row(middle: viewport, side: valueAxis),
        ),
        if (timeOnBottom && timeRow != null) timeRow,
      ],
    );
  }

  /// [middle] with [side] on the value axis' side of it.
  Widget _row({required Widget middle, required Widget? side}) {
    final sideOnRight = valueAxisPlacement == ValueAxisPlacement.right;
    return Row(
      children: [
        if (!sideOnRight && side != null) side,
        Expanded(child: middle),
        if (sideOnRight && side != null) side,
      ],
    );
  }
}
