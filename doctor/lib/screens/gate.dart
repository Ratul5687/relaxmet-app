import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import 'auth_screen.dart';
import 'error_screen.dart';
import 'home_shell.dart';
import 'registration_screen.dart';
import 'splash_screen.dart';
import 'status_screen.dart';

/// Decides which screen the doctor sees from the auth session and the state of
/// their own `professionals` document.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final DoctorAuth _auth = DoctorAuth();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorScreen(
            message: dataErrorMessage(snapshot.error ?? 'unknown'),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen(message: 'সেশন যাচাই করা হচ্ছে…');
        }
        final user = snapshot.data;
        if (user == null) return const AuthScreen();
        return DoctorProfileGate(userId: user.uid);
      },
    );
  }
}

class DoctorProfileGate extends StatefulWidget {
  const DoctorProfileGate({super.key, required this.userId});

  final String userId;

  @override
  State<DoctorProfileGate> createState() => _DoctorProfileGateState();
}

class _DoctorProfileGateState extends State<DoctorProfileGate> {
  final DoctorRepository _repository = DoctorRepository();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DoctorProfile?>(
      stream: _repository.watchProfile(widget.userId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorScreen(
            message: dataErrorMessage(snapshot.error ?? 'unknown'),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen(message: 'প্রোফাইল লোড হচ্ছে…');
        }
        final profile = snapshot.data;
        if (profile == null) {
          return RegistrationScreen(
            userId: widget.userId,
            repository: _repository,
          );
        }
        if (profile.isVerified) {
          return HomeShell(profile: profile, repository: _repository);
        }
        return StatusScreen(profile: profile, repository: _repository);
      },
    );
  }
}
