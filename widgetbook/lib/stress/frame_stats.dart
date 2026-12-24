import "dart:collection";
import "dart:math" as math;
import "dart:ui" show FramePhase;

import "package:flutter/scheduler.dart";
import "package:flutter/widgets.dart";

/// Measures the app's own frames, as the engine reports them, over the last
/// [window] frames. Notifies when the engine has delivered new timings, which
/// it does in batches: about once a second in a release build.
class FrameStats extends ChangeNotifier {
  FrameStats() {
    SchedulerBinding.instance.addTimingsCallback(add);
  }

  /// How many frames are kept.
  static const window = 180;

  static const _fallbackRefreshRate = 60.0;

  final _frames = ListQueue<FrameTiming>(window);

  /// The display's time per frame. Displays that do not report a refresh rate
  /// (browsers) count as 60 Hz.
  double get budgetMs {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final rate = views.isEmpty ? 0.0 : views.first.display.refreshRate;
    return Duration.millisecondsPerSecond /
        (rate > 0 ? rate : _fallbackRefreshRate);
  }

  /// Frames per second, or null before there are two frames to compare.
  double? get fps {
    if (_frames.length < 2) {
      return null;
    }
    final span =
        _frames.last.timestampInMicroseconds(FramePhase.vsyncStart) -
        _frames.first.timestampInMicroseconds(FramePhase.vsyncStart);
    return span <= 0
        ? null
        : (_frames.length - 1) * Duration.microsecondsPerSecond / span;
  }

  /// What the UI thread spent on each frame, oldest first: the chart's own
  /// Dart code.
  List<double> get buildMs => [
    for (final frame in _frames) _ms(frame.buildDuration),
  ];

  /// What the raster thread spent on each frame, oldest first.
  List<double> get rasterMs => [
    for (final frame in _frames) _ms(frame.rasterDuration),
  ];

  /// How many of the kept frames took longer than [budgetMs] on either
  /// thread, so could not be ready in time.
  int get late {
    final budget = budgetMs;
    return _frames
        .where(
          (frame) =>
              math.max(_ms(frame.buildDuration), _ms(frame.rasterDuration)) >
              budget,
        )
        .length;
  }

  /// Takes in newly reported [timings].
  void add(List<FrameTiming> timings) {
    for (final timing in timings) {
      if (_frames.length == window) {
        _frames.removeFirst();
      }
      _frames.add(timing);
    }
    notifyListeners();
  }

  static double _ms(Duration duration) =>
      duration.inMicroseconds / Duration.microsecondsPerMillisecond;

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(add);
    super.dispose();
  }
}
