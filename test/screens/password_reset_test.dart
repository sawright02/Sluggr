import 'package:sluggr/main.dart';
import 'package:sluggr/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';

void main() {
  late FakeAuthService auth;
  late ProviderContainer container;

  Future<void> start(WidgetTester tester, {String path = '/sign-in'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      retry: (count, error) => null,
      overrides: fakeBackend(auth: auth),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go(path);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String label, String text) =>
      tester.enterText(find.widgetWithText(TextFormField, label), text);

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  setUp(() => auth = FakeAuthService());

  testWidgets('sends a reset link to the email entered', (tester) async {
    await start(tester);
    await enter(tester, 'Email', ' fan@example.com ');
    await tapText(tester, 'Forgot password?');

    expect(auth.resetsSent, ['fan@example.com']);
    expect(find.textContaining('sent it a link'), findsOneWidget);
  });

  testWidgets('asks for an email before sending a reset link', (tester) async {
    await start(tester);
    await tapText(tester, 'Forgot password?');

    expect(auth.resetsSent, isEmpty);
    expect(find.textContaining('Enter your email address, then'), findsOne);
  });

  testWidgets('hides Forgot password while creating an account', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'New here? Create an account');

    expect(find.text('Forgot password?'), findsNothing);
  });

  testWidgets('a reset link leads to a new password, which then works', (
    tester,
  ) async {
    await start(tester, path: '/');
    auth.openResetLink('fan@example.com');
    await tester.pumpAndSettle();

    expect(find.text('Choose a new password for fan@example.com.'), findsOne);

    await enter(tester, 'New password', 'newpassword');
    await enter(tester, 'Confirm new password', 'different');
    await tapText(tester, 'Save password');
    expect(find.text('The passwords don’t match.'), findsOneWidget);

    await enter(tester, 'Confirm new password', 'newpassword');
    await tapText(tester, 'Save password');
    expect(find.text('Password changed.'), findsOneWidget);
    expect(find.text('New password'), findsNothing);

    await auth.signOut();
    await auth.signIn(email: 'fan@example.com', password: 'newpassword');
    expect(auth.currentUser?.email, 'fan@example.com');
  });

  testWidgets('the new password page needs a signed-in user', (tester) async {
    await start(tester, path: newPasswordPath);

    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.text('Save password'), findsNothing);
  });

  testWidgets('explains an expired email link on the sign-in page', (
    tester,
  ) async {
    await start(
      tester,
      path:
          '/error=access_denied&error_code=otp_expired'
          '&error_description=Email+link+is+invalid+or+has+expired&sb=',
    );

    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.textContaining('expired or was already used'), findsOne);
  });

  test('reads other link errors from their description', () {
    expect(
      emailLinkError(
        Uri.parse('/error=server_error&error_description=Something+broke'),
      ),
      'Something broke',
    );
    expect(emailLinkError(Uri.parse('/cards/1')), isNull);
    expect(signInPath(), '/sign-in');
  });
}
