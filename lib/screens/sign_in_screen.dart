import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/auth_service.dart';
import '../data/providers.dart';
import '../router.dart';
import 'page_body.dart';

/// Email and password sign-in, and account creation. Goes to [from] once
/// the user is signed in.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({this.from, this.linkError, super.key});

  /// The page that sent the user here.
  final String? from;

  /// Why the emailed link that led here didn't work.
  final String? linkError;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _error = widget.linkError;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    final auth = ref.read(authServiceProvider);
    final email = _email.text.trim();
    try {
      if (_creating) {
        final result = await auth.signUp(
          email: email,
          password: _password.text,
        );
        if (result == SignUpResult.confirmEmail && mounted) {
          setState(() {
            _creating = false;
            _notice =
                'We sent a link to $email. Open it to confirm your '
                'account, then sign in here.';
          });
        }
      } else {
        await auth.signIn(email: email, password: _password.text);
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendReset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _notice = null;
        _error = 'Enter your email address, then tap Forgot password.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await ref.read(authServiceProvider).sendPasswordReset(email);
      if (mounted) {
        setState(
          () => _notice =
              'If $email has an account, we sent it a link to choose a new '
              'password. Open it in this browser.',
        );
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The router's redirect misses this page when it was pushed on top of
    // another, so leave from here.
    ref.listen(currentUserProvider, (_, user) {
      if (user != null) context.go(afterSignIn(widget.from));
    });
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_creating ? 'Create account' : 'Sign in')),
      body: PageBody(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Sign in to save cards to your collections.'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => (value ?? '').trim().contains('@')
                    ? null
                    : 'Enter your email address.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: true,
                autofillHints: [
                  _creating
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: _creating ? 'At least 8 characters.' : null,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if ((value ?? '').isEmpty) return 'Enter your password.';
                  if (_creating && value!.length < 8) {
                    return 'Use at least 8 characters.';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _busy ? null : _submit(),
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 16),
                Text(error, style: TextStyle(color: colors.error)),
              ],
              if (_notice case final notice?) ...[
                const SizedBox(height: 16),
                Text(notice),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_creating ? 'Create account' : 'Sign in'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _creating = !_creating;
                        _error = null;
                        _notice = null;
                      }),
                child: Text(
                  _creating
                      ? 'Have an account? Sign in'
                      : 'New here? Create an account',
                ),
              ),
              if (!_creating)
                TextButton(
                  onPressed: _busy ? null : _sendReset,
                  child: const Text('Forgot password?'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
