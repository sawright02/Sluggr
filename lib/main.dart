import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';

void main() {
  runApp(const ProviderScope(child: CardPriceApp()));
}

class CardPriceApp extends ConsumerWidget {
  const CardPriceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Card Price App',
      routerConfig: ref.watch(routerProvider),
    );
  }
}
