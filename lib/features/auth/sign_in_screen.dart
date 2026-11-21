import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _phoneForm = GlobalKey<FormState>();
  final _codeForm = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_phoneForm.currentState!.validate()) return;
    final number = Validators.normalizePhone(_phone.text)!;
    setState(() => _busy = true);
    await ref.read(authRepositoryProvider).sendCode(
          number,
          onCodeSent: () {
            if (!mounted) return;
            setState(() {
              _busy = false;
              _sentTo = number;
            });
          },
          onError: (message) {
            if (!mounted) return;
            setState(() => _busy = false);
            showMessage(context, message);
          },
        );
  }

  Future<void> _confirm() async {
    if (!_codeForm.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).confirmCode(_code.text.trim());
      // The router moves on when the sign-in state changes
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(context, describeAuthError(e));
    } on AuthFlowException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                  if (_sentTo == null) _phoneStep(theme) else _codeStep(theme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _phoneStep(ThemeData theme) => Form(
        key: _phoneForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sign in with your phone number', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: const InputDecoration(labelText: 'Phone number', hintText: '0712 345 678'),
              validator: Validators.phone,
              onFieldSubmitted: (_) => _sendCode(),
            ),
            const SizedBox(height: 8),
            Text('We\'ll send you a 6-digit code by SMS.', style: theme.textTheme.bodySmall),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _sendCode,
              child: _busy ? const _Spinner() : const Text('Send code'),
            ),
          ],
        ),
      );

  Widget _codeStep(ThemeData theme) => Form(
        key: _codeForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enter the code sent to $_sentTo', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            TextFormField(
              controller: _code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: const InputDecoration(labelText: '6-digit code'),
              validator: Validators.smsCode,
              onFieldSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _confirm,
              child: _busy ? const _Spinner() : const Text('Sign in'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _sentTo = null;
                        _code.clear();
                      }),
              child: const Text('Use a different number or resend'),
            ),
          ],
        ),
      );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5));
}
