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

/// The display's refresh as the app sees it: measured from the gaps
/// between frames while it asks for one every vsync, beside what the
/// platform reports (the web always reports 60).
class Refresh {
  const Refresh({required this.intervalMs, required this.reportedHz});

  /// One refresh interval, measured.
  final double intervalMs;
  final double? reportedHz;

  double get hz => 1000 / intervalMs;

  /// What [fromStore] reads back, unrounded.
  Map<String, Object?> toStore() => {
    'intervalMs': intervalMs,
    'reportedHz': reportedHz,
  };

  factory Refresh.fromStore(Map<String, Object?> json) => Refresh(
    intervalMs: (json['intervalMs']! as num).toDouble(),
    reportedHz: (json['reportedHz'] as num?)?.toDouble(),
  );

  Map<String, Object?> toJson() => {
    'measuredHz': _round(hz),
    'intervalMs': _round(intervalMs),
    'reportedHz': reportedHz,
  };

  /// From the frame stamps of a run of back-to-back frames: the median gap,
  /// then the mean of the gaps near it, so a skipped vsync or a coarse
  /// clock (Safari rounds to a millisecond) does not move it.
  static Refresh fromStamps(List<int> stamps, {double? reportedHz}) {
    final gaps = [
      for (var i = 1; i < stamps.length; i++)
        (stamps[i] - stamps[i - 1]) / 1000,
    ]..removeWhere((g) => g <= 0);
    if (gaps.isEmpty) {
      return Refresh(
        intervalMs: 1000 / (reportedHz ?? 60),
        reportedHz: reportedHz,
      );
    }
    final sorted = [...gaps]..sort();
    final median = sorted[sorted.length ~/ 2];
    final near = gaps
        .where((g) => g > median * .75 && g < median * 1.25)
        .toList();
    final interval = near.isEmpty
        ? median
        : near.reduce((a, b) => a + b) / near.length;
    return Refresh(intervalMs: interval, reportedHz: reportedHz);
  }
}

/// One frame as the framework saw it: its vsync stamp, whether it asked
/// for the next frame (something was animating), and the script step it
/// belongs to.
class FrameRecord {
  const FrameRecord({
    required this.stamp,
    required this.wantsNext,
    required this.step,
  });

  /// `currentSystemFrameTimeStamp`, in microseconds: the clock of
  /// [FramePhase.vsyncStart].
  final int stamp;
  final bool wantsNext;
  final String? step;

  List<Object?> toStore() => [stamp, wantsNext, step];

  factory FrameRecord.fromStore(List<Object?> json) => FrameRecord(
    stamp: json[0]! as int,
    wantsNext: json[1]! as bool,
    step: json[2] as String?,
  );
}

/// What one play of a script recorded.
class Measurement {
  const Measurement({required this.timings, required this.frames});

  final List<FrameTiming> timings;
  final List<FrameRecord> frames;

  /// Kept between the pages of a run (see `BenchRunner`), as plain lists.
  Map<String, Object?> toStore() => {
    'timings': [
      for (final t in timings)
        [
          for (final phase in FramePhase.values)
            t.timestampInMicroseconds(phase),
        ],
    ],
    'frames': [for (final f in frames) f.toStore()],
  };

  factory Measurement.fromStore(Map<String, Object?> json) {
    FrameTiming timing(List<Object?> v) {
      int at(FramePhase phase) => v[phase.index]! as int;
      return FrameTiming(
        vsyncStart: at(FramePhase.vsyncStart),
        buildStart: at(FramePhase.buildStart),
        buildFinish: at(FramePhase.buildFinish),
        rasterStart: at(FramePhase.rasterStart),
        rasterFinish: at(FramePhase.rasterFinish),
        rasterFinishWallTime: at(FramePhase.rasterFinishWallTime),
      );
    }

    return Measurement(
      timings: [
        for (final t in json['timings']! as List<Object?>)
          timing(t! as List<Object?>),
      ],
      frames: [
        for (final f in json['frames']! as List<Object?>)
          FrameRecord.fromStore(f! as List<Object?>),
      ],
    );
  }

  /// The step each timing belongs to: the one of the frame whose stamp is
  /// nearest its vsync (the two are at most a frame apart, and a step
  /// lasts a second or more).
  List<String?> stepsOfTimings() {
    if (frames.isEmpty) return List.filled(timings.length, null);
    return [
      for (final t in timings)
        _nearest(t.timestampInMicroseconds(FramePhase.vsyncStart)).step,
    ];
  }

  FrameRecord _nearest(int stamp) {
    var lo = 0, hi = frames.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (frames[mid].stamp < stamp) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0 &&
        (stamp - frames[lo - 1].stamp).abs() <
            (frames[lo].stamp - stamp).abs()) {
      return frames[lo - 1];
    }
    return frames[lo];
  }
}

/// What the frame stamps say about frames reaching the screen: of the
/// gaps after a frame that asked for the next one, how many vsyncs went by
/// with no frame. This includes the GPU (and, on the web, the browser's
/// compositor), which the engine's raster time does not on every
/// platform: a frame the GPU is still drawing holds back the next vsync.
class Cadence {
  Cadence._(this.intervals, this.dropped, this.animatedMs);

