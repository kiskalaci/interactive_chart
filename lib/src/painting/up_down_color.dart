import "package:flutter/widgets.dart";

/// The default colour of a datum that closed at or above its open.
const Color defaultUpColor = Color(0xFF22C55E);

/// The default colour of a datum that closed below its open.
const Color defaultDownColor = Color(0xFFEF4444);

/// The default colour of a candle's stem (its wick) and of an OHLC bar, up or
/// down.
const Color defaultStemColor = Color(0xFF9E9E9E);

/// A colour resolver for `CandleLayer.colorOf` and `HistogramLayer.colorOf`:
/// [upColor] (green) for a datum that closed at or above its open, [downColor]
/// (red) for one that closed below it.
///
/// ```dart
/// HistogramLayer<Candle>(
///   valueOf: (c) => c.volume,
///   colorOf: upDownColor(openOf: (c) => c.open, closeOf: (c) => c.close),
/// )
/// ```
Color Function(T datum) upDownColor<T>({
  required double Function(T datum) openOf,
  required double Function(T datum) closeOf,
  Color upColor = defaultUpColor,
  Color downColor = defaultDownColor,
}) =>
    (datum) => closeOf(datum) >= openOf(datum) ? upColor : downColor;
