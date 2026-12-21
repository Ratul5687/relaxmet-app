import 'package:firebase_core/firebase_core.dart';

abstract final class AdminFirebaseConfig {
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

  static const _requiredValues = <String, String>{
    'FIREBASE_API_KEY': apiKey,
    'FIREBASE_APP_ID': appId,
    'FIREBASE_MESSAGING_SENDER_ID': messagingSenderId,
    'FIREBASE_PROJECT_ID': projectId,
    'FIREBASE_AUTH_DOMAIN': authDomain,
    'FIREBASE_STORAGE_BUCKET': storageBucket,
  };

  static bool get isConfigured => missingDefines.isEmpty;

  static List<String> get missingDefines => _requiredValues.entries
      .where((entry) => entry.value.trim().isEmpty)
      .map((entry) => entry.key)
      .toList(growable: false);

  static FirebaseOptions get webOptions => FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    authDomain: authDomain,
    storageBucket: storageBucket,
  );
}
