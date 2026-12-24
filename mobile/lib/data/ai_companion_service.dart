import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_config.dart';

enum AiFailureKind {
  notConfigured,
  setupRequired,
  unauthenticated,
  disabled,
  maintenance,
  rateLimited,
  timedOut,
  unavailable,
  invalidRequest,
  unknown,
}

class AiCompanionFailure implements Exception {
  const AiCompanionFailure(this.kind, this.detail);

  final AiFailureKind kind;
  final String detail;

  @override
  String toString() => 'AiCompanionFailure(${kind.name}): $detail';
}

@immutable
class AiCompanionReply {
  const AiCompanionReply({
    required this.reply,
    required this.conversationId,
    this.audioTrackId,
  });

  final String reply;
  final String conversationId;

  /// Id of a published, free RelaxMet audio track chosen by the backend from
  /// the live catalog. Null means the companion did not recommend audio.
  final String? audioTrackId;
}

@immutable
class AiAvailability {
  const AiAvailability({
    required this.configured,
    required this.enabled,
    required this.textChatEnabled,
    required this.voiceCallEnabled,
    required this.audioRecommendationsEnabled,
    required this.maintenanceMode,
    required this.maxVoiceDurationSeconds,
    required this.model,
    required this.reason,
  });

  final bool configured;
  final bool enabled;
  final bool textChatEnabled;
  final bool voiceCallEnabled;
  final bool audioRecommendationsEnabled;
  final bool maintenanceMode;
  final int maxVoiceDurationSeconds;
  final String model;
  final String reason;

  bool get textAvailable =>
      configured && enabled && textChatEnabled && !maintenanceMode;
  bool get voiceAvailable =>
      configured && enabled && voiceCallEnabled && !maintenanceMode;

  factory AiAvailability.fromMap(Map<String, dynamic> map) => AiAvailability(
    configured: map['configured'] == true,
    enabled: map['enabled'] != false,
    textChatEnabled: map['textChatEnabled'] != false,
    voiceCallEnabled: map['voiceCallEnabled'] != false,
    audioRecommendationsEnabled: map['audioRecommendationsEnabled'] != false,
    maintenanceMode: map['maintenanceMode'] == true,
    maxVoiceDurationSeconds: (map['maxVoiceDurationSeconds'] as num? ?? 300)
        .toInt(),
    model: map['model'] as String? ?? '',
    reason: map['reason'] as String? ?? '',
  );
}

@immutable
class AiConversationSummary {
  const AiConversationSummary({
    required this.id,
    required this.title,
    required this.lastMessageAt,
  });

  final String id;
  final String title;
  final DateTime? lastMessageAt;
}

@immutable
class AiStoredMessage {
  const AiStoredMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.createdAt,
    this.audioTrackId,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime createdAt;
  final String? audioTrackId;
}

@immutable
class AiVoiceSession {
  const AiVoiceSession({
    required this.callId,
    required this.maxDurationSeconds,
  });

  final String callId;
  final int maxDurationSeconds;
}

abstract interface class AiCompanionGateway {
  Future<AiAvailability> getAvailability();

  Future<AiCompanionReply> send({
    required String message,
    String? conversationId,
    String mode,
  });

  Future<List<AiConversationSummary>> listConversations();

  Future<List<AiStoredMessage>> loadConversation(String conversationId);

  Future<void> deleteConversation(String conversationId);

  Future<AiVoiceSession> startVoiceCall();

  Future<void> finishVoiceCall(String callId);
}

/// Client for the RELAXMET AI Companion Worker. Gemini credentials live only in
/// the Worker secret store; this class sends the Firebase ID token and handles
/// the safe, limited result the Worker returns.
class AiCompanionService implements AiCompanionGateway {
  AiCompanionService._(this._auth, this._firestore);

  static AiCompanionService? _instance;

  static const _profileScopeKey = 'ai_profile_scope_v1';

