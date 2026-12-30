import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/section_card.dart';

/// Shown when the signed-in session cannot read the doctor record, which in
/// practice means the backend or the security rules need attention.
class ErrorScreen extends StatelessWidget {
  const ErrorScreen({super.key, required this.message});

  final String message;

  Future<void> _signOut() => DoctorAuth().signOut();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'তথ্য লোড করা যায়নি',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: DoctorPalette.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        InlineMessage(message: message),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _signOut,
                          child: const Text('লগআউট করে আবার চেষ্টা করুন'),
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
    );
  }
}
