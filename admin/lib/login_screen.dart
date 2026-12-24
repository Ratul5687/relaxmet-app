// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'auth.dart';
import 'brand.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final busy = session.status == SessionStatus.authenticating;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AdminColors.midnight, AdminColors.navy, Color(0xFF102746)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: RelaxMetMark(size: 72)),
                          const SizedBox(height: 12),
                          const Text(
                            'RelaxMet Admin',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Authorized Firebase administrators only',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AdminColors.muted),
                          ),
                          const SizedBox(height: 24),
                          if (session.message != null) ...[
                            Container(
                              key: const Key('login-message'),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AdminColors.coral.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                session.message!,
                                style: const TextStyle(
                                  color: AdminColors.coral,
                                  height: 1.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            key: const Key('login-email'),
                            controller: _email,
                            enabled: !busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.username],
                            decoration: const InputDecoration(
                              labelText: 'Admin username or email',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) {
                              final identifier = value?.trim() ?? '';
                              if (identifier.isEmpty) {
                                return 'Username or email is required.';
                              }
                              if (!isValidAdminLoginIdentifier(identifier)) {
                                return 'Enter a valid username or email address.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('login-password'),
                            controller: _password,
                            enabled: !busy,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? 'Password is required.'
                                : null,
                            onFieldSubmitted: busy
                                ? null
                                : (_) => _signIn(session),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              key: const Key('forgot-password'),
                              onPressed: busy
                                  ? null
                                  : () => showDialog<void>(
                                      context: context,
                                      builder: (_) => PasswordResetDialog(
                                        session: session,
                                        initialEmail: _email.text,
                                      ),
                                    ),
                              child: const Text('Reset password'),
                            ),
                          ),
                          FilledButton.icon(
                            key: const Key('login-submit'),
                            onPressed: busy ? null : () => _signIn(session),
                            icon: busy
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(busy ? 'Signing in…' : 'Sign in'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            key: const Key('login-google'),
                            onPressed: busy
                                ? null
                                : () => _signInWithGoogle(session),
                            icon: const Icon(Icons.account_circle_outlined),
                            label: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text('Continue with Google'),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Google sign-in uses Firebase OAuth. RelaxMet never receives your Google password.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AdminColors.muted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 22),
                          const Divider(),
                          const SizedBox(height: 12),
                          const Text(
                            'First super admin',
                            style: TextStyle(
                              color: AdminColors.cyan,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Create a Firebase Authentication user in the trusted Firebase Console. Copy that user\'s UID and create adminUsers/{uid} with roles: ["superAdmin"] and active: true. Never store a password in Firestore.',
                            style: TextStyle(
                              color: AdminColors.muted,
                              height: 1.45,
                              fontSize: 12,
                            ),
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
      ),
    );
  }

  Future<void> _signInWithGoogle(AdminSession session) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await session.signInWithGoogle();
    if (mounted) _password.clear();
  }

  Future<void> _signIn(AdminSession session) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await session.signIn(_email.text, _password.text);
    if (mounted) _password.clear();
  }
}

class PasswordResetDialog extends StatefulWidget {
  const PasswordResetDialog({
    super.key,
    required this.session,
    required this.initialEmail,
  });

  final AdminSession session;
  final String initialEmail;

  @override
  State<PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<PasswordResetDialog> {
  late final TextEditingController _email;
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset admin password'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('reset-email'),
                controller: _email,
                enabled: !_busy && !_completed,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) =>
                    value != null && value.trim().contains('@')
                    ? null
                    : 'Enter a valid email address.',
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AdminColors.coral),
                  ),
                ),
              if (_completed)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'The password reset request completed. Check the account inbox.',
                    style: TextStyle(color: AdminColors.green),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(_completed ? 'Close' : 'Cancel'),
        ),
        if (!_completed)
          FilledButton(
            key: const Key('reset-submit'),
            onPressed: _busy ? null : _reset,
            child: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Send reset email'),
          ),
      ],
    );
  }

  Future<void> _reset() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.sendPasswordReset(_email.text);
      if (mounted) {
        setState(() {
          _completed = true;
          _busy = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _busy = false;
        });
      }
    }
  }
}

/// Shown instead of the console until a temporary password is replaced.
class ForcePasswordChangeScreen extends StatefulWidget {
  const ForcePasswordChangeScreen({super.key});

  @override
  State<ForcePasswordChangeScreen> createState() =>
      _ForcePasswordChangeScreenState();
}

class _ForcePasswordChangeScreenState extends State<ForcePasswordChangeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Set your own password',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'You signed in with a temporary password. Choose a private password of at least 12 characters to unlock the admin console.',
                        style: TextStyle(
                          color: AdminColors.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        key: const Key('new-password'),
                        controller: _password,
                        obscureText: true,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'New password',
                        ),
                        validator: (value) => (value?.length ?? 0) >= 12
                            ? null
                            : 'Use at least 12 characters.',
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const Key('confirm-password'),
                        controller: _confirmation,
                        obscureText: true,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'Confirm new password',
                        ),
                        validator: (value) => value == _password.text
                            ? null
                            : 'The two passwords do not match.',
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: AdminColors.coral),
                          ),
                        ),
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('change-password-submit'),
                        onPressed: _busy ? null : _change,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            _busy ? 'Updating…' : 'Save password and continue',
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => context.read<AdminSession>().signOut(),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _change() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AdminSession>().changePassword(_password.text);
      _password.clear();
      _confirmation.clear();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _busy = false;
        });
      }
    }
  }
}
