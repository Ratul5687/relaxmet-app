import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';
import 'auth_screen.dart';

/// Public entry point of the Doctor app: the value proposition, then the two
/// real actions a doctor can take (sign in or start a registration).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.initialMode = AuthMode.signIn});

  final AuthMode initialMode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DoctorPalette.navy,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const DoctorLogoMark(size: 26),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'RelaxMet',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: DoctorPalette.mint.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'DOCTOR',
                            style: TextStyle(
                              color: DoctorPalette.mint,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'ডাক্তার পোর্টাল',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const Text(
                      'রোগীর সাথে\nসংযুক্ত থাকুন, সবসময়।',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1.22,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'অ্যাপয়েন্টমেন্ট, কনসালটেশন, প্রেসক্রিপশন আর আয় — '
                      'সবকিছু এক জায়গায়, যাচাইকৃত ডাক্তারদের জন্য।',
                      style: TextStyle(
                        color: Color(0xFFC6D8E6),
                        fontSize: 13.5,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: const [
                        _WelcomePoint(
                          icon: Icons.verified_user_outlined,
                          label: 'BMDC যাচাই',
                        ),
                        SizedBox(width: 8),
                        _WelcomePoint(
                          icon: Icons.event_available_outlined,
                          label: 'লাইভ সূচি',
                        ),
                        SizedBox(width: 8),
                        _WelcomePoint(
                          icon: Icons.lock_outline,
                          label: 'নিরাপদ',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: const BoxDecoration(
                color: DoctorPalette.cream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrimaryButton(
                    label: 'লগইন করুন',
                    icon: Icons.login_rounded,
                    onPressed: () => _open(context, AuthMode.signIn),
                  ),
                  const SizedBox(height: 10),
                  SoftButton(
                    label: 'নতুন অ্যাকাউন্ট খুলুন',
                    icon: Icons.person_add_alt_1_outlined,
                    onPressed: () => _open(context, AuthMode.register),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'শুধুমাত্র BMDC নিবন্ধিত ডাক্তারদের জন্য। '
                    'প্রতিটি আবেদন অ্যাডমিন যাচাইয়ের পর অনুমোদিত হয়।',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: DoctorPalette.muted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, AuthMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AuthScreen(initialMode: mode, showPortalIntro: false),
      ),
    );
  }
}

class _WelcomePoint extends StatelessWidget {
  const _WelcomePoint({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: DoctorPalette.mint),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
