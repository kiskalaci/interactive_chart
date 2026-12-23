import "package:flutter/widgets.dart";
import "package:interactive_chart/src/theme/interactive_chart_theme_data.dart";

/// Sets the look of the charts below it, in place of the default one.
class InteractiveChartTheme extends InheritedTheme {
  const InteractiveChartTheme({
    required this.data,
    required super.child,
    this.darkData,
    super.key,
  });

  /// The look; only the light one when there is a [darkData].
  final InteractiveChartThemeData data;

  /// The look while the platform is dark. Null uses [data] in both.
  final InteractiveChartThemeData? darkData;

  /// The look of a chart at [context]: that of the nearest
  /// [InteractiveChartTheme], else the default light or dark look, by the
  /// brightness of the platform.
  static InteractiveChartThemeData of(BuildContext context) {
    final scoped = context
        .dependOnInheritedWidgetOfExactType<InteractiveChartTheme>();
    if (scoped == null) {
      return InteractiveChartThemeData.fromBrightness(_brightnessOf(context));
    }
    final dark = scoped.darkData;
    return dark != null && _brightnessOf(context) == Brightness.dark
        ? dark
        : scoped.data;
  }

  static Brightness _brightnessOf(BuildContext context) =>
      MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      InteractiveChartTheme(data: data, darkData: darkData, child: child);

  @override
  bool updateShouldNotify(InteractiveChartTheme oldWidget) =>
      data != oldWidget.data || darkData != oldWidget.darkData;
}
