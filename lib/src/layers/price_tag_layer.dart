import "package:flutter/widgets.dart";
import "package:interactive_chart/src/chart_context.dart";
import "package:interactive_chart/src/layer.dart";
import "package:interactive_chart/src/painting/anchored_layout.dart";
import "package:interactive_chart/src/painting/label_sizes.dart";
import "package:interactive_chart/src/value_axis/value_ticks.dart";

/// Marks the latest price: a horizontal line across the whole chart at the
/// value of the newest datum, and a tag on the value axis showing that value.
///
/// The "latest" datum is the last one in the dataset, not the last one in
/// view, so the tag keeps showing the current price while the user pans back
/// in time. When that level is scrolled out of the vertical range, the tag
/// sticks to the top or bottom edge of the axis and the line is not drawn.
/// If the newest value is not a number, the newest one that is, is used.
///
/// The tag is only drawn when the chart has a value axis, because that is
/// where it sits; the axis grows to fit it. The value is never rounded:
/// digits past [precision] are cropped (see [truncateToDecimals]).
///
/// Purely decorative, so it never intercepts gestures. It does not
/// contribute to autoscale.
class PriceTagLayer<T> extends ChartLayer<T> {
  const PriceTagLayer({
    required this.valueOf,
    this.precision,
    this.lineColor,
    this.tagColor,
    this.textStyle,
  }) : assert(
         precision == null || precision >= 0,
         "precision must not be negative",
       );

  /// The value of a datum that the tag follows, e.g. a candle's close.
  final double Function(T datum) valueOf;

  /// How many digits to show after the decimal separator. Extra digits are
  /// cropped, never rounded, and missing ones are padded with zeros. Null
  /// takes the theme's, as do the colours and the style below.
  final int? precision;

  /// Colour of the horizontal line.
  final Color? lineColor;

  /// Background of the tag.
  final Color? tagColor;

  /// Style of the tag text.
  final TextStyle? textStyle;

  String _textOf(InteractiveChartContext ctx, double value) {
    final theme = ctx.theme.priceTag;
    final digits = precision ?? theme.precision;
    return theme.formatter?.call(value, digits) ??
        truncateToDecimals(value, digits);
  }

  double? _latestValue(List<T> data) {
    for (var i = data.length - 1; i >= 0; i--) {
      final v = valueOf(data[i]);
      if (v.isFinite) {
        return v;
      }
    }
    return null;
  }

  @override
  Widget build({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final value = _latestValue(data);
    if (value == null) {
      return const SizedBox.shrink();
    }
    final y = ctx.yOf(value);
    if (y < 0 || y > size.height) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: ctx.snap(y),
            width: size.width,
            height: ctx.theme.priceTag.lineWidth,
            child: ColoredBox(color: lineColor ?? ctx.theme.priceTag.lineColor),
          ),
        ],
      ),
    );
  }

  @override
  Widget? buildValueAxisOverlay({
    required Size size,
    required InteractiveChartContext ctx,
    required List<T> data,
  }) {
    final value = _latestValue(data);
    if (value == null) {
      return null;
    }
    final theme = ctx.theme.priceTag;
    final background = tagColor ?? theme.tagColor;
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: ValueTagLayoutDelegate(centerY: ctx.snap(ctx.yOf(value))),
        child: Container(
          padding: theme.padding,
          // A plain colour unless the corners need a decoration.
          color: theme.borderRadius == BorderRadius.zero ? background : null,
          decoration: theme.borderRadius == BorderRadius.zero
              ? null
              : BoxDecoration(
                  color: background,
                  borderRadius: theme.borderRadius,
                ),
          alignment: Alignment.center,
          child: Text(
            _textOf(ctx, value),
            style: textStyle ?? theme.textStyle,
            maxLines: 1,
          ),
        ),
      ),
    );
  }

  @override
  double measureValueAxisOverlayWidth({
    required InteractiveChartContext ctx,
    required List<T> data,
    required TextScaler textScaler,
  }) {
    final value = _latestValue(data);
    if (value == null) {
      return 0;
    }
    final width = LabelSizes.instance
        .of(
          text: _textOf(ctx, value),
          style: textStyle ?? ctx.theme.priceTag.textStyle,
          textScaler: textScaler,
        )
        .width;
    return width + ctx.theme.priceTag.padding.horizontal;
  }
}
