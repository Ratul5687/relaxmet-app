import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'admin_repository.dart';
import 'admin_shell.dart';
import 'ai_admin_repository.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'booking_repository.dart';
import 'brand.dart';
import 'doctor_portal.dart';
import 'firebase_config.dart';
import 'login_screen.dart';
import 'media_service.dart';
import 'worker_media.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AdminAuthGateway? authGateway;
  AdminRepository? repository;
  BookingRepository? bookingRepository;
  MediaUploader? mediaUploader;
  AiAdminRepository? aiAdminRepository;
  String? configurationError;
  String? initializationError;

  if (!AdminFirebaseConfig.isConfigured) {
    configurationError = 'Firebase web configuration is incomplete. Supply every required --dart-define value; no credential has been embedded in this application.';
  } else {
    try {
      await Firebase.initializeApp(options: AdminFirebaseConfig.webOptions);
      final firestore = FirebaseFirestore.instance;
      firestore.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      authGateway = await FirebaseAdminAuthGateway.create(firestore: firestore);
      repository = FirebaseAdminRepository(firestore);
      bookingRepository = FirebaseBookingRepository(firestore);
      // Content Studio media is stored in the Cloudflare Worker because the
      // Firebase project has no Cloud Storage bucket (Spark plan).
      mediaUploader = WorkerMediaUploader(
        baseUrl: WorkerMediaUploader.defaultBaseUrl,
        idTokenProvider: currentFirebaseIdToken,
      );
      aiAdminRepository = AiWorkerRepository();
    } catch (error) {
      initializationError =
          'Firebase could not be initialized. Verify the public web configuration and network access.\n\n$error';
    }
  }

  runApp(
    AdminApp(
      authGateway: authGateway,
      repository: repository,
      bookingRepository: bookingRepository,
      mediaUploader: mediaUploader,
      aiAdminRepository: aiAdminRepository,
      configurationError: configurationError,
      initializationError: initializationError,
    ),
  );
}

class AdminApp extends StatefulWidget {
  const AdminApp({
    super.key,
    this.authGateway,
    this.repository,
    this.bookingRepository,
    this.mediaUploader,
    this.aiAdminRepository,
    this.mediaPicker,
    this.session,
    this.configurationError,
    this.initializationError,
  });

  final AdminAuthGateway? authGateway;
  final AdminRepository? repository;
  final BookingRepository? bookingRepository;
  final MediaUploader? mediaUploader;
  final AiAdminRepository? aiAdminRepository;
  final MediaPicker? mediaPicker;
  final AdminSession? session;
  final String? configurationError;
  final String? initializationError;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  AdminSession? _session;
  bool _ownsSession = false;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    if (_session == null && widget.authGateway != null) {
      _session = AdminSession(gateway: widget.authGateway!);
      _ownsSession = true;
    }
  }

  @override
  void dispose() {
    if (_ownsSession) _session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'RelaxMet Admin',
      debugShowCheckedModeBanner: false,
      theme: buildAdminTheme(),
      home: _buildHome(),
    );
    final session = _session;
    final repository = widget.repository;
    final bookingRepository = widget.bookingRepository;
    if (session == null || repository == null) return app;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AdminSession>.value(value: session),
        Provider<AdminRepository>.value(value: repository),
        if (bookingRepository != null)
          Provider<BookingRepository>.value(value: bookingRepository),
        Provider<MediaUploader?>.value(value: widget.mediaUploader),
        Provider<AiAdminRepository?>.value(value: widget.aiAdminRepository),
        Provider<MediaPicker>.value(
          value: widget.mediaPicker ?? FilePickerMediaPicker(),
        ),
      ],
      child: app,
    );
  }

  Widget _buildHome() {
    final configurationError = widget.configurationError;
    final initializationError = widget.initializationError;
    if (configurationError != null || initializationError != null) {
      return ConfigurationErrorScreen(
        title: initializationError != null
            ? 'Firebase initialization failed'
            : 'Firebase configuration required',
        message: configurationError ?? initializationError!,
        missingDefines: configurationError == null
            ? const <String>[]
            : AdminFirebaseConfig.missingDefines,
      );
    }
    if (_session == null) {
      return const ConfigurationErrorScreen(
        title: 'Authentication unavailable',
        message: 'No authentication service was supplied to the admin app.',
        missingDefines: <String>[],
      );
    }
    return const _AuthGate();
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    return switch (session.status) {
      SessionStatus.initializing ||
      SessionStatus.checkingAccess => const _LoadingScreen(
        message: 'Verifying authentication and admin access…',
      ),
      SessionStatus.authenticated =>
        session.mustChangePassword
            ? const ForcePasswordChangeScreen()
            : const AdminShell(),
      SessionStatus.doctorPortal => const DoctorPortalScreen(),
      SessionStatus.unauthenticated ||
      SessionStatus.authenticating ||
      SessionStatus.accessDenied => const LoginScreen(),
    };
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const RelaxMetMark(size: 72),
              const SizedBox(height: 18),
              const CircularProgressIndicator(color: AdminColors.cyan),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class ConfigurationErrorScreen extends StatelessWidget {
  const ConfigurationErrorScreen({
    super.key,
    required this.title,
    required this.message,
    required this.missingDefines,
  });

  final String title;
  final String message;
  final List<String> missingDefines;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('configuration-error'),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: RelaxMetMark(size: 72)),
                    const SizedBox(height: 14),
                    const Text(
                      'RelaxMet Admin',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      message,
                      style: const TextStyle(
                        color: AdminColors.muted,
                        height: 1.5,
                      ),
                    ),
                    if (missingDefines.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Missing dart defines:',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      ...missingDefines.map(
                        (name) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            name,
                            key: Key('missing-$name'),
                            style: const TextStyle(
                              color: AdminColors.amber,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
