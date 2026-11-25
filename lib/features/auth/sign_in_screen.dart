import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../data/email_link_controller.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  String? _sentTo;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _sendLink() async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).sendSignInLink(email);
      if (mounted) setState(() => _sentTo = email);
    } catch (e) {
      if (mounted) showMessage(context, describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Finishes a link opened on a device that didn't send it.
  Future<void> _confirmEmail(String link) async {
    if (!_form.currentState!.validate()) return;
    await ref.read(emailLinkProvider.notifier).complete(email: _email.text.trim(), link: link);
  }

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      if (mounted) showMessage(context, describeAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final link = ref.watch(emailLinkProvider);

    final Widget body;
    if (link.completing) {
      body = const _Status(icon: Icons.mark_email_read_outlined, title: 'Signing you in…', busy: true);
    } else if (link.linkAwaitingEmail != null) {
      body = _confirmStep(theme, link);
    } else if (_sentTo != null) {
      body = _sentStep();
    } else {
      body = _emailStep(theme);
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Shiriki',
                      style: theme.textTheme.displaySmall
                          ?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
                  const SizedBox(height: 8),
                  Text('Borrow what you need. Lend what you don\'t use. Give away what you\'re done with.',
                      style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 40),
                  body,
                  const SizedBox(height: 32),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('By continuing you agree to the', style: theme.textTheme.bodySmall),
                      TextButton(onPressed: () => context.push('/terms'), child: const Text('Terms of use')),
                      Text('and', style: theme.textTheme.bodySmall),
                      TextButton(onPressed: () => context.push('/privacy'), child: const Text('Privacy policy')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emailStep(ThemeData theme) => Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sign in or create an account', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email address', hintText: 'amina@gmail.com'),
              validator: Validators.email,
              onFieldSubmitted: (_) => _sendLink(),
            ),
            const SizedBox(height: 8),
            Text('We\'ll email you a link. Tap it to sign in, no password needed.', style: theme.textTheme.bodySmall),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _sendLink,
              child: const Text('Email me a sign-in link'),
            ),
            if (AuthRepository.googleAvailable) ...[
              const SizedBox(height: 20),
              Row(children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('or', style: theme.textTheme.bodySmall),
                ),
                const Expanded(child: Divider()),
              ]),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: _busy ? null : _google,
                child: const Text('Continue with Google'),
              ),
            ],
          ],
        ),
      );

  Widget _sentStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Status(
            icon: Icons.mark_email_unread_outlined,
            title: 'Check your email',
            message: 'We sent a sign-in link to $_sentTo. Open it on this device to continue.\n\n'
                'Can\'t find it? Look in your spam or promotions folder.',
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: _busy ? null : _sendLink,
            child: const Text('Send the link again'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : () => setState(() => _sentTo = null),
            child: const Text('Use a different email'),
          ),
        ],
      );

  Widget _confirmStep(ThemeData theme, EmailLinkState state) => Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Confirm your email', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('This sign-in link was opened on a different device or browser. Enter the email it was sent to.',
                style: theme.textTheme.bodyMedium),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(state.error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email address'),
              validator: Validators.email,
              onFieldSubmitted: (_) => _confirmEmail(state.linkAwaitingEmail!),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => _confirmEmail(state.linkAwaitingEmail!),
              child: const Text('Sign in'),
            ),
            TextButton(
              onPressed: () => ref.read(emailLinkProvider.notifier).clear(),
              child: const Text('Start again'),
            ),
          ],
        ),
      );
}

class _Status extends StatelessWidget {
  const _Status({required this.icon, required this.title, this.message, this.busy = false});
  final IconData icon;
  final String title;
  final String? message;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 40, color: theme.colorScheme.primary),
        const SizedBox(height: 12),
        Text(title, style: theme.textTheme.titleLarge),
        if (message != null) ...[
          const SizedBox(height: 8),
          Text(message!, style: theme.textTheme.bodyMedium),
        ],
        if (busy) ...[const SizedBox(height: 16), const LinearProgressIndicator()],
      ],
    );
  }
}
