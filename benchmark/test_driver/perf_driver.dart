import "dart:convert";
import "dart:io";

import "package:flutter_driver/flutter_driver.dart" as driver;
import "package:integration_test/integration_test_driver.dart";

/// Runs the performance scenarios and writes one `<scenario>.timeline_summary.json`
/// per scenario (plus the raw `.timeline.json`) into `build/perf/`.
Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    if (data == null) {
      return;
    }
    // PERF_OUT picks the output folder, so runs on different platforms do not
    // overwrite each other.
    final out = Directory(Platform.environment["PERF_OUT"] ?? "build/perf")
      ..createSync(recursive: true);
    final summaries = <String, Object?>{};
    for (final entry in data.entries) {
      final value = entry.value as Map<String, dynamic>;
      if (value.containsKey("summary")) {
        // Already summarised in the app (the browser has no timeline).
        summaries[entry.key] = value["summary"];
        continue;
      }
      final timeline = driver.Timeline.fromJson(value);
      final summary = driver.TimelineSummary.summarize(timeline);
      await summary.writeTimelineToFile(
        entry.key,
        destinationDirectory: out.path,
        pretty: true,
      );
      summaries[entry.key] = summary.summaryJson;
    }
    File(
      "${out.path}/summary.json",
    ).writeAsStringSync(const JsonEncoder.withIndent("  ").convert(summaries));
  },
);
