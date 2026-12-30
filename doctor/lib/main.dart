import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_config.dart';
import 'screens/gate.dart';
import 'services/push_service.dart';
import 'theme.dart';
import 'widgets/doctor_logo.dart';
import 'widgets/section_card.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? configurationError;

  final options = FirebaseConfig.options;
  if (options == null) {
    configurationError =
        'এই বিল্ডে Firebase কনফিগারেশন নেই (API key / app id)। '
        'লগইন, রেজিস্ট্রেশন ও যাচাই কাজ করবে না।';
  } else {
    try {
      await Firebase.initializeApp(options: options);
      FirebaseMessaging.onBackgroundMessage(doctorBackgroundHandler);
      await PushService.initialize();
    } catch (error) {
      configurationError = 'Firebase শুরু করা যায়নি: $error';
    }
  }

  runApp(DoctorApp(configurationError: configurationError));
}

class DoctorApp extends StatelessWidget {
  const DoctorApp({super.key, this.configurationError});

  final String? configurationError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RelaxMet Doctor',
      debugShowCheckedModeBanner: false,
      navigatorKey: AppHandles.navigatorKey,
      scaffoldMessengerKey: AppHandles.messengerKey,
      theme: buildDoctorTheme(),
      locale: const Locale('bn'),
      supportedLocales: const [Locale('bn'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: configurationError == null
          ? const AuthGate()
          : ConfigurationScreen(message: configurationError!),
    );
  }
}

/// Shown instead of the app when the Firebase client values were not injected
/// at build time. It never pretends the app is working.
class ConfigurationScreen extends StatelessWidget {
  const ConfigurationScreen({super.key, required this.message});

  final String message;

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
                  const DoctorLogoStacked(width: 220),
                  const SizedBox(height: 22),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'কনফিগারেশন প্রয়োজন',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: DoctorPalette.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        InlineMessage(message: message),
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
