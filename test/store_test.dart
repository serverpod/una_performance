import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:una_performance/bench/device.dart';
import 'package:una_performance/bench/stats.dart';

/// A run in a browser is carried from page to page as JSON: what comes
/// back has to be what went in.
void main() {
  Object? roundTrip(Object? value) => jsonDecode(jsonEncode(value));

  test('a measurement survives the page', () {
    final measurement = Measurement(
      timings: [
        FrameTiming(
          vsyncStart: 1000,
          buildStart: 1100,
          buildFinish: 3100,
          rasterStart: 3200,
          rasterFinish: 9200,
          rasterFinishWallTime: 9300,
        ),
      ],
      frames: const [
        FrameRecord(stamp: 1000, wantsNext: true, step: 'dialog 1'),
        FrameRecord(stamp: 17666, wantsNext: false, step: null),
      ],
    );
    final back = Measurement.fromStore(
      roundTrip(measurement.toStore())! as Map<String, Object?>,
    );
    expect(
      back.timings.single.buildDuration,
      const Duration(microseconds: 2000),
    );
    expect(
      back.timings.single.rasterDuration,
      const Duration(microseconds: 6000),
    );
    expect(
      back.timings.single.timestampInMicroseconds(FramePhase.vsyncStart),
      1000,
    );
    expect(
      [for (final f in back.frames) f.toStore()],
      [
        [1000, true, 'dialog 1'],
        [17666, false, null],
      ],
    );
  });

  test('the refresh and the probe survive the page', () {
    const refresh = Refresh(intervalMs: 16.66, reportedHz: 60);
    final back = Refresh.fromStore(
      roundTrip(refresh.toStore())! as Map<String, Object?>,
    );
    expect(back.intervalMs, 16.66);
    expect(back.reportedHz, 60);

    const probe = DeviceProbe(
      signals: {'gpuRenderer': 'Apple GPU', 'deviceMemory': null},
      plainMs: 14,
      blurMs: 16.5,
    );
    final probeBack = DeviceProbe.fromStore(
      roundTrip(probe.toStore())! as Map<String, Object?>,
    );
    expect(probeBack.toJson(), probe.toJson());
  });
}
