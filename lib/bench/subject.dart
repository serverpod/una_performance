import 'dart:async';

import 'package:flutter/widgets.dart';

/// The things measured: the same app built five ways. The last two put
/// back the blur una leaves out in a phone's browser, and take every piece
/// of glass away, to find what an overlay costs.
enum SubjectMode {
  material('Material', 'Material', 'Flutter Material 3'),
  unaFrosted('Una', 'Una', 'Una, Liquid Glass off (frosted)'),
  unaLiquid('Una Liquid Glass', 'Liquid', 'Una, Liquid Glass on'),
  unaBarrierBlur(
    'Una, blur behind overlays',
    'Blur',
    'Una, frosted, with the blur behind dialogs and sheets kept in a '
        "phone's browser, as before una dropped it there (the same as Una "
        'elsewhere)',
  ),
  unaSolid(
    'Una, no glass',
    'Solid',
    'Una with every backdrop filter off: solid bars, popovers and '
        'tooltips, no barrier blur',
  );

  const SubjectMode(this.label, this.shortLabel, this.description);

  final String label;

  /// For a table column on a phone.
  final String shortLabel;
  final String description;
}

/// What is measured in each mode.
enum Scenario {
  scroll(
    'Scrolling feed',
    'Scripted scroll through a lazy feed of photo cards '
        'under a pinned large app bar and a bottom bar.',
  ),
  overlays(
    'Overlays',
    'Opens and closes a dialog, a bottom sheet, a menu and '
        'a tooltip in turn, over the feed.',
  );

  const Scenario(this.label, this.description);

  final String label;
  final String description;
}

/// What a subject's feed screen offers the runner. Each subject implements
/// it with its own library's widgets and calls.
abstract interface class SubjectHooks {
  BuildContext get context;
  ScrollController get scrollController;
  void openDialog();
  void openSheet();
  void openMenu();
  void closeMenu();
  void showTooltip();
  void hideTooltip();
}

/// Connects one mounted subject to the runner.
class SubjectController {
  SubjectController(this.mode);

  final SubjectMode mode;
  final navigatorKey = GlobalKey<NavigatorState>();
  final _ready = Completer<SubjectHooks>();

  /// Completes once the feed screen has laid out its first frame.
  Future<SubjectHooks> get ready => _ready.future;

  void attach(SubjectHooks hooks) {
    if (!_ready.isCompleted) _ready.complete(hooks);
  }

  /// Pops a dialog or sheet the runner opened.
  void popRoute() => navigatorKey.currentState?.pop();
}

/// Lets a feed screen find its controller.
class SubjectScope extends InheritedWidget {
  const SubjectScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final SubjectController controller;

  static SubjectController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SubjectScope>()?.controller;

  @override
  bool updateShouldNotify(SubjectScope oldWidget) =>
      controller != oldWidget.controller;
}
