import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'accounts.dart';

enum _Mode { signIn, create, reset }

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.accounts,
    required this.onEnter,
  });
  final AccountStore accounts;
  final void Function(String) onEnter;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final form = GlobalKey<FormState>();
  late final email = TextEditingController(text: widget.accounts.lastEmail);
  final name = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  _Mode mode = _Mode.signIn;
  bool remember = true;
  bool hide = true;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final controller in [email, name, password, code]) {
      controller.dispose();
    }
    super.dispose();
  }

  void switchMode(_Mode next) => setState(() {
    mode = next;
    error = null;
    hide = true;
    password.clear();
    code.clear();
  });

  Future<void> enter({bool guest = false}) async {
    if (busy || (!guest && !form.currentState!.validate())) return;
    setState(() {
      busy = true;
      error = null;
    });
    final account = guest
        ? AccountStore.guest
        : AccountStore.normalize(email.text);
    try {
      if (!guest) {
        switch (mode) {
          case _Mode.signIn:
            if (!await widget.accounts.verify(account, password.text)) {
              throw const FormatException(
                'The email or password did not match.',
              );
            }
          case _Mode.create:
            final recovery = await widget.accounts.register(
              account,
              name.text,
              password.text,
            );
            if (!mounted) return;
            await showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (context) => AlertDialog(
                title: const Text('Save your recovery code'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Keep this code somewhere safe. You will need it to reset your password.',
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      recovery,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: recovery));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Recovery code copied.'),
                          ),
                        );
                      }
                    },
                    child: const Text('Copy code'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('I saved it'),
                  ),
                ],
              ),
            );
          case _Mode.reset:
            await widget.accounts.reset(account, code.text, password.text);
            if (!mounted) return;
            switchMode(_Mode.signIn);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Password updated. Sign in with the new password.',
                ),
              ),
            );
            return;
        }
      }
      await widget.accounts.setSession(account, remember: guest || remember);
      if (mounted) widget.onEnter(account);
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not save the account on this device. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: AutofillGroup(
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(17),
                            ),
                            child: Icon(
                              Icons.fitness_center_rounded,
                              color: colors.onPrimary,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'SetWise',
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.5,
                              ),
                        ),
                        const SizedBox(height: 6),
                        const Text('Log your lifts and see what to try next.'),
                        const SizedBox(height: 24),
                        Text(
                          switch (mode) {
                            _Mode.signIn => 'Sign in',
                            _Mode.create => 'Create an account',
                            _Mode.reset => 'Reset password',
                          },
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          mode == _Mode.reset
                              ? 'Enter the recovery code you saved when you signed up.'
                              : 'Your account and workouts are saved on this device.',
                        ),
                        const SizedBox(height: 16),
                        if (mode == _Mode.create) ...[
                          TextFormField(
                            controller: name,
                            enabled: !busy,
                            maxLength: 40,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Display name',
                              counterText: '',
                            ),
                            validator: (value) =>
                                value!.trim().isEmpty ? 'Enter a name' : null,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: email,
                          enabled: !busy,
                          keyboardType: TextInputType.emailAddress,
                          maxLength: 254,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            counterText: '',
                          ),
                          validator: (value) =>
                              RegExp(
                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                              ).hasMatch(value!.trim())
                              ? null
                              : 'Enter a valid email',
                        ),
                        const SizedBox(height: 12),
                        if (mode == _Mode.reset) ...[
                          TextFormField(
                            controller: code,
                            enabled: !busy,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Recovery code',
                            ),
                            validator: (value) => value!.trim().isEmpty
                                ? 'Enter your recovery code'
                                : null,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: password,
                          enabled: !busy,
                          obscureText: hide,
                          maxLength: 128,
                          autofillHints: [
                            mode == _Mode.signIn
                                ? AutofillHints.password
                                : AutofillHints.newPassword,
                          ],
                          onFieldSubmitted: (_) => enter(),
                          validator: (value) => value!.length < 8
                              ? 'Use at least 8 characters'
                              : null,
                          decoration: InputDecoration(
                            labelText: mode == _Mode.reset
                                ? 'New password'
                                : 'Password',
                            counterText: '',
                            suffixIcon: IconButton(
                              tooltip: hide ? 'Show password' : 'Hide password',
                              onPressed: () => setState(() => hide = !hide),
                              icon: Icon(
                                hide
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        if (mode != _Mode.reset)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: const Text('Keep me signed in'),
                            value: remember,
                            onChanged: busy
                                ? null
                                : (value) => setState(() => remember = value!),
                          ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              error!,
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                        if (mode == _Mode.reset) const SizedBox(height: 12),
                        FilledButton(
                          onPressed: busy ? null : () => enter(),
                          child: Text(
                            busy
                                ? 'Please wait…'
                                : switch (mode) {
                                    _Mode.signIn => 'Sign in',
                                    _Mode.create => 'Create account',
                                    _Mode.reset => 'Update password',
                                  },
                          ),
                        ),
                        if (mode == _Mode.signIn) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: busy ? null : () => enter(guest: true),
                            child: const Text('Continue as guest'),
                          ),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => switchMode(_Mode.reset),
                                child: const Text('Forgot password?'),
                              ),
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => switchMode(_Mode.create),
                                child: const Text('Create account'),
                              ),
                            ],
                          ),
                        ] else
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => switchMode(_Mode.signIn),
                            child: const Text('Back to sign in'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
