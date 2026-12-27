import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/l10n.dart';
import 'core/theme.dart';
import 'data/app_state.dart';
import 'data/audio_controller.dart';
import 'data/companion_controller.dart';
import 'data/mood_controller.dart';
import 'data/pharmacy_controller.dart';
import 'data/remote_content_controller.dart';
import 'data/wellness_controller.dart';
import 'screens/auth_screen.dart';
import 'screens/language_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'widgets/app_ui.dart';
import 'widgets/brand.dart';

class RelaxMetApp extends StatefulWidget {
  const RelaxMetApp({
    super.key,
    required this.state,
    this.moods,
    this.audio,
    this.companion,
    this.wellness,
    this.pharmacy,
    this.remote,
  });

  final AppState state;
  final MoodController? moods;
  final AudioController? audio;
  final CompanionController? companion;
  final WellnessController? wellness;
  final PharmacyController? pharmacy;
  final RemoteContentController? remote;

  @override
  State<RelaxMetApp> createState() => _RelaxMetAppState();
}

class _RelaxMetAppState extends State<RelaxMetApp> {
  late final MoodController _moods = widget.moods ?? MoodController.preview();
  late final AudioController _audio = widget.audio ?? AudioController.preview();
  late final CompanionController _companion =
      widget.companion ?? CompanionController.preview();
  late final WellnessController _wellness =
      widget.wellness ?? WellnessController.preview();
  late final PharmacyController _pharmacy =
      widget.pharmacy ?? PharmacyController.preview();
  late final RemoteContentController _remote =
      widget.remote ?? RemoteContentController.disabled();

  @override
  void initState() {
    super.initState();
    _remote.addListener(_syncRemoteContent);
    _syncRemoteContent();
    unawaited(_remote.initialize());
  }

  void _syncRemoteContent() {
    _audio.setRemoteTracks(_remote.content.audio);
    _wellness.setRemoteActivities(_remote.content.wellnessActivities);
    // Only a live remote controller owns the pharmacy catalogue; a disabled
    // controller (offline build or tests) must not wipe injected medicines.
    if (_remote.enabled) _pharmacy.setMedicines(_remote.content.medicines);
  }

  @override
  void dispose() {
    _remote.removeListener(_syncRemoteContent);
    if (widget.remote == null) _remote.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: widget.state),
        ChangeNotifierProvider<MoodController>.value(value: _moods),
        ChangeNotifierProvider<AudioController>.value(value: _audio),
        ChangeNotifierProvider<CompanionController>.value(value: _companion),
        ChangeNotifierProvider<WellnessController>.value(value: _wellness),
        ChangeNotifierProvider<PharmacyController>.value(value: _pharmacy),
        ChangeNotifierProvider<RemoteContentController>.value(value: _remote),
      ],
      child: Consumer<AppState>(
        builder: (context, state, _) => MaterialApp(
          onGenerateTitle: (context) =>
              'RelaxMet',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: Locale(state.language),
          supportedLocales: const [Locale('bn'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) =>
              AppAmbientBackground(child: child ?? const SizedBox.shrink()),
          home: const AppGate(),
        ),
      ),
    );
  }
}

class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.isLoading) return const SplashScreen();
    if (!state.languageSelected) return const LanguageScreen();
    if (!state.onboardingComplete) return const OnboardingScreen();
    if (!state.isAuthenticated) return const AuthScreen();
    return const MainShell();
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.midnight,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/splash_night.jpg', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x33051020),
                  Color(0x11051020),
                  Color(0xAA051020),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  const BrandMark(onDark: true, size: 96),
                  const SizedBox(height: 22),
                  Text(
                    'RelaxMet',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      color: Colors.white,
                      fontSize: 36,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Relax • Heal • Grow • Live Better',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.cyan,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'শান্ত থাকুন। নিজেকে জানুন।',
                      'Stay calm. Know yourself.',
                    ),
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const Spacer(flex: 3),
                  const SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      color: AppColors.cyan,
                      strokeWidth: 2.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
