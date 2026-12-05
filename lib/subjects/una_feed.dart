import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../bench/subject.dart';
import '../data.dart';

/// The package's default look with Liquid Glass forced off or on, built
/// once: an unequal theme per build would be a theme change each time.
final _frosted = UnaThemeData(
  liquidGlass: const LiquidGlassTheme(mode: LiquidGlassMode.never),
);

/// Liquid Glass as an app on an Apple device gets it (`auto`, which in a
/// phone's browser leaves a sheet solid), and forced on elsewhere, so the
/// mode means something on Android and Windows too.
final _liquid = UnaThemeData(
  liquidGlass: LiquidGlassTheme(
    mode:
        defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS
        ? LiquidGlassMode.auto
        : LiquidGlassMode.always,
  ),
);

/// Frosted, with the page behind a dialog or a sheet blurred in a phone's
/// browser too, as it was before una left the blur out there.
final _barrierBlur = UnaThemeData(
  liquidGlass: const LiquidGlassTheme(mode: LiquidGlassMode.never),
  primaryDialogTheme: const UnaDialogTheme(barrierBlurInMobileBrowser: true),
);

/// No backdrop filter anywhere: the style's glass has no blur and every
/// surface that was glass is its colour at full opacity. What a fallback
/// for a slow device would switch to.
final _solid = UnaThemeData(
  liquidGlass: const LiquidGlassTheme(mode: LiquidGlassMode.never),
  style: StyleTokens.fluid.copyWith(
    glassBlur: 0,
    glassSaturation: 1,
    barOpacity: 1,
    barOpacityDark: 1,
    popoverOpacity: 1,
    popoverOpacityDark: 1,
    tooltipOpacity: 1,
    tooltipOpacityDark: 1,
  ),
  menuTranslucent: false,
  primaryDialogTheme: const UnaDialogTheme(barrierBlurSigma: 0),
);

/// The theme of each Una mode.
UnaThemeData unaThemeFor(SubjectMode mode) => switch (mode) {
  SubjectMode.unaLiquid => _liquid,
  SubjectMode.unaBarrierBlur => _barrierBlur,
  SubjectMode.unaSolid => _solid,
  _ => _frosted,
};

/// The feed as an Una app: `UnaApp`, `UnaScaffold`, a large
/// `UnaSliverAppBar`, `UnaCard`s and a `UnaBottomNavigationBar`, in the
/// theme of its mode ([unaThemeFor]).
class UnaSubject extends StatelessWidget {
  const UnaSubject({
    required this.controller,
    required this.mode,
    super.key,
  });

  final SubjectController controller;
  final SubjectMode mode;

  @override
  Widget build(BuildContext context) {
    final theme = unaThemeFor(mode);
    return SubjectScope(
      controller: controller,
      child: UnaApp(
        navigatorKey: controller.navigatorKey,
        theme: theme,
        darkTheme: theme,
        themeMode: UnaThemeMode.light,
        home: const _FeedScreen(),
      ),
    );
  }
}

class _FeedScreen extends StatefulWidget {
  const _FeedScreen();

