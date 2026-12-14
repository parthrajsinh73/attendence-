import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import 'auth_providers.dart';
import 'messages.dart';

enum _Action { email, google, reset }

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _showPassword = false;
  bool _reset = false;
  _Action? _busy;
  String _message = '';

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _toggleReset() {
    setState(() {
      _reset = !_reset;
      _password.clear();
      _showPassword = false;
      _message = '';
    });
  }

  Future<void> _run(_Action action) async {
    if (_busy != null) return;
    if (action != _Action.google && !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = action;
      _message = '';
    });
    final repo = ref.read(authRepositoryProvider);
    try {
      switch (action) {
        case _Action.email:
          await repo.signIn(_email.text, _password.text);
          TextInput.finishAutofillContext();
        case _Action.google:
          await repo.google();
        case _Action.reset:
          await repo.resetPassword(_email.text);
          if (mounted) {
            _message =
                'If you have an account, check your inbox for a reset link.';
          }
      }
    } catch (error) {
      if (mounted) _message = authMessage(error);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disabled = _busy != null;
    final submit = _reset ? _Action.reset : _Action.email;
    return GlassPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.calendarCheck,
                color: theme.colorScheme.primary,
                size: 27,
              ),
              const SizedBox(width: 10),
              const Text(
                'Daymark',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 44),
          Text(
            _reset ? 'Reset password' : 'Sign in',
            style: const TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w600,
              letterSpacing: -1.4,
              height: 1.12,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _reset
                ? 'Enter your email to receive a reset link.'
                : 'Use your campus email or Google account.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 26),
          GlassCard(
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _email,
                      enabled: !disabled,
                      autocorrect: false,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      textInputAction: _reset
                          ? TextInputAction.done
                          : TextInputAction.next,
                      onFieldSubmitted: _reset ? (_) => _run(submit) : null,
                      validator: (s) =>
                          RegExp(
                            r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                          ).hasMatch(s?.trim() ?? '')
                          ? null
                          : 'Enter a valid email address.',
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(LucideIcons.mail, size: 19),
                      ),
                    ),
                    if (!_reset) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        enabled: !disabled,
                        obscureText: !_showPassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _run(submit),
                        validator: (s) => s == null || s.isEmpty
                            ? 'Enter your password.'
                            : null,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(LucideIcons.lock, size: 19),
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? 'Hide password'
                                : 'Show password',
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? LucideIcons.eyeOff
                                  : LucideIcons.eye,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_message.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(_message),
                        ),
                      ),
                    const SizedBox(height: 22),
                    GlassButton(
                      label: _reset ? 'Send reset link' : 'Sign in',
                      primary: true,
                      icon: LucideIcons.arrowRight,
                      busy: _busy == submit,
                      onPressed: disabled ? null : () => _run(submit),
                    ),
                    if (!_reset) ...[
                      const SizedBox(height: 12),
                      GlassButton(
                        label: 'Continue with Google',
                        busy: _busy == _Action.google,
                        onPressed: disabled ? null : () => _run(_Action.google),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: disabled ? null : _toggleReset,
            child: Text(_reset ? 'Back to sign in' : 'Forgot password?'),
          ),
        ],
      ),
    );
  }
}
