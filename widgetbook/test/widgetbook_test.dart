import "package:flutter/foundation.dart" show TargetPlatform;
import "package:interactive_chart_widgetbook/main.dart";
import "package:material_ui/material_ui.dart" show ThemeData;
import "package:widgetbook/test.dart";
import "package:widgetbook/widgetbook.dart";

/// Opens every story with its default args, on a desktop and a phone, so that
/// one that cannot be built or does not fit fails here. Writes a picture of
/// each to `build/.widgetbook/`.
Future<void> main() {
  // The stories fill the screen, so they need one with a size.
  const desktop = ViewportData(
    name: "Desktop",
    width: 1440,
    height: 900,
    pixelRatio: 1,
    platform: TargetPlatform.macOS,
  );
  const phone = ViewportData(
    name: "Phone",
    width: 390,
    height: 844,
    pixelRatio: 3,
    platform: TargetPlatform.iOS,
  );
  final themes = config.addons!.whereType<ThemeAddon<ThemeData>>().single;
  Mode<ThemeData> theme(String name) =>
      ThemeMode(name, themes.themes[name]!, themes.builder);

  return testWidgetbook(
    Config(
      components: config.components,
      addons: [
        ...config.addons!,
        ViewportAddon(const [desktop, phone]),
      ],
      scenarioConfig: ScenarioConfig(
        definitions: [
          ScenarioDefinition(
            name: "Desktop, light",
            modes: [ViewportMode(desktop), theme("Light")],
          ),
          ScenarioDefinition(
            name: "Phone, dark",
            modes: [ViewportMode(phone), theme("Dark")],
          ),
        ],
      ),
    ),
  );
}
