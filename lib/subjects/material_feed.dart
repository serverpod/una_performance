// The comparison is against Material as apps use it today, imported from
// the SDK.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../bench/subject.dart';
import '../data.dart';

final _theme = ThemeData(
  useMaterial3: true,
  colorSchemeSeed: const Color(0xFF2563EB),
  brightness: Brightness.light,
);

/// The feed as a standard Material 3 app: `MaterialApp`, `Scaffold`, a
/// large `SliverAppBar`, `Card`s and a `NavigationBar`.
class MaterialSubject extends StatelessWidget {
  const MaterialSubject({required this.controller, super.key});

  final SubjectController controller;

  @override
  Widget build(BuildContext context) {
    return SubjectScope(
      controller: controller,
      child: MaterialApp(
        navigatorKey: controller.navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: _theme,
        themeMode: ThemeMode.light,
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
  final _menu = MenuController();
  final _tooltip = GlobalKey<TooltipState>();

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
    super.dispose();
  }

  @override
  void openDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text(
          'It will be removed from your profile and from everyone’s feed. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  void openSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // Sized to its content, as Una's sheet is.
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Share post',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final (title, subtitle) in sheetRows)
              ListTile(
                leading: const Icon(Icons.ios_share),
                title: Text(title),
                subtitle: Text(subtitle),
                onTap: () {},
              ),
            const SizedBox(height: 8),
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
  void showTooltip() => _tooltip.currentState?.ensureTooltipVisible();

  @override
  void hideTooltip() => Tooltip.dismissAllToolTips();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: CustomScrollView(
        controller: scrollController,
        slivers: [
          SliverAppBar.large(
            title: const Text('Feed'),
            actions: [
              Tooltip(
                key: _tooltip,
                message: 'Notifications',
                child: IconButton(
                  icon: const Icon(Icons.notifications_none),
                  onPressed: () {},
                ),
              ),
              MenuAnchor(
                controller: _menu,
                menuChildren: [
                  for (final row in menuRows)
                    MenuItemButton(onPressed: () {}, child: Text(row)),
                ],
                builder: (context, controller, _) => IconButton(
                  icon: const Icon(Icons.more_horiz),
                  onPressed: () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
                ),
              ),
            ],
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              12,
              4,
              12,
              MediaQuery.paddingOf(context).bottom + 96,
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (_) {},
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            label: 'Messages',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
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
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
            leading: CircleAvatar(backgroundImage: post.avatar),
            title: Text(
              post.author,
              style: theme.textTheme.titleSmall,
            ),
            subtitle: Text(post.time),
            trailing: IconButton(
              icon: const Icon(Icons.more_horiz),
              onPressed: () {},
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(post.text, style: theme.textTheme.bodyMedium),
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
                  ActionChip(label: Text('#$tag'), onPressed: () {}),
              ],
            ),
          ),
          const Divider(height: 24, indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.favorite_border),
                    label: Text('${post.likes}'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text('${post.comments}'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Share'),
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
