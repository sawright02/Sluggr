import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import 'brand.dart';
import 'page_body.dart';

enum AppTab { home, scan, collections }

/// A main page, with the bar that switches between them: at the bottom on
/// phones, and at the top of wide windows.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.tab,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    super.key,
  });

  final AppTab tab;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final page = Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: wide ? null : _TabBar(tab: tab),
      body: body,
    );
    if (!wide) return page;
    return Material(
      child: Column(
        children: [
          _TabBar(tab: tab, atTop: true),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: page,
            ),
          ),
        ],
      ),
    );
  }
}

/// The top of a main page: a large title, lined up with a [PageBody] below it.
class PageTitleBar extends StatelessWidget implements PreferredSizeWidget {
  const PageTitleBar(this.title, {this.actions, super.key});

  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    final margin = (MediaQuery.sizeOf(context).width - 720) / 2;
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 72,
      titleSpacing: 20 + max(0, margin),
      actionsPadding: EdgeInsets.only(right: 8 + max(0, margin)),
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(title, style: Theme.of(context).textTheme.headlineLarge),
      ),
      actions: [const AppearanceButton(), ...?actions],
    );
  }
}

class _TabBar extends ConsumerWidget {
  const _TabBar({required this.tab, this.atTop = false});

  final AppTab tab;
  final bool atTop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = BorderSide(
      color: Theme.of(context).colorScheme.outlineVariant,
    );
    // As in iOS tab bars, labels grow only a little, or they wouldn't fit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: atTop ? Border(bottom: line) : Border(top: line),
        ),
        child: SafeArea(
          top: atTop,
          bottom: !atTop,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _TabItem(
                        icon: Icons.home_outlined,
                        label: 'Home',
                        selected: tab == AppTab.home,
                        onTap: () => context.go('/'),
                      ),
                    ),
                    if (ref.watch(cardPhotoReaderProvider).isSupported)
                      Semantics(
                        selected: tab == AppTab.scan,
                        child: FilledButton.icon(
                          onPressed: () => context.go('/scan'),
                          icon: Icon(
                            tab == AppTab.scan
                                ? Icons.photo_camera
                                : Icons.photo_camera_outlined,
                          ),
                          label: const Text('Scan'),
                        ),
                      ),
                    Expanded(
                      child: _TabItem(
                        icon: Icons.collections_bookmark_outlined,
                        label: 'Collections',
                        selected: tab == AppTab.collections,
                        onTap: () => context.go('/collections'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
