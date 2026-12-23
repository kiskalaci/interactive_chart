import "package:interactive_chart/interactive_chart.dart";
import "package:intl/intl.dart";

final _year = DateFormat.y();
final _month = DateFormat.MMM();
final _day = DateFormat.d();
final _hourMinute = DateFormat.Hm();
final _hourMinuteSecond = DateFormat.Hms();

/// Locale-aware time-axis label for a mark of the given [weight]: the year,
/// the month name, the day of the month, `HH:mm`, or `HH:mm:ss` for a mark
/// inside a minute. Without the seconds, the marks within one minute of a
/// series with shorter bars would all read the same. Shared by the use cases
/// so they format the axis the same way.
String formatTimeMark(DateTime t, TickMarkWeight weight) {
  if (weight >= TickMarkWeight.year) {
    return _year.format(t);
  }
  if (weight >= TickMarkWeight.month) {
    return _month.format(t);
  }
  if (weight >= TickMarkWeight.day) {
    return _day.format(t);
  }
  if (weight >= TickMarkWeight.minute1) {
    return _hourMinute.format(t);
  }
  return _hourMinuteSecond.format(t);
}
