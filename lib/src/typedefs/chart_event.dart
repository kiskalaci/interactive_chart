import "package:equatable/equatable.dart";
import "package:flutter/widgets.dart";

/// Something that happened on a day and is worth marking on the chart: a
/// dividend, an earnings report, a revenue release and so on.
///
/// The event belongs to the *day* of [time] (its time of day is ignored) and
/// is drawn at the first datum of that day.
class ChartEvent extends Equatable {
  const ChartEvent({
    required this.time,
    required this.title,
    required this.description,
    required this.icon,
    this.color = const Color(0xFF3B82F6),
  });

  /// The day the event happened on.
  final DateTime time;

  /// Short heading, shown in the details overlay.
  final String title;

  /// The details shown below the title in the overlay.
  final String description;

  /// The glyph drawn in the marker.
  final IconData icon;

  /// Background of the marker.
  final Color color;

  /// A copy with the given fields replaced.
  ChartEvent copyWith({
    DateTime? time,
    String? title,
    String? description,
    IconData? icon,
    Color? color,
  }) => ChartEvent(
    time: time ?? this.time,
    title: title ?? this.title,
    description: description ?? this.description,
    icon: icon ?? this.icon,
    color: color ?? this.color,
  );

  @override
  List<Object?> get props => [time, title, description, icon, color];
}
