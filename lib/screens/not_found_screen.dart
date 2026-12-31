import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'page_body.dart';

/// For an address that leads nowhere, such as a mistyped link.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBody(
        child: PageMessage(
          'There’s no page at this address.',
          action: FilledButton(
            onPressed: () => context.go('/'),
            child: const Text('Go to home'),
          ),
        ),
      ),
    );
  }
}