  @override
  State<_FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<_FeedScreen> implements SubjectHooks {
  @override
  final scrollController = ScrollController();
  final _menu = UnaPopoverController();
  final _tooltip = UnaPopoverController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) SubjectScope.maybeOf(context)?.attach(this);
    });
  }

  @override
  void dispose() {
    scrollController.dispose();
    _menu.dispose();
    _tooltip.dispose();
    super.dispose();
  }

  @override
  void openDialog() {
    showUnaDialog<void>(
      context: context,
      builder: (context) => UnaDialog(
        title: const Text('Delete this post?'),
        description: const Text(
          'It will be removed from your profile and from everyone’s feed. '
          'This cannot be undone.',
        ),
        actions: [
          UnaButton.outline(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          UnaButton.destructive(
            onPressed: () => Navigator.pop(context),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  void openSheet() {
    showUnaSheet<void>(
      context: context,
      builder: (context) => UnaSheet(
        title: const Text('Share post'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (title, subtitle) in sheetRows)
              UnaListTile(
                leading: const PhosphorIcon(PhosphorIconsRegular.export),
                title: Text(title),
                subtitle: Text(subtitle),
                onTap: () {},
              ),
          ],
        ),
      ),
    );
  }

  @override
  void openMenu() => _menu.open();

  @override
  void closeMenu() => _menu.close();

  @override
  void showTooltip() => _tooltip.open();

  @override
  void hideTooltip() => _tooltip.close();

  @override
  Widget build(BuildContext context) {
    return UnaScaffold(
      body: Builder(
        builder: (context) => CustomScrollView(
          controller: scrollController,
          slivers: [
            UnaSliverAppBar.large(
              title: const Text('Feed'),
              actions: [
                UnaTooltip(
                  controller: _tooltip,
                  builder: (_) => const Text('Notifications'),
                  child: UnaIconButton(
                    icon: const PhosphorIcon(PhosphorIconsRegular.bell),
                    onPressed: () {},
                  ),
                ),
                UnaDropdownMenu(
                  controller: _menu,
                  items: [
                    for (final row in menuRows)
                      UnaMenuItem(onPressed: () {}, child: Text(row)),
                  ],
                  builder: (context, controller, _) => UnaIconButton(
                    icon: const PhosphorIcon(PhosphorIconsRegular.dotsThree),
                    onPressed: controller.toggle,
                  ),
                ),
              ],
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                12,
                4,
                12,
                MediaQuery.paddingOf(context).bottom + 12,
              ),
              sliver: SliverList.builder(
                itemCount: posts.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _PostCard(posts[index]),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: UnaBottomNavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (_) {},
        destinations: const [
          UnaNavigationDestination(
            icon: PhosphorIcon(PhosphorIconsRegular.house),
            selectedIcon: PhosphorIcon(PhosphorIconsFill.house),
            label: 'Home',
          ),
          UnaNavigationDestination(
            icon: PhosphorIcon(PhosphorIconsRegular.magnifyingGlass),
            label: 'Search',
          ),
          UnaNavigationDestination(
            icon: PhosphorIcon(PhosphorIconsRegular.chatCircle),
            label: 'Messages',
          ),
          UnaNavigationDestination(
            icon: PhosphorIcon(PhosphorIconsRegular.user),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard(this.post);

  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;
    return UnaCard(
      style: const UnaCardTheme(padding: EdgeInsets.zero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
            child: Row(
              children: [
                UnaAvatar.image(post.avatar, size: const Size.square(40)),
                const Gap.sm(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        post.author,
                        style: theme.textTheme.small.copyWith(
                          color: scheme.foreground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(post.time, style: theme.textTheme.caption),
                    ],
                  ),
                ),
                UnaIconButton.ghost(
                  icon: const PhosphorIcon(PhosphorIconsRegular.dotsThree),
                  onPressed: () {},
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              post.text,
              style: theme.textTheme.p.copyWith(color: scheme.foreground),
            ),
          ),
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Image(image: post.photo, fit: BoxFit.cover),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 8,
              children: [
                for (final tag in post.tags)
                  UnaChip(label: Text('#$tag'), onPressed: () {}),
              ],
            ),
          ),
          const UnaDivider(
            margin: EdgeInsets.fromLTRB(16, 12, 16, 4),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: UnaButton.ghost(
                    onPressed: () {},
                    leading: const PhosphorIcon(PhosphorIconsRegular.heart),
                    child: Text('${post.likes}'),
                  ),
                ),
                Expanded(
                  child: UnaButton.ghost(
                    onPressed: () {},
                    leading: const PhosphorIcon(
                      PhosphorIconsRegular.chatCircle,
                    ),
                    child: Text('${post.comments}'),
                  ),
                ),
                Expanded(
                  child: UnaButton.ghost(
                    onPressed: () {},
                    leading: const PhosphorIcon(PhosphorIconsRegular.export),
                    child: const Text('Share'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
