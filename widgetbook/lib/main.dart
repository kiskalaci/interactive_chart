import "package:interactive_chart_widgetbook/components.g.dart";
import "package:material_ui/material_ui.dart";
import "package:widgetbook/widgetbook.dart";

void main() => runWidgetbook(config);

/// The Widgetbook: every demo in `demos/`, in a light or a dark theme.
final config = Config(
  components: components,
  addons: [
    ThemeAddon<ThemeData>(
      {"Light": ThemeData.light(), "Dark": ThemeData.dark()},
      (context, theme, child) => Theme(
        data: theme,
        child: Material(child: child),
      ),
    ),
  ],
);
