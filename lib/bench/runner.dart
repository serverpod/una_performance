import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../data.dart';
import 'device.dart';
import 'stats.dart';
import 'subject.dart';

/// Runs the scenarios in each mode, one mounted subject at a time, and
/// collects the engine's frame timings while each script plays.
class BenchRunner extends ChangeNotifier {
  BenchRunner._();

  static final instance = BenchRunner._();

  /// The subject on screen, or null while the control screen shows.
  SubjectController? get active => _active;
  SubjectController? _active;

  bool get running => _running;
  bool _running = false;

  String get status => _status;
  String _status = '';

  final Set<SubjectMode> modes = {...SubjectMode.values};
  final Set<Scenario> scenarios = {...Scenario.values};

  /// How many times each scenario is played per mode; the frames of every
  /// round are pooled.
  int rounds = 1;

  List<RunResult> get results => _results;
  List<RunResult> _results = const [];

  DateTime? get finishedAt => _finishedAt;
  DateTime? _finishedAt;

  /// The refresh measured at the start of the last run.
  Refresh? get refresh => _refresh;
  Refresh? _refresh;

  /// The device probe taken at the start of the last run.
  DeviceProbe? get device => _device;
  DeviceProbe? _device;

  void toggleMode(SubjectMode mode) {
    if (!modes.remove(mode)) modes.add(mode);
    notifyListeners();
  }

  void toggleScenario(Scenario scenario) {
    if (!scenarios.remove(scenario)) scenarios.add(scenario);
    notifyListeners();
  }

  void setRounds(int value) {
    rounds = value;
    notifyListeners();
  }

  /// Shows one subject with nothing measured, until [stopPreview].
  void preview(SubjectMode mode) {
    if (_running) return;
    _active = SubjectController(mode);
    notifyListeners();
  }

  void stopPreview() {
    if (_running) return;
    _active = null;
    notifyListeners();
  }

  Future<void> run() async {
    if (_running || modes.isEmpty || scenarios.isEmpty) return;
    _running = true;
    _results = const [];
    _status = 'Measuring the refresh rate';
    notifyListeners();
    final refresh = _refresh = await _measureRefresh();
    _status = 'Probing the device';
    notifyListeners();
    _device = await DeviceProbe.run();
    final pooled = <(SubjectMode, Scenario), List<Measurement>>{};
    final orderedModes = SubjectMode.values.where(modes.contains).toList();
    final orderedScenarios = Scenario.values.where(scenarios.contains).toList();

    for (var round = 0; round < rounds; round++) {
      for (final scenario in orderedScenarios) {
        // Alternate the order of the modes each round, so none always
        // runs first (a cold cache) or last (a warm, maybe hot, device).
        final roundModes = round.isOdd
            ? orderedModes.reversed.toList()
            : orderedModes;
        for (final mode in roundModes) {
          _status =
              '${scenario.label} · ${mode.label}'
              '${rounds > 1 ? ' · round ${round + 1} of $rounds' : ''}';
          final controller = SubjectController(mode);
          _active = controller;
          notifyListeners();
          final hooks = await controller.ready;
          // The screen that has just attached itself: mounted.
          // ignore: use_build_context_synchronously
          await _precache(hooks.context);
          await _prepare(scenario, hooks);
          final measurement = await _measure(
            () => _play(scenario, hooks, controller),
          );
          (pooled[(mode, scenario)] ??= []).add(measurement);
          _active = null;
          _status = '';
          notifyListeners();
          await _wait(600);
        }
      }
    }

    _results = [
      for (final scenario in orderedScenarios)
        for (final mode in orderedModes)
          RunResult(
            mode: mode,
            scenario: scenario,
            refresh: refresh,
            measurements: pooled[(mode, scenario)] ?? const [],
          ),
    ];
    _finishedAt = DateTime.now();
    _running = false;
    notifyListeners();
    // Lines a script can pick out of the device log and join. iOS cuts a
    // log line off at about a kilobyte, so the JSON goes out in numbered
    // pieces: `UNA_PERF_RESULT 2/5 <piece>`.
    final text = jsonEncode(toJson());
    const piece = 800;
    final count = (text.length / piece).ceil();
    for (var i = 0; i < count; i++) {
      final end = (i + 1) * piece;
      debugPrint(
        'UNA_PERF_RESULT ${i + 1}/$count '
        '${text.substring(i * piece, end > text.length ? text.length : end)}',
      );
    }
  }

  Map<String, Object?> toJson() {
    final view = PlatformDispatcher.instance.views.first;
    final size = view.physicalSize / view.devicePixelRatio;
    return {
      'app': 'una_performance',
      'finishedAt': _finishedAt?.toIso8601String(),
      'platform': kIsWeb
          ? 'web (${defaultTargetPlatform.name})'
          : defaultTargetPlatform.name,
      'buildMode': kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug',
      'refresh': _refresh?.toJson(),
      'device': _device?.toJson(),
      'screen':
          '${size.width.round()}x${size.height.round()} @${view.devicePixelRatio}x',
      'rounds': rounds,
      'results': [for (final r in _results) r.toJson()],
    };
  }

  Future<void> _precache(BuildContext context) async {
    final images = [
      for (final image in allImages) precacheImage(image, context),
    ];
    await Future.wait(images);
    // Let the first build settle: route entrance, image frames, fonts.
    await _wait(1500);
  }

  Future<void> _prepare(Scenario scenario, SubjectHooks hooks) async {
    switch (scenario) {
      case Scenario.scroll:
        hooks.scrollController.jumpTo(0);
      case Scenario.overlays:
        // Over photos, so translucent surfaces have something to show.
        hooks.scrollController.jumpTo(700);
    }
    await _wait(800);
  }