  /// Public URL of the free Cloudflare Worker that serves the AI companion.
  static const workerBaseUrl = String.fromEnvironment(
    'AI_WORKER_URL',
    defaultValue: 'https://relaxmet-ai.sarowar-aipro71.workers.dev',
  );

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// One device can hold several local RelaxMet profiles while Firebase keeps a
  /// single anonymous identity. When the local profile changes, the old identity
  /// is replaced so the new profile cannot read the previous profile's private
  /// AI history. Returns true when the identity was replaced.
  static Future<bool> resetProfileScope(String scope) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString(_profileScopeKey);
      if (stored == scope) return false;
      await preferences.setString(_profileScopeKey, scope);
      if (stored == null) return false;
      final service = await instance();
      await service._auth.signOut();
      await service._auth.signInAnonymously();
      return true;
    } catch (_) {
      // Isolation failure must never block the companion or leak data.
      return false;
    }
  }

  static Future<AiCompanionService> instance() async {
    final cached = _instance;
    if (cached != null) return cached;

    if (!FirebaseConfig.isConfigured) {
      throw const AiCompanionFailure(
        AiFailureKind.notConfigured,
        'Firebase is not configured for this build.',
      );
    }
    final options = FirebaseConfig.options!;
    final app = Firebase.apps.any((item) => item.name == defaultFirebaseAppName)
        ? Firebase.app()
        : await Firebase.initializeApp(options: options);
    final service = AiCompanionService._(
      FirebaseAuth.instanceFor(app: app),
      FirebaseFirestore.instanceFor(app: app),
    );
    _instance = service;
    return service;
  }

  Future<void> _ensureUser() async {
    if (_auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'operation-not-allowed' ||
          error.code == 'admin-restricted-operation') {
        throw const AiCompanionFailure(
          AiFailureKind.unauthenticated,
          'Anonymous sign-in is disabled for this project.',
        );
      }
      throw AiCompanionFailure(AiFailureKind.unauthenticated, error.code);
    }
  }

  Future<Map<String, dynamic>> _post(
    String path, [
    Map<String, dynamic>? data,
  ]) async {
    final user = _auth.currentUser;
    final String? token = user == null ? null : await user.getIdToken();
    http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$workerBaseUrl$path'),
            headers: <String, String>{
              'content-type': 'application/json',
              if (token != null && token.isNotEmpty)
                'authorization': 'Bearer $token',
            },
            body: jsonEncode(data ?? const <String, dynamic>{}),
          )
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const AiCompanionFailure(
        AiFailureKind.unavailable,
        'The AI companion could not be reached. Check the connection.',
      );
    }

    Object? decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
    }
    final body = decoded is Map
        ? decoded.map((key, value) => MapEntry(key.toString(), value))
        : const <String, dynamic>{};
    if (response.statusCode >= 400) {
      throw _mapError(response.statusCode, body);
    }
    return body;
  }

  @override
  Future<AiAvailability> getAvailability() async {
    await _ensureUser();
    final data = await _post('/v1/ai/status');
    return AiAvailability.fromMap(data);
  }

  @override
  Future<AiCompanionReply> send({
    required String message,
    String? conversationId,
    String mode = 'text',
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const AiCompanionFailure(
        AiFailureKind.invalidRequest,
        'Message is empty.',
      );
    }
    await _ensureUser();
    final data = await _post('/v1/ai/chat', <String, dynamic>{
      'message': trimmed,
      'mode': mode,
      if (conversationId != null && conversationId.isNotEmpty)
        'conversationId': conversationId,
    });
    final reply = data['reply'];
    final id = data['conversationId'];
    if (reply is! String || reply.trim().isEmpty) {
      throw const AiCompanionFailure(
        AiFailureKind.unknown,
        'The server returned an empty reply.',
      );
    }
    final audio = data['audio'];
    final audioId = audio is Map ? audio['id'] : null;
    return AiCompanionReply(
      reply: reply.trim(),
      conversationId: id is String ? id : (conversationId ?? ''),
      audioTrackId: audioId is String && audioId.isNotEmpty ? audioId : null,
    );
  }

  @override
  Future<List<AiConversationSummary>> listConversations() async {
    await _ensureUser();
    try {
      final snapshot = await _firestore
          .collection('aiConversations')
          .where('userId', isEqualTo: _auth.currentUser!.uid)
          .orderBy('lastMessageAt', descending: true)
          .limit(30)
          .get();
      return snapshot.docs
          .map((document) {
            final data = document.data();
            return AiConversationSummary(
              id: document.id,
              title: data['title'] as String? ?? 'Conversation',
              lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
            );
          })
          .toList(growable: false);
    } on FirebaseException catch (error) {
      throw AiCompanionFailure(AiFailureKind.unavailable, error.code);
    }
  }

  @override
  Future<List<AiStoredMessage>> loadConversation(String conversationId) async {
    await _ensureUser();
    try {
      final snapshot = await _firestore
          .collection('aiConversations')
          .doc(conversationId)
          .collection('messages')
          .orderBy('createdAt')
          .limit(100)
          .get();
      return snapshot.docs
          .map((document) {
            final data = document.data();
            return AiStoredMessage(
              id: document.id,
              isUser: data['role'] == 'user',
              text: data['content'] as String? ?? '',
              createdAt:
                  (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
              audioTrackId:
                  data['audioId'] is String &&
                      (data['audioId'] as String).isNotEmpty
                  ? data['audioId'] as String
                  : null,
            );
          })
          .where((message) => message.text.isNotEmpty)
          .toList(growable: false);
    } on FirebaseException catch (error) {
      throw AiCompanionFailure(AiFailureKind.unavailable, error.code);
    }
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    await _ensureUser();
    try {
      final reference = _firestore
          .collection('aiConversations')
          .doc(conversationId);
      final messages = await reference.collection('messages').get();
      for (var start = 0; start < messages.docs.length; start += 400) {
        final batch = _firestore.batch();
        final end = start + 400 < messages.docs.length
            ? start + 400
            : messages.docs.length;
        for (final message in messages.docs.sublist(start, end)) {
          batch.delete(message.reference);
        }
        await batch.commit();
      }
      await reference.delete();
    } on FirebaseException catch (error) {
      throw AiCompanionFailure(AiFailureKind.unavailable, error.code);
    }
  }

  @override
  Future<AiVoiceSession> startVoiceCall() async {
    await _ensureUser();
    final data = await _post('/v1/ai/voice/start');
    final callId = data['callId'] as String? ?? '';
    if (callId.isEmpty) {
      throw const AiCompanionFailure(
        AiFailureKind.unknown,
        'The server returned an invalid voice session.',
      );
    }
    return AiVoiceSession(
      callId: callId,
      maxDurationSeconds: (data['maxVoiceDurationSeconds'] as num? ?? 300)
          .toInt(),
    );
  }

  @override
  Future<void> finishVoiceCall(String callId) async {
    if (callId.isEmpty) return;
    await _ensureUser();
    await _post('/v1/ai/voice/finish', <String, dynamic>{'callId': callId});
  }

  AiCompanionFailure _mapError(int status, Map<String, dynamic> body) {
    final error = body['error'];
    final detail = error is Map ? error : const <String, dynamic>{};
    final kind = detail['kind'] as String? ?? '';
    final message = detail['message'] as String? ?? '';
    switch (kind) {
      case 'setupRequired':
        return const AiCompanionFailure(
          AiFailureKind.setupRequired,
          'The AI key is not configured on the server yet.',
        );
      case 'disabled':
        return AiCompanionFailure(AiFailureKind.disabled, message);
      case 'maintenance':
        return AiCompanionFailure(AiFailureKind.maintenance, message);
      case 'rateLimited':
        return AiCompanionFailure(AiFailureKind.rateLimited, message);
      case 'timedOut':
        return AiCompanionFailure(AiFailureKind.timedOut, message);
      case 'unauthenticated':
        return const AiCompanionFailure(
          AiFailureKind.unauthenticated,
          'Please sign in again to use the companion.',
        );
      case 'invalidRequest':
        return AiCompanionFailure(AiFailureKind.invalidRequest, message);
      case 'notFound':
        return AiCompanionFailure(
          AiFailureKind.invalidRequest,
          message.isEmpty ? 'Conversation not found.' : message,
        );
      case 'unavailable':
        return AiCompanionFailure(AiFailureKind.unavailable, message);
    }
    if (status == 401) {
      return const AiCompanionFailure(
        AiFailureKind.unauthenticated,
        'Please sign in again to use the companion.',
      );
    }
    if (status == 429) {
      return AiCompanionFailure(
        AiFailureKind.rateLimited,
        message.isEmpty ? 'Please wait a moment before asking again.' : message,
      );
    }
    if (status == 504) {
      return AiCompanionFailure(
        AiFailureKind.timedOut,
        message.isEmpty ? 'The companion took too long to answer.' : message,
      );
    }
    if (status >= 500) {
      return AiCompanionFailure(
        AiFailureKind.unavailable,
        message.isEmpty ? 'The companion is temporarily unavailable.' : message,
      );
    }
    return AiCompanionFailure(AiFailureKind.unknown, message);
  }
}
