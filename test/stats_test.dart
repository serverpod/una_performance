import 'package:flutter_test/flutter_test.dart';
import 'package:una_performance/bench/stats.dart';

/// Frame stamps in microseconds from gaps in milliseconds.
List<int> _stamps(List<double> gapsMs) {
  var t = 1000000.0;
  return [
    t.round(),
    for (final g in gapsMs) (t += g * 1000).round(),
  ];
}

List<FrameRecord> _frames(List<double> gapsMs, {bool wantsNext = true}) => [
  for (final s in _stamps(gapsMs))
    FrameRecord(stamp: s, wantsNext: wantsNext, step: null),
];

void main() {
  group('Refresh.fromStamps', () {
    test('finds 120 Hz behind a reported 60', () {
      final r = Refresh.fromStamps(
        _stamps(List.filled(60, 1000 / 120)),
        reportedHz: 60,
      );
      expect(r.hz, closeTo(120, .5));
      expect(r.reportedHz, 60);
    });

    test('is not moved by a millisecond clock or a skipped vsync', () {
      // Safari: 8 and 9 ms alternating, one gap of two intervals.
      final gaps = [
        for (var i = 0; i < 60; i++) i.isEven ? 8.0 : 9.0,
        17.0,
      ];
      expect(Refresh.fromStamps(_stamps(gaps)).hz, closeTo(117.6, .5));
    });

    test('falls back to the reported rate with no frames', () {
      expect(Refresh.fromStamps(const [], reportedHz: 90).hz, closeTo(90, .01));
    });
  });

  group('Cadence', () {
    test('counts the vsyncs a wanted frame missed', () {
      // At 60 Hz: two on time, one late by a vsync, one late by two.
      final c = Cadence.of([
        _frames([16.7, 16.7, 33.3, 50]),
      ], 1000 / 60);
      expect(c.intervals, 4);
      expect(c.dropped, 3);
      expect(c.droppedPercent, closeTo(3 * 100 / 7, .01));
    });

    test('a pause after a frame that wanted none is not a drop', () {
      final c = Cadence.of([
        _frames([1000, 1000], wantsNext: false),
      ], 1000 / 60);
      expect(c.intervals, 0);
      expect(c.dropped, 0);
    });

    test('rounds are counted apart, never across their gap', () {
      final c = Cadence.of([
        _frames([16.7, 16.7]),
        _frames([16.7]),
      ], 1000 / 60);
      expect(c.intervals, 3);
      expect(c.dropped, 0);
      expect(c.fps, closeTo(59.9, .2));
    });
  });
}
