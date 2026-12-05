import 'package:flutter_test/flutter_test.dart';
import 'package:una_performance/bench/device.dart';

void main() {
  testWidgets('the device probe times a plain and a blurred screen', (
    tester,
  ) async {
    final probe = (await tester.runAsync(DeviceProbe.run))!;
    expect(probe.plainMs, greaterThan(0));
    expect(probe.blurMs, greaterThan(0));
    expect(probe.blurCostMs, greaterThanOrEqualTo(0));
    // Off the web the browser has nothing to say.
    expect(probe.signals, isEmpty);
    expect(probe.toJson(), contains('probeBlurCostMs'));
  });
}
