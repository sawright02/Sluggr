import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'screens/card_screen.dart';
import 'screens/collection_screen.dart';
import 'screens/collections_screen.dart';
import 'screens/home_screen.dart';
import 'screens/new_password_screen.dart';
import 'screens/not_found_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/search_screen.dart';
import 'screens/sign_in_screen.dart';

/// The sign-in page, returning to [from] afterwards. [linkError] explains
/// why an emailed link didn't work.
String signInPath({String? from, String? linkError}) {
  final query = {'from': ?from, 'link_error': ?linkError};
  return Uri(
    path: '/sign-in',
    queryParameters: query.isEmpty ? null : query,
  ).toString();
}

/// What to tell the user when an emailed link comes back with an error. On
/// the web, Supabase puts it in the URL fragment, which the router reads as a
/// path like `/error=access_denied&error_code=otp_expired&...`.
String? emailLinkError(Uri uri) {
  final path = uri.path;
  if (!path.startsWith('/error=')) return null;
  final params = Uri.splitQueryString(path.substring(1));
  return switch (params['error_code']) {
    'otp_expired' =>
      'That email link has expired or was already used. '
          'Request a new one below.',
    _ =>
      params['error_description'] ??
          'That email link didn’t work. Request a new one below.',
  };
}

/// Where to go once signed in: [from] if it is a page in this app.
String afterSignIn(String? from) =>
    from != null && from.startsWith('/') && !from.startsWith('//')
    ? from
    : '/collections';

/// Where a password reset link leads, once it has signed the user in.
const newPasswordPath = '/new-password';

/// The search page, already showing results if there is a [query].
String searchPath([String? query]) => Uri(
  path: '/search',
  queryParameters: query == null ? null : {'q': query},
).toString();

/// A card opened from search, so going back returns to the results.
String foundCardPath(String id) => '/search/cards/${Uri.encodeComponent(id)}';

String collectionPath(String id) => '/collections/${Uri.encodeComponent(id)}';

final routerProvider = Provider<GoRouter>((ref) {
  final signedIn = ValueNotifier(ref.read(currentUserProvider) != null);
  ref.listen(currentUserProvider, (_, user) => signedIn.value = user != null);

  final router = GoRouter(
    refreshListenable: signedIn,
    redirect: (context, state) {
      final path = state.uri.path;
      if (emailLinkError(state.uri) case final error?) {
        return signInPath(linkError: error);
      }
      if (!signedIn.value && path.startsWith('/collections')) {
        return signInPath(from: state.uri.toString());
      }
      if (!signedIn.value && path == newPasswordPath) return signInPath();
      if (signedIn.value && path == '/sign-in') {
        return afterSignIn(state.uri.queryParameters['from']);
      }
      return null;
    },
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'search',
            builder: (context, state) =>
                SearchScreen(query: state.uri.queryParameters['q']),
            routes: [
              GoRoute(
                path: 'cards/:id',
                builder: (context, state) =>
                    CardScreen(cardId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: 'scan',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ScanScreen()),
          ),
          GoRoute(
            path: 'cards/:id',
            builder: (context, state) =>
                CardScreen(cardId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'sign-in',
            builder: (context, state) => SignInScreen(
              from: state.uri.queryParameters['from'],
              linkError: state.uri.queryParameters['link_error'],
            ),
          ),
          GoRoute(
            path: newPasswordPath.substring(1),
            builder: (context, state) => const NewPasswordScreen(),
          ),
          GoRoute(
            path: 'collections',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: CollectionsScreen()),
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
  final recoveries = ref
      .read(authServiceProvider)
      .passwordRecoveries
      .listen((_) => router.go(newPasswordPath));
  ref.onDispose(() {
    recoveries.cancel();
    router.dispose();
    signedIn.dispose();
  });
  return router;
});
