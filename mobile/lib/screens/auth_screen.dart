import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/app_ui.dart';
import '../widgets/brand.dart';

enum _AuthMode { login, register }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  var _mode = _AuthMode.register;
  var _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit(AppState state) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);
    final result = _mode == _AuthMode.register
        ? await state.register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
          )
        : await state.login(email: _email.text, password: _password.text);
    if (!mounted || result == null) return;
    setState(() {
      _error = switch (result) {
        'exists' => context.trRead(
          'এই ইমেইলে একটি অ্যাকাউন্ট আছে। লগইন করুন।',
          'An account already exists for this email. Please sign in.',
        ),
        'storage' => context.trRead(
          'ডিভাইসে অ্যাকাউন্ট সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
          'The account could not be saved on this device. Please try again.',
        ),
        _ => context.trRead(
          'ইমেইল বা পাসওয়ার্ড সঠিক নয়।',
          'The email or password is incorrect.',
        ),
      };
    });
  }

  Future<void> _continueAsGuest(AppState state) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final result = await state.continueAsGuest();
    if (!mounted || result == null) return;
    setState(() {
      _error = context.trRead(
        'ডিভাইসে অতিথি সেশন সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
        'The guest session could not be saved on this device. Please try again.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isRegister = _mode == _AuthMode.register;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: const BrandName(compact: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: context.tr('ভাষা বদলান', 'Change language'),
                          onPressed: () => state.setLanguage(
                            state.language == 'bn' ? 'en' : 'bn',
                          ),
                          icon: const Icon(Icons.translate_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        width: 126,
                        height: 126,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surface,
                          border: Border.all(color: AppColors.line),
                          boxShadow: AppShadows.lifted,
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/companion_robot.jpg',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      isRegister
                          ? context.tr(
                              'আপনার নিরাপদ জায়গা তৈরি করুন',
                              'Create your safe space',
                            )
                          : context.tr('আবার স্বাগতম', 'Welcome back'),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr(
                        'এই সংস্করণে অ্যাকাউন্ট শুধু এই ডিভাইসে সংরক্ষিত হয়।',
                        'In this version, your account is stored only on this device.',
                      ),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 26),
                    SegmentedButton<_AuthMode>(
                      segments: [
                        ButtonSegment(
                          value: _AuthMode.login,
                          label: Text(context.tr('লগইন', 'Sign in')),
                        ),
                        ButtonSegment(
                          value: _AuthMode.register,
                          label: Text(
                            context.tr('নতুন অ্যাকাউন্ট', 'Create account'),
                          ),
                        ),
                      ],
                      selected: {_mode},
                      onSelectionChanged: (value) {
                        setState(() {
                          _mode = value.first;
                          _error = null;
                          _password.clear();
                          _confirmPassword.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    if (isRegister) ...[
                      TextFormField(
                        key: const Key('auth-name'),
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: context.tr('আপনার নাম', 'Your name'),
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) =>
                            value == null || value.trim().length < 2
                            ? context.trRead(
                                'কমপক্ষে ২ অক্ষরের নাম লিখুন।',
                                'Enter at least 2 characters for your name.',
                              )
                            : null,
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      key: const Key('auth-email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: context.tr('ইমেইল', 'Email address'),
                        hintText: 'name@example.com',
                        prefixIcon: const Icon(Icons.mail_outline_rounded),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        final valid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(email);
                        return valid
                            ? null
                            : context.trRead(
                                'একটি সঠিক ইমেইল লিখুন।',
                                'Enter a valid email address.',
                              );
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('auth-password'),
                      controller: _password,
                      obscureText: _obscurePassword,
                      textInputAction: isRegister
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onFieldSubmitted: isRegister
                          ? null
                          : (_) => _submit(state),
                      decoration: InputDecoration(
                        labelText: context.tr('পাসওয়ার্ড', 'Password'),
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: context.tr(
                            'পাসওয়ার্ড দেখান বা লুকান',
                            'Show or hide password',
                          ),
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
                      validator: (value) => (value?.length ?? 0) < 6
                          ? context.trRead(
                              'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।',
                              'Use at least 6 characters for your password.',
                            )
                          : null,
                    ),
                    if (isRegister) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('auth-confirm-password'),
                        controller: _confirmPassword,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(state),
                        decoration: InputDecoration(
                          labelText: context.tr(
                            'পাসওয়ার্ড আবার লিখুন',
                            'Confirm password',
                          ),
                          prefixIcon: const Icon(Icons.verified_user_outlined),
                        ),
                        validator: (value) => value != _password.text
                            ? context.trRead(
                                'দুটি পাসওয়ার্ড মিলছে না।',
                                'The passwords do not match.',
                              )
                            : null,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.roseSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF8C3F49).withValues(
                              alpha: 0.22,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Color(0xFF8C3F49),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Color(0xFF8C3F49),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    GradientButton(
                      key: const Key('auth-submit'),
                      onPressed: state.busy ? null : () => _submit(state),
                      child: state.busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              isRegister
                                  ? context.tr(
                                      'অ্যাকাউন্ট তৈরি করুন',
                                      'Create account',
                                    )
                                  : context.tr('লগইন করুন', 'Sign in'),
                            ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('guest-entry'),
                      onPressed: state.busy
                          ? null
                          : () => _continueAsGuest(state),
                      icon: const Icon(Icons.explore_outlined),
                      label: Text(
                        context.tr('অতিথি হিসেবে দেখুন', 'Continue as guest'),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.mintSoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: Color(0xFF2C6B57),
                            size: 21,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                'এটি ক্লাউড অথেনটিকেশন নয়। পাসওয়ার্ড হ্যাশ করে ডিভাইসের সিকিউর স্টোরেজে রাখা হয়; কোনো অনলাইন অ্যাকাউন্ট তৈরি হয় না।',
                                'This is not cloud authentication. A password hash is kept in device secure storage; no online account is created.',
                              ),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(height: 1.5, color: AppColors.ink),
                            ),
                          ),
                        ],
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
