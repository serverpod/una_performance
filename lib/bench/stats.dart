import 'dart:math' as math;
import 'dart:ui';

import 'subject.dart';

/// Percentiles of one frame phase, in milliseconds.
class Spread {
  const Spread({
    required this.p50,
    required this.p90,
    required this.p99,
    required this.max,
    required this.mean,
  });

  factory Spread.of(List<double> values) {
    if (values.isEmpty) {
      return const Spread(p50: 0, p90: 0, p99: 0, max: 0, mean: 0);
    }
    final sorted = [...values]..sort();
    double at(double p) {
      final i = ((sorted.length - 1) * p).round();
      return sorted[i];
    }

    return Spread(
      p50: at(.5),
      p90: at(.9),
      p99: at(.99),
      max: sorted.last,
      mean: sorted.reduce((a, b) => a + b) / sorted.length,
    );
  }

  final double p50;
  final double p90;
  final double p99;
  final double max;
  final double mean;

  Map<String, double> toJson() => {
    'p50': _round(p50),
    'p90': _round(p90),
    'p99': _round(p99),
    'max': _round(max),
    'mean': _round(mean),
  };
}

double _round(double v) => (v * 100).roundToDouble() / 100;

double _ms(Duration d) => d.inMicroseconds / 1000;

/// The result of one scenario in one mode.
class RunResult {
  RunResult({
    required this.mode,
    required this.scenario,
    required this.budgetMs,
    required List<FrameTiming> timings,
  }) : frames = timings.length,
       build = Spread.of([for (final t in timings) _ms(t.buildDuration)]),
       raster = Spread.of([for (final t in timings) _ms(t.rasterDuration)]),
       total = Spread.of([for (final t in timings) _ms(t.totalSpan)]),
       missed = timings
           .where(
             (t) =>
                 _ms(t.buildDuration) > budgetMs ||
                 _ms(t.rasterDuration) > budgetMs,
           )
           .length,
       fps = _fps(timings);

  final SubjectMode mode;
  final Scenario scenario;
  final double budgetMs;
  final int frames;
  final Spread build;
  final Spread raster;
  final Spread total;

  /// Frames whose build or raster took longer than one refresh interval:
  /// Flutter's own definition of a missed (janky) frame.
  final int missed;

  /// Frames per second over the frames' own span, from the first vsync to
  /// the last raster end. Only meaningful while something moves all the
  /// time (the scroll); an overlay holds still while it is open.
  final double fps;

  /// The slowest build or raster of any frame.
  double get worst => math.max(build.max, raster.max);

  double get missedPercent => frames == 0 ? 0 : missed * 100 / frames;

  static double _fps(List<FrameTiming> timings) {
    if (timings.length < 2) return 0;
    final first = timings.first.timestampInMicroseconds(FramePhase.vsyncStart);
    final last = timings.last.timestampInMicroseconds(FramePhase.vsyncStart);
    final seconds = (last - first) / 1e6;
    if (seconds <= 0) return 0;
    return (timings.length - 1) / seconds;
  }

  Map<String, Object> toJson() => {
    'mode': mode.name,
    'scenario': scenario.name,
    'frames': frames,
    'fps': _round(fps),
    'missedFrames': missed,
    'missedPercent': _round(missedPercent),
    'budgetMs': _round(budgetMs),
    'buildMs': build.toJson(),
    'rasterMs': raster.toJson(),
    'worstMs': _round(worst),
    'totalMs': total.toJson(),
  };
}

/// Percent by which [value] is above [baseline] (positive is slower).
double relative(double value, double baseline) =>
    baseline == 0 ? 0 : (value - baseline) * 100 / baseline;

/// The refresh interval of the main display, in milliseconds.
double frameBudgetMs() {
  final displays = PlatformDispatcher.instance.displays;
  final rate = displays.isEmpty ? 60.0 : displays.first.refreshRate;
  return 1000 / math.max(30, rate);
}