  factory Cadence.of(Iterable<List<FrameRecord>> runs, double intervalMs) {
    var intervals = 0, dropped = 0;
    var animatedMs = 0.0;
    for (final frames in runs) {
      for (var i = 1; i < frames.length; i++) {
        if (!frames[i - 1].wantsNext) continue;
        final gap = (frames[i].stamp - frames[i - 1].stamp) / 1000;
        intervals++;
        animatedMs += gap;
        dropped += math.max(0, (gap / intervalMs).round() - 1);
      }
    }
    return Cadence._(intervals, dropped, animatedMs);
  }

  /// Gaps between frames while something animated.
  final int intervals;

  /// Vsyncs in those gaps that showed no new frame.
  final int dropped;
  final double animatedMs;

  /// Frames shown per second while something animated.
  double get fps => animatedMs == 0 ? 0 : intervals * 1000 / animatedMs;

  /// Of the frames there should have been, the share that never came.
  double get droppedPercent =>
      intervals == 0 ? 0 : dropped * 100 / (intervals + dropped);
}

/// One step of a script (an overlay opened, held and closed) in one mode.
class StepResult {
  StepResult({
    required this.step,
    required List<FrameTiming> timings,
    required this.cadence,
  }) : frames = timings.length,
       build = Spread.of([for (final t in timings) _ms(t.buildDuration)]),
       raster = Spread.of([for (final t in timings) _ms(t.rasterDuration)]);

  /// `dialog 1`, `menu 2`, …: the kind and which time it was shown.
  final String step;
  final int frames;
  final Spread build;
  final Spread raster;
  final Cadence cadence;

  String get kind => step.split(' ').first;
  int get time => int.tryParse(step.split(' ').last) ?? 1;
  double get worst => math.max(build.max, raster.max);

  Map<String, Object> toJson() => {
    'step': step,
    'frames': frames,
    'droppedFrames': cadence.dropped,
    'worstMs': _round(worst),
    'buildMs': build.toJson(),
    'rasterMs': raster.toJson(),
  };
}

/// The result of one scenario in one mode.
class RunResult {
  factory RunResult({
    required SubjectMode mode,
    required Scenario scenario,
    required Refresh refresh,
    required List<Measurement> measurements,
  }) {
    final timings = [for (final m in measurements) ...m.timings];
    final budget = refresh.intervalMs;
    final cadence = Cadence.of([
      for (final m in measurements) m.frames,
    ], budget);

    // Per step: the timings and the frame records that belong to it.
    final stepTimings = <String, List<FrameTiming>>{};
    final stepFrames = <String, List<List<FrameRecord>>>{};
    for (final m in measurements) {
      final steps = m.stepsOfTimings();
      for (var i = 0; i < m.timings.length; i++) {
        final step = steps[i];
        if (step != null) (stepTimings[step] ??= []).add(m.timings[i]);
      }
      final byStep = <String, List<FrameRecord>>{};
      for (final f in m.frames) {
        if (f.step != null) (byStep[f.step!] ??= []).add(f);
      }
      byStep.forEach((step, frames) => (stepFrames[step] ??= []).add(frames));
    }
    final steps = [
      for (final step in stepFrames.keys)
        StepResult(
          step: step,
          timings: stepTimings[step] ?? const [],
          cadence: Cadence.of(stepFrames[step]!, budget),
        ),
    ];

    return RunResult._(
      mode: mode,
      scenario: scenario,
      refresh: refresh,
      frames: timings.length,
      build: Spread.of([for (final t in timings) _ms(t.buildDuration)]),
      raster: Spread.of([for (final t in timings) _ms(t.rasterDuration)]),
      total: Spread.of([for (final t in timings) _ms(t.totalSpan)]),
      missed: timings
          .where(
            (t) =>
                _ms(t.buildDuration) > budget || _ms(t.rasterDuration) > budget,
          )
          .length,
      cadence: cadence,
      steps: steps,
    );
  }

  RunResult._({
    required this.mode,
    required this.scenario,
    required this.refresh,
    required this.frames,
    required this.build,
    required this.raster,
    required this.total,
    required this.missed,
    required this.cadence,
    required this.steps,
  });

  final SubjectMode mode;
  final Scenario scenario;
  final Refresh refresh;
  final int frames;
  final Spread build;
  final Spread raster;
  final Spread total;

  /// Frames whose build or raster took longer than one refresh interval:
  /// Flutter's own definition of a missed (janky) frame. CPU time only.
  final int missed;

  /// Frames that never reached the screen while something animated.
  final Cadence cadence;

  /// Per step of the script, for the overlays.
  final List<StepResult> steps;

  double get budgetMs => refresh.intervalMs;

  /// The slowest build or raster of any frame.
  double get worst => math.max(build.max, raster.max);

  double get missedPercent => frames == 0 ? 0 : missed * 100 / frames;

  Map<String, Object> toJson() => {
    'mode': mode.name,
    'scenario': scenario.name,
    'frames': frames,
    'fps': _round(cadence.fps),
    'droppedFrames': cadence.dropped,
    'droppedPercent': _round(cadence.droppedPercent),
    'missedFrames': missed,
    'missedPercent': _round(missedPercent),
    'budgetMs': _round(budgetMs),
    'buildMs': build.toJson(),
    'rasterMs': raster.toJson(),
    'worstMs': _round(worst),
    'totalMs': total.toJson(),
    if (steps.isNotEmpty) 'steps': [for (final s in steps) s.toJson()],
  };
}

/// Percent by which [value] is above [baseline] (positive is slower).
double relative(double value, double baseline) =>
    baseline == 0 ? 0 : (value - baseline) * 100 / baseline;
