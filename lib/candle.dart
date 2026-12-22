import "package:equatable/equatable.dart";
import "package:flutter/foundation.dart";

/// Demo-only OHLCV datum. Not part of the library's public API — the whole
/// point of R-DATA-1 is that callers bring their own type. The demo data
/// generators live in `demo_candles.dart`.
@immutable
final class Candle with Equatable {
  const Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
    this.ma20 = double.nan,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;
  final double ma20;

  /// Returns a copy with the given [time], [open], [high], [low], [close],
  /// [volume] and [ma20] replaced; omitted ones keep their current value.
  Candle copyWith({
    DateTime? time,
    double? open,
    double? high,
    double? low,
    double? close,
    double? volume,
    double? ma20,
  }) => Candle(
    time: time ?? this.time,
    open: open ?? this.open,
    high: high ?? this.high,
    low: low ?? this.low,
    close: close ?? this.close,
    volume: volume ?? this.volume,
    ma20: ma20 ?? this.ma20,
  );

  // The time is compared as an instant, not as a DateTime, so a UTC and a
  // local value for the same moment are equal.
  @override
  List<Object?> get props => [
    time.microsecondsSinceEpoch,
    open,
    high,
    low,
    close,
    volume,
    ma20,
  ];

  @override
  bool get stringify => true;

  @override
  String toString() =>
      "Candle($time, open: $open, high: $high, low: $low, close: $close, volume: $volume, ma20: $ma20)";
}
