import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/doctor_logo.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.message = 'প্রস্তুত করা হচ্ছে…'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const DoctorLogoPlaceholder(size: 104, showCaption: true),
            const SizedBox(height: 22),
            const DoctorWordmark(fontSize: 24, align: TextAlign.center),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: DoctorPalette.muted),
            ),
            const SizedBox(height: 26),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: DoctorPalette.teal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
