import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter/physics.dart";
import "package:flutter/scheduler.dart";
import "package:interactive_chart/src/chart_context.dart";

/// Lets the chart glide on after it is let go while moving.
///
/// It moves the view by how far the simulation got since the last frame, never
/// to an absolute offset, so a page of older data arriving under it neither
/// stops it nor makes it jump (R-PAGE-13).
class MomentumPan {
  MomentumPan({
    required TickerProvider vsync,
    required this.ctx,
    required this.isAllowed,
    required this.onActiveChanged,
  }) {
    _ticker = vsync.createTicker(_onTick);
  }

  final InteractiveChartContext ctx;

  /// Whether the chart may glide right now. Checked on every frame, so
  /// switching it off ends a glide.
  final ValueGetter<bool> isAllowed;

  /// Called when a glide starts or ends.
  final VoidCallback onActiveChanged;

  late final Ticker _ticker;
  Simulation? _simulation;
  double _position = 0;
  int _jumps = 0;

  /// The fraction of its speed a glide has left after a second, the same as
  /// Flutter's bouncing scrollables.
  static const _drag = 0.135;

  /// Slower than this, in logical pixels a second, a glide ends. It would only
  /// crawl a few more pixels.
  static const _endSpeed = 8.0;

  bool get isActive => _simulation != null;

  /// Glides on at [velocity], the horizontal speed the chart was let go at in
  /// logical pixels a second, until it runs out of speed, reaches the end of
  /// the scroll range or something else moves the view.
  void start(double velocity) {
    if (!isAllowed() || velocity.abs() < kMinFlingVelocity) {
      return;
    }
    // Content follows the finger, so the scroll offset moves the other way.
    _simulation = FrictionSimulation(
      _drag,
      0,
      -velocity.clamp(-kMaxFlingVelocity, kMaxFlingVelocity),
      tolerance: const Tolerance(velocity: _endSpeed),
    );
    _position = 0;
    _jumps = ctx.jumps;
    _ticker
      ..stop()
      ..start();
    onActiveChanged();
  }

  /// Ends the glide where it is, if there is one.
  void stop() {
    if (_simulation == null) {
      return;
    }
    _ticker.stop();
    _simulation = null;
    onActiveChanged();
  }

  void _onTick(Duration elapsed) {
    final simulation = _simulation;
    if (simulation == null || !isAllowed() || ctx.jumps != _jumps) {
      stop();
      return;
    }
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final position = simulation.x(seconds);
    final delta = position - _position;
    _position = position;
    final target = ctx.scrollOffset + delta;
    if (delta != 0) {
      ctx.panBy(delta);
    }
    final hitEnd = (ctx.scrollOffset - target).abs() > 1e-6;
    if (hitEnd || simulation.isDone(seconds)) {
      stop();
    }
  }

  void dispose() => _ticker.dispose();
}
