import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/card_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/search_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SearchScreen(),
        routes: [
          GoRoute(
            path: 'scan',
            builder: (context, state) => const ScanScreen(),
          ),
          GoRoute(
            path: 'cards/:id',
            builder: (context, state) =>
                CardScreen(cardId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
