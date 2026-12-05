import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:una_performance/bench/runner.dart';
import 'package:una_performance/bench/subject.dart';
import 'package:una_performance/main.dart';

Future<void> _frames(WidgetTester tester, [int count = 20]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('the control screen builds', (tester) async {
    await tester.pumpWidget(const BenchHost());
    await _frames(tester);
    expect(find.text('Run benchmark'), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final mode in SubjectMode.values) {
      testWidgets('${mode.name} on ${platform.name}: the feed scrolls and '
          'every overlay opens and closes', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        try {
          tester.view.physicalSize = const Size(1179, 2556);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(const BenchHost());
          BenchRunner.instance.preview(mode);
          await _frames(tester);
          final hooks = await BenchRunner.instance.active!.ready;
          final controller = BenchRunner.instance.active!;

          hooks.scrollController.jumpTo(4000);
          await _frames(tester, 5);
          expect(hooks.scrollController.offset, 4000);

          hooks.openDialog();
          await _frames(tester);
          controller.popRoute();
          await _frames(tester);
          hooks.openSheet();
          await _frames(tester);
          controller.popRoute();
          await _frames(tester);
          hooks.openMenu();
          await _frames(tester);
          hooks.closeMenu();
          await _frames(tester);
          hooks.showTooltip();
          await _frames(tester);
          hooks.hideTooltip();
          await _frames(tester);

          BenchRunner.instance.stopPreview();
          await _frames(tester);
          expect(find.text('Run benchmark'), findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }
}
