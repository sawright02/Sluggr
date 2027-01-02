import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/auth_service.dart';
import '../data/providers.dart';
import '../data/recent_searches.dart';
import '../theme.dart';

/// Deletes the signed-in user's account, if they agree and enter their
/// password, then leaves for the home page signed out.
Future<void> deleteAccount(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authServiceProvider);
  final searches = ref.read(recentSearchesProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);

  final deleted = await showDialog<bool>(
    context: context,
    builder: (context) => const _DeleteAccountDialog(),
  );
  if (deleted != true) return;

  searches.clear();
  // Leave first, or the router sends a signed-out user here to the sign-in
  // page.
  router.go('/');
  // The account is gone, so all that matters is forgetting it here.
  auth.signOut().ignore();
  messenger.showSnackBar(
    const SnackBar(content: Text('Your account was deleted.')),
  );
}

/// Pops true once the account is deleted.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .deleteAccount(password: _password.text);
      if (mounted) Navigator.pop(context, true);
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failure.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(currentUserProvider)?.email ?? '';
    final colors = Theme.of(context).colorScheme;
    // Once started, it can't be called off.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Delete your account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The account for $email, and all your collections and the cards '
              'in them, will be deleted for good. This can’t be undone.',
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _password,
              enabled: !_busy,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: dialogField(
                context,
                InputDecoration(
                  labelText: 'Your password',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
              ),
              onSubmitted: (_) => _delete(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ListenableBuilder(
            listenable: _password,
            builder: (context, _) => FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: _busy || _password.text.isEmpty ? null : _delete,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Delete account'),
            ),
          ),
        ],
      ),
    );
  }
}