  Future<void> _play(
    Scenario scenario,
    SubjectHooks hooks,
    SubjectController controller,
  ) async {
    switch (scenario) {
      case Scenario.scroll:
        final scroll = hooks.scrollController;
        // A steady read, a fling, a scroll back and another fling: the
        // same distances and curves in every mode.
        await scroll.animateTo(
          12000,
          duration: const Duration(seconds: 6),
          curve: Curves.linear,
        );
        await scroll.animateTo(
          18000,
          duration: const Duration(milliseconds: 1500),
          curve: Curves.easeOutCubic,
        );
        await scroll.animateTo(
          14000,
          duration: const Duration(seconds: 2),
          curve: Curves.easeInOut,
        );
        await scroll.animateTo(
          19000,
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
        );
      case Scenario.overlays:
        // Each overlay is a step: its frames, from opening to the end of
        // the pause after closing, are reported on their own, so a cost
        // paid once (the first time a surface is shown) stands out.
        Future<void> step(
          String name,
          VoidCallback open,
          VoidCallback close,
        ) async {
          _step = name;
          open();
          await _wait(1000);
          close();
          await _wait(700);
          _step = null;
        }

        for (var i = 1; i <= 2; i++) {
          await step('dialog $i', hooks.openDialog, controller.popRoute);
          await step('sheet $i', hooks.openSheet, controller.popRoute);
          await step('menu $i', hooks.openMenu, hooks.closeMenu);
          await step('tooltip $i', hooks.showTooltip, hooks.hideTooltip);
        }
    }
  }

  /// Asks for a frame on every vsync for a moment and measures the gaps:
  /// the refresh rate the app really gets. The platform's own figure is a
  /// constant 60 on the web, and an iPhone in Low Power Mode or a browser
  /// that caps pages reports more than it gives.
  Future<Refresh> _measureRefresh() async {
    final binding = SchedulerBinding.instance;
    final stamps = <int>[];
    final done = Completer<void>();
    void tick(Duration _) {
      stamps.add(binding.currentSystemFrameTimeStamp.inMicroseconds);
      if (stamps.length < 100) {
        binding.scheduleFrameCallback(tick);
      } else if (!done.isCompleted) {
        done.complete();
      }
    }

    binding.scheduleFrameCallback(tick);
    binding.scheduleFrame();
    await done.future.timeout(const Duration(seconds: 5), onTimeout: () {});
    // The first frames may come before the display has ramped up.
    final steady = stamps.length > 20 ? stamps.sublist(10) : stamps;
    final refresh = Refresh.fromStamps(
      steady,
      reportedHz: PlatformDispatcher.instance.displays.firstOrNull?.refreshRate,
    );
    debugPrint(
      'una_performance: refresh ${refresh.hz.toStringAsFixed(1)} Hz measured, '
      '${refresh.reportedHz} reported',
    );
    return refresh;
  }

  bool _frameCallbackAdded = false;
  bool _measuring = false;
  String? _step;
  final _frames = <FrameRecord>[];

  /// Runs after build, layout and paint, so a ticker that wants the next
  /// frame has asked for it by now.
  void _onFrame(Duration _) {
    if (!_measuring) return;
    final binding = SchedulerBinding.instance;
    _frames.add(
      FrameRecord(
        stamp: binding.currentSystemFrameTimeStamp.inMicroseconds,
        wantsNext: binding.hasScheduledFrame,
        step: _step,
      ),
    );
  }

  /// Plays [script] and returns the timings of the frames it caused.
  ///
  /// The engine reports timings in batches, sent when a frame completes,
  /// so the window is marked with the frames' own vsync stamps (the
  /// framework's `currentSystemFrameTimeStamp` is on the same clock) and a
  /// forced frame afterwards flushes the last batch.
  Future<Measurement> _measure(Future<void> Function() script) async {
    final binding = SchedulerBinding.instance;
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> batch) => timings.addAll(batch);

    if (!_frameCallbackAdded) {
      _frameCallbackAdded = true;
      binding.addPersistentFrameCallback(_onFrame);
    }
    _frames.clear();
    _step = null;

    // Flush whatever is pending from before.
    binding.scheduleForcedFrame();
    await _wait(300);
    binding.addTimingsCallback(collect);
    _measuring = true;
    await script();
    _measuring = false;
    // Flush the tail: a batch goes out at least once a second.
    for (var i = 0; i < 3; i++) {
      await _wait(600);
      binding.scheduleForcedFrame();
    }
    await _wait(300);
    binding.removeTimingsCallback(collect);

    final frames = [..._frames];
    _frames.clear();
    if (frames.isEmpty) return Measurement(timings: timings, frames: frames);
    final first = frames.first.stamp, last = frames.last.stamp;
    final slack = ((_refresh?.intervalMs ?? 16.7) * 2000).round();
    final window = [
      for (final t in timings)
        if (t.timestampInMicroseconds(FramePhase.vsyncStart) >= first - slack &&
            t.timestampInMicroseconds(FramePhase.vsyncStart) <= last + slack)
          t,
    ];
    debugPrint(
      'una_performance: ${timings.length} timings reported, '
      '${window.length} in the window',
    );
    // A platform whose stamps are on another clock: keep all but the
    // forced flush frames.
    if (window.isEmpty && timings.length > 3) {
      return Measurement(
        timings: timings.sublist(0, timings.length - 3),
        frames: frames,
      );
    }
    return Measurement(timings: window, frames: frames);
  }
}

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
