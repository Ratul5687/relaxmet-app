import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';

enum AuthMode { signIn, register }

/// Email + password authentication against the shared RelaxMet Firebase project.
///
/// Registration here only creates the Firebase Auth account; the profile and the
/// BMDC evidence are collected by the wizard that follows, and the admin panel
/// still has to approve the doctor.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    this.initialMode = AuthMode.signIn,
    this.showPortalIntro = true,
  });

  final AuthMode initialMode;
  final bool showPortalIntro;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _auth = DoctorAuth();

  late AuthMode _mode = widget.initialMode;
  bool _busy = false;
  bool _obscure = true;
  bool _remember = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    final saved = await RememberStore.readEmail();
    if (!mounted || saved == null || saved.isEmpty) return;
    setState(() => _email.text = saved);
  }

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
      await RememberStore.saveEmail(_remember ? _email.text.trim() : '');
    } catch (error) {
      if (!mounted) return;
      // An existing account must never dead-end on "already exists": sign the
      // doctor in with the password they just typed, or switch to the sign-in
      // form with the address already filled in.
      if (_mode == AuthMode.register && isEmailAlreadyInUse(error)) {
        try {
          await _auth.signIn(email: _email.text, password: _password.text);
          await RememberStore.saveEmail(_email.text.trim());
          return;
        } catch (_) {
          if (!mounted) return;
          setState(() {
            _busy = false;
            _mode = AuthMode.signIn;
            _error =
                'এই ইমেইলে আগেই অ্যাকাউন্ট তৈরি হয়েছে। এখন সঠিক পাসওয়ার্ড দিয়ে '
                'লগইন করুন। পাসওয়ার্ড মনে না থাকলে "পাসওয়ার্ড ভুলে গেছেন?" চাপুন।';
          });
          return;
        }
      }
      setState(() {
        _busy = false;
        _error = authErrorMessage(error);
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
      showAppSnack(context, 'পাসওয়ার্ড রিসেট লিংক ইমেইলে পাঠানো হয়েছে।');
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

  String? _validateConfirm(String? value) {
    if (value != _password.text) return 'দুইটি পাসওয়ার্ড মিলছে না';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isRegister = _mode == AuthMode.register;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageBody(
            maxWidth: 480,
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (Navigator.of(context).canPop())
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                          ),
                        ),
                      const Spacer(),
                      const DoctorWordmark(fontSize: 15),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Center(child: DoctorLogoMark(size: 58)),
                  const SizedBox(height: 18),
                  Text(
                    isRegister ? 'অ্যাকাউন্ট তৈরি করুন' : 'স্বাগতম ফিরে',
                    style: DoctorText.display.copyWith(fontSize: 23),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isRegister
                        ? 'ইমেইল ও পাসওয়ার্ড দিয়ে শুরু করুন — এরপর পেশাগত তথ্য ও '
                              'BMDC সনদ দিয়ে আবেদন সম্পন্ন হবে।'
                        : 'আপনার যাচাইকৃত ডাক্তার অ্যাকাউন্টে লগইন করুন।',
                    style: DoctorText.caption.copyWith(fontSize: 12.5),
                  ),
                  const SizedBox(height: 20),
                  _ModeToggle(
                    mode: _mode,
                    onChanged: _busy
                        ? null
                        : (mode) => setState(() {
                            _mode = mode;
                            _error = null;
                            _formKey.currentState?.reset();
                          }),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'ইমেইল ঠিকানা',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    validator: _validateEmail,
                    decoration: const InputDecoration(
                      hintText: 'doctor@example.com',
                      prefixIcon: Icon(Icons.mail_outline, size: 19),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'পাসওয়ার্ড',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    textInputAction: isRegister
                        ? TextInputAction.next
                        : TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    validator: _validatePassword,
                    onFieldSubmitted: (_) {
                      if (!isRegister) _submit();
                    },
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      prefixIcon: const Icon(Icons.lock_outline, size: 19),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  if (isRegister) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'পাসওয়ার্ড নিশ্চিত করুন',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: DoctorPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _confirm,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      validator: _validateConfirm,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        hintText: '••••••••',
                        prefixIcon: Icon(Icons.lock_reset_outlined, size: 19),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _remember,
                          activeColor: DoctorPalette.teal,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          onChanged: (value) =>
                              setState(() => _remember = value ?? true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'আমাকে মনে রাখুন',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: DoctorPalette.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'পাসওয়ার্ড ভুলে গেছেন?',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    InlineError(message: _error!),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: isRegister ? 'অ্যাকাউন্ট তৈরি করুন' : 'লগইন করুন',
                    loading: _busy,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          isRegister ? 'আগেই অ্যাকাউন্ট আছে?' : 'নতুন ডাক্তার?',
                          style: DoctorText.caption,
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SoftButton(
                    label: isRegister ? 'লগইনে ফিরে যান' : 'রেজিস্ট্রেশন শুরু করুন',
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _mode = isRegister
                                ? AuthMode.signIn
                                : AuthMode.register;
                            _error = null;
                          }),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: DoctorPalette.muted,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'আপনার তথ্য শুধুমাত্র RelaxMet যাচাই দল দেখতে পান। '
                          'কোনো ডাক্তার স্বয়ংক্রিয়ভাবে যাচাই হয় না।',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: DoctorPalette.muted,
                            height: 1.5,
                          ),
                        ),
                      ),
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
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final AuthMode mode;
  final ValueChanged<AuthMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF1EF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          _segment('লগইন', AuthMode.signIn),
          _segment('রেজিস্টার', AuthMode.register),
        ],
      ),
    );
  }

  Widget _segment(String label, AuthMode value) {
    final selected = mode == value;
    return Expanded(
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x0F0B2545),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? DoctorPalette.navy : DoctorPalette.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class InlineError extends StatelessWidget {
  const InlineError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: DoctorPalette.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DoctorPalette.danger.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            size: 16,
            color: DoctorPalette.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: DoctorPalette.danger,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
