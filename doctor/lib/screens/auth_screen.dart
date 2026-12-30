import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/doctor_logo.dart';
import '../widgets/section_card.dart';

enum AuthMode { signIn, register }

/// Single entry screen: sign in, or create the account that the registration
/// wizard then completes. Both paths use the shared Firebase project.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _auth = DoctorAuth();

  AuthMode _mode = AuthMode.signIn;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_mode == AuthMode.signIn) {
        await _auth.signIn(email: _email.text, password: _password.text);
      } else {
        await _auth.createAccount(
          email: _email.text,
          password: _password.text,
          displayName: '',
        );
      }
      // On success the auth gate replaces this screen, so nothing else to do.
    } catch (error) {
      if (!mounted) return;
      // An existing account must never dead-end on "already exists": switch to
      // the sign-in form with the address already filled in.
      final alreadyRegistered =
          _mode == AuthMode.register && isEmailAlreadyInUse(error);
      setState(() {
        _busy = false;
        if (alreadyRegistered) _mode = AuthMode.signIn;
        _error = alreadyRegistered
            ? 'এই ইমেইলে আগেই অ্যাকাউন্ট তৈরি হয়েছে। এখন পাসওয়ার্ড দিয়ে লগইন করুন। '
                  'পাসওয়ার্ড মনে না থাকলে "পাসওয়ার্ড ভুলে গেছেন?" চাপুন।'
            : authErrorMessage(error);
      });
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'আগে আপনার ইমেইল ঠিকানাটি লিখুন, তারপর রিসেট করুন।');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('পাসওয়ার্ড রিসেট লিংক ইমেইলে পাঠানো হয়েছে।')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'ইমেইল ঠিকানা লিখুন';
    if (!email.contains('@') || !email.contains('.')) {
      return 'সঠিক ইমেইল ঠিকানা লিখুন';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'পাসওয়ার্ড লিখুন';
    if (_mode == AuthMode.register && password.length < 8) {
      return 'কমপক্ষে ৮ অক্ষরের পাসওয়ার্ড দিন';
    }
    if (_mode == AuthMode.signIn && password.length < 6) {
      return 'পাসওয়ার্ড সঠিক নয়';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isRegister = _mode == AuthMode.register;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: DoctorLogoStacked(width: 236)),
                    const SizedBox(height: 6),
                    const Center(
                      child: Text(
                        'ডাক্তারদের জন্য আলাদা অ্যাপ',
                        style: TextStyle(
                          fontSize: 13,
                          color: DoctorPalette.muted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    SegmentedButton<AuthMode>(
                      segments: const [
                        ButtonSegment(
                          value: AuthMode.signIn,
                          label: Text('লগইন'),
                          icon: Icon(Icons.login, size: 18),
                        ),
                        ButtonSegment(
                          value: AuthMode.register,
                          label: Text('নতুন অ্যাকাউন্ট'),
                          icon: Icon(Icons.person_add_alt, size: 18),
                        ),
                      ],
                      selected: {_mode},
                      showSelectedIcon: false,
                      onSelectionChanged: _busy
                          ? null
                          : (selection) => setState(() {
                              _mode = selection.first;
                              _error = null;
                            }),
                      style: SegmentedButton.styleFrom(
                        selectedBackgroundColor: DoctorPalette.teal,
                        selectedForegroundColor: Colors.white,
                        side: const BorderSide(color: DoctorPalette.line),
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (isRegister) ...[
                      const Text(
                        'অ্যাকাউন্ট তৈরি করার পর প্রফেশনাল তথ্য ও BMDC কাগজপত্র দিতে হবে। '
                        'অ্যাডমিন যাচাই করার পর প্রোফাইলটি রোগীদের কাছে দৃশ্যমান হবে।',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DoctorPalette.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'ইমেইল',
                        hintText: 'doctor@example.com',
                        prefixIcon: Icon(Icons.alternate_email, size: 20),
                      ),
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: _obscure,
                      autofillHints: [
                        isRegister
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      textInputAction: isRegister
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onFieldSubmitted: (_) {
                        if (!isRegister) _submit();
                      },
                      decoration: InputDecoration(
                        labelText: 'পাসওয়ার্ড',
                        prefixIcon: const Icon(Icons.lock_outline, size: 20),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'দেখুন' : 'লুকান',
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                      validator: _validatePassword,
                    ),
                    if (isRegister) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirm,
                        enabled: !_busy,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'পাসওয়ার্ড আবার লিখুন',
                          prefixIcon: Icon(Icons.lock_reset, size: 20),
                        ),
                        validator: (value) {
                          if ((value ?? '') != _password.text) {
                            return 'পাসওয়ার্ড দুটি মিলছে না';
                          }
                          return null;
                        },
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      InlineMessage(message: _error!),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Text(isRegister ? 'অ্যাকাউন্ট তৈরি করুন' : 'লগইন করুন'),
                    ),
                    if (!isRegister)
                      TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('পাসওয়ার্ড ভুলে গেছেন?'),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'এই অ্যাপটি শুধু ডাক্তারদের জন্য। রোগীদের জন্য RelaxMet অ্যাপ ব্যবহার করুন।',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: DoctorPalette.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
