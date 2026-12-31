import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import 'collections_screen.dart';

/// Loads the user's collections and prices again when [child], which must
/// scroll, is pulled down.
class PullToRefresh extends ConsumerWidget {
  const PullToRefresh({required this.child, super.key});

  final Widget child;

  static const _longest = Duration(seconds: 20);

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      // Checked first, so that being offline leaves what is showing alone
      // instead of retrying for a while.
      await ref
          .read(collectionRepositoryProvider)
          .collections()
          .timeout(_longest);
    } catch (_) {
      if (context.mounted) showFailure(context, 'Couldn’t refresh.');
      return;
    }
    if (!context.mounted) return;
    refreshCards(ref.invalidate);
    // Listened to, since not every page shows it and it would be dropped.
    final cards = ref.listenManual(allCardsProvider.future, (_, _) {});
    try {
      await cards.read().timeout(_longest);
    } catch (_) {
      // Slow or failed prices keep trying, with the old ones showing.
    } finally {
      cards.close();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => _refresh(context, ref),
      child: child,
    );
  }
}
