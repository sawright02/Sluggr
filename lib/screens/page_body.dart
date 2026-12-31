import 'package:material_ui/material_ui.dart';

/// Keeps content at a readable width on wide web windows.
class PageBody extends StatelessWidget {
  const PageBody({required this.child, this.maxWidth = 720, super.key});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}

/// A short centered message in place of content, with an optional action
/// below it.
class PageMessage extends StatelessWidget {
  const PageMessage(this.text, {this.action, this.canPull = false, super.key});

  final String text;
  final Widget? action;

  /// Whether it can be pulled down anywhere on the page, to refresh.
  final bool canPull;

  @override
  Widget build(BuildContext context) {
    final message = Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action case final action?) ...[
            const SizedBox(height: 12),
            action,
          ],
        ],
      ),
    );
    // Scrolls if large text leaves too little room.
    if (!canPull) return Center(child: SingleChildScrollView(child: message));
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: constraints.maxWidth,
            minHeight: constraints.maxHeight,
          ),
          child: Center(child: message),
        ),
      ),
    );
  }
}
