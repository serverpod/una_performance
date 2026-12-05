import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import 'bench/runner.dart';
import 'bench/subject.dart';
import 'control/control_app.dart';
import 'subjects/material_feed.dart';
import 'subjects/una_feed.dart';

/// Starts a run as soon as the app is up: `--dart-define=AUTORUN=true`, or
/// `?autorun=1` in a browser.
final bool _autorun =
    const bool.fromEnvironment('AUTORUN') ||
    (kIsWeb && Uri.base.queryParameters['autorun'] == '1');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Liquid Glass's premium shaders, loaded before the first frame as an
  // Una app does.
  await LiquidGlass.initialize();
  runApp(const BenchHost());
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    // In a browser a run plays each mode on a page of its own: carry on
    // with one started on an earlier page before anything else.
    if (await BenchRunner.instance.resumePending()) return;
    if (_autorun) await BenchRunner.instance.run();
  });
}

/// The root: the control screen between runs, and one subject app, alone at
/// the root, while it is measured or previewed.
class BenchHost extends StatelessWidget {
  const BenchHost({super.key});

  @override
  Widget build(BuildContext context) {
    final runner = BenchRunner.instance;
    return ListenableBuilder(
      listenable: runner,
      builder: (context, _) {
        final subject = runner.active;
        if (subject == null) return const ControlApp();
        final app = switch (subject.mode) {
          SubjectMode.material => MaterialSubject(
            key: ObjectKey(subject),
            controller: subject,
          ),
          _ => UnaSubject(
            key: ObjectKey(subject),
            controller: subject,
            mode: subject.mode,
          ),
        };
        if (runner.running) return app;
        return _PreviewFrame(child: app);
      },
    );
  }
}

/// A previewed subject with a way back to the control screen: a small
/// button in the top centre, over the app bar's middle.
class _PreviewFrame extends StatelessWidget {
  const _PreviewFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final top = MediaQueryData.fromView(View.of(context)).padding.top;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(
            top: top + 6,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: BenchRunner.instance.stopPreview,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC000000),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
