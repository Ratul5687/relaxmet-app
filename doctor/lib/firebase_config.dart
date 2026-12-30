import 'package:firebase_core/firebase_core.dart';

/// Firebase client configuration for the RelaxMet Doctor app.
///
/// The Doctor app reuses the existing `monerbondhu-wellness` project so both
/// apps share one backend, one set of security rules and one admin directory.
/// Values are injected at build time; no service file is committed.
///
/// The `com.relaxmet.doctor` Android app is not registered in the Firebase
/// console yet, so the build falls back to the shared RelaxMet app id. That is
/// enough for email/password auth and Firestore, but registering the package
/// is still required before doctor-specific FCM or Analytics can work.
abstract final class FirebaseConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'monerbondhu-wellness',
  );
  static const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  static FirebaseOptions? get options {
    if (!isConfigured) return null;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      authDomain: authDomain.isEmpty ? null : authDomain,
      storageBucket: storageBucket.isEmpty ? null : storageBucket,
    );
  }
}
