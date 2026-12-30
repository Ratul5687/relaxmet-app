import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'doctor_repository.dart';

/// Global handles used outside the widget tree (notification taps, foreground
/// banners).
abstract final class AppHandles {
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();
}

/// Firebase Cloud Messaging integration for the Doctor app.
///
/// The token is written to `doctorDevices/{uid}`; the Cloudflare Worker reads it
/// and sends a real Android notification through the FCM HTTP v1 API whenever a
/// patient booking needs the doctor's attention.
abstract final class PushService {
  static final _tapController = StreamController<String>.broadcast();
  static String? _pendingToken;
  static String? _lastToken;
  static bool _initialised = false;

  /// Appointment ids from notification taps (cold start and resumed app).
  static Stream<String> get appointmentTaps => _tapController.stream;

  static Future<void> initialize() async {
    if (_initialised || kIsWeb) return;
    _initialised = true;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      messaging.onTokenRefresh.listen((token) {
        _pendingToken = token;
      });

      FirebaseMessaging.onMessage.listen((message) {
        final appointmentId = message.data['appointmentId'];
        final title = message.notification?.title ?? 'নতুন অ্যাপয়েন্টমেন্ট';
        final body = message.notification?.body ?? '';
        AppHandles.messengerKey.currentState?.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (body.isNotEmpty)
                  Text(body, style: const TextStyle(fontSize: 12)),
              ],
            ),
            action: appointmentId == null
                ? null
                : SnackBarAction(
                    label: 'দেখুন',
                    onPressed: () => _tapController.add(appointmentId),
                  ),
          ),
        );
      });

      FirebaseMessaging.onMessageOpenedApp.listen(_handleOpen);
      final initial = await messaging.getInitialMessage();
      if (initial != null) _handleOpen(initial);
    } catch (error) {
      // A device without Play services must still be able to use the app.
      debugPrint('Push initialisation skipped: $error');
    }
  }

  static void _handleOpen(RemoteMessage message) {
    final appointmentId = message.data['appointmentId'];
    if (appointmentId is String && appointmentId.isNotEmpty) {
      _tapController.add(appointmentId);
    }
  }

  /// Requests the current token and stores it for [userId].
  static Future<void> syncToken({
    required String userId,
    required DoctorRepository repository,
  }) async {
    if (kIsWeb) return;
    try {
      final token =
          _pendingToken ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      _pendingToken = null;
      if (token == _lastToken) return;
      _lastToken = token;
      await repository.registerDeviceToken(
        userId: userId,
        token: token,
        platform: defaultTargetPlatform.name,
      );
    } catch (error) {
      debugPrint('Push token registration failed: $error');
    }
  }

  static Future<void> removeToken(String userId, DoctorRepository repository) async {
    final token = _lastToken;
    if (token == null) return;
    _lastToken = null;
    try {
      await repository.unregisterDeviceToken(userId: userId, token: token);
    } catch (_) {
      // Signing out must never fail because of a token cleanup.
    }
  }
}

/// Background handler required by firebase_messaging. Android renders the
/// notification from the payload, so nothing else is needed here.
@pragma('vm:entry-point')
Future<void> doctorBackgroundHandler(RemoteMessage message) async {}
