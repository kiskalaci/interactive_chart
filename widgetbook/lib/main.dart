import "package:material_ui/material_ui.dart";
import "package:widgetbook/widgetbook.dart";
import "package:widgetbook_annotation/widgetbook_annotation.dart" as widgetbook;

import "main.directories.g.dart";

void main() {
  runApp(const WidgetbookApp());
}

@widgetbook.App()
class WidgetbookApp extends StatelessWidget {
  const WidgetbookApp({super.key});

  @override
  Widget build(BuildContext context) => Widgetbook.material(
    directories: directories,
    addons: [
      // Not MaterialThemeAddon: that themes Flutter's own Material library,
      // which the material_ui widgets in the use cases do not look up.
      ThemeAddon<ThemeData>(
        themes: [
          WidgetbookTheme(name: "Light", data: ThemeData.light()),
          WidgetbookTheme(name: "Dark", data: ThemeData.dark()),
        ],
        themeBuilder: (context, theme, child) => Theme(
          data: theme,
          child: Material(child: child),
        ),
      ),
    ],
  );
}
