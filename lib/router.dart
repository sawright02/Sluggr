import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'screens/card_screen.dart';
import 'screens/collection_screen.dart';
import 'screens/collections_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/search_screen.dart';
import 'screens/sign_in_screen.dart';

/// The sign-in page, returning to [from] afterwards.
String signInPath({String? from}) => Uri(
  path: '/sign-in',
  queryParameters: from == null ? null : {'from': from},
).toString();

/// Where to go once signed in: [from] if it is a page in this app.
String afterSignIn(String? from) =>
    from != null && from.startsWith('/') && !from.startsWith('//')
    ? from
    : '/collections';

String collectionPath(String id) => '/collections/${Uri.encodeComponent(id)}';

final routerProvider = Provider<GoRouter>((ref) {
  final signedIn = ValueNotifier(ref.read(currentUserProvider) != null);
  ref.listen(currentUserProvider, (_, user) => signedIn.value = user != null);

  final router = GoRouter(
    refreshListenable: signedIn,
    redirect: (context, state) {
      final path = state.uri.path;
      if (!signedIn.value && path.startsWith('/collections')) {
        return signInPath(from: state.uri.toString());
      }
      if (signedIn.value && path == '/sign-in') {
        return afterSignIn(state.uri.queryParameters['from']);
      }
      return null;
    },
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
          GoRoute(
            path: 'sign-in',
            builder: (context, state) =>
                SignInScreen(from: state.uri.queryParameters['from']),
          ),
          GoRoute(
            path: 'collections',
            builder: (context, state) => const CollectionsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    CollectionScreen(collectionId: state.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    signedIn.dispose();
  });
  return router;
});
