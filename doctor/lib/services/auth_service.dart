import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the last email address used on this device so a returning doctor
/// does not have to retype it. The password is never stored.
abstract final class RememberStore {
  static const _key = 'relaxmet_doctor_last_email';

  static Future<String?> readEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (email.isEmpty) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, email);
      }
    } catch (_) {
      // A preferences failure must never block signing in.
    }
  }
}

/// Thin wrapper around Firebase Auth so screens stay free of plugin details.
class DoctorAuth {
  DoctorAuth({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final name = displayName.trim();
    if (name.isNotEmpty) {
      await result.user?.updateDisplayName(name);
    }
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() => _auth.signOut();
}

/// True when a registration attempt hit an account that already exists, which
/// means the doctor should sign in instead of creating a second account.
bool isEmailAlreadyInUse(Object error) =>
    error is FirebaseAuthException && error.code == 'email-already-in-use';

/// Bangla-first messages for the failures a doctor can actually hit.
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'ইমেইল ঠিকানাটি সঠিক নয়।';
      case 'user-disabled':
        return 'এই অ্যাকাউন্টটি বন্ধ করা হয়েছে। সহায়তার জন্য যোগাযোগ করুন।';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'ইমেইল বা পাসওয়ার্ড সঠিক নয়।';
      case 'email-already-in-use':
        return 'এই ইমেইলে ইতিমধ্যে একটি অ্যাকাউন্ট আছে। লগইন করুন।';
      case 'weak-password':
        return 'পাসওয়ার্ড অন্তত ৬ অক্ষরের হতে হবে।';
      case 'too-many-requests':
        return 'অনেকবার চেষ্টা করা হয়েছে। কিছুক্ষণ পর আবার চেষ্টা করুন।';
      case 'network-request-failed':
        return 'ইন্টারনেট সংযোগ পাওয়া যায়নি। সংযোগ পরীক্ষা করুন।';
      default:
        return 'লগইন সম্পন্ন হয়নি (${error.code})। আবার চেষ্টা করুন।';
    }
  }
  return 'কিছু একটা ভুল হয়েছে। আবার চেষ্টা করুন।';
}

/// Message for Firestore failures, including the two cases that mean the
/// backend is not ready rather than the doctor doing something wrong.
String dataErrorMessage(Object error) {
  final text = error.toString();
  if (text.contains('permission-denied')) {
    return 'এই তথ্য সংরক্ষণ বা পড়ার অনুমতি নেই। অ্যাডমিনের সাথে যোগাযোগ করুন।';
  }
  if (text.contains('unavailable') || text.contains('network')) {
    return 'সার্ভারে সংযোগ করা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।';
  }
  if (text.contains('failed-precondition')) {
    return 'সার্ভারে প্রয়োজনীয় ইনডেক্স নেই। অ্যাডমিনকে রিপোর্ট করুন।';
  }
  return 'তথ্য সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।';
}
