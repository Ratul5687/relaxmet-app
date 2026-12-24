import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

@immutable
class AiCompanionConfig {
  const AiCompanionConfig({
    required this.enabled,
    required this.textChatEnabled,
    required this.voiceCallEnabled,
    required this.model,
    required this.dailyRequestLimit,
    required this.monthlyRequestLimit,
    required this.perMinuteRequestLimit,
    required this.maxVoiceDurationSeconds,
    required this.audioRecommendationsEnabled,
    required this.maintenanceMode,
    required this.monthlyBudgetUsd,
  });

  final bool enabled;
  final bool textChatEnabled;
  final bool voiceCallEnabled;
  final String model;
  final int dailyRequestLimit;
  final int monthlyRequestLimit;
  final int perMinuteRequestLimit;
  final int maxVoiceDurationSeconds;
  final bool audioRecommendationsEnabled;
  final bool maintenanceMode;
  final double monthlyBudgetUsd;

  factory AiCompanionConfig.fromMap(Map<String, dynamic> map) {
    int integer(String key, int fallback) {
      final value = map[key];
      return value is num ? value.toInt() : fallback;
    }

    return AiCompanionConfig(
      enabled: map['enabled'] != false,
      textChatEnabled: map['textChatEnabled'] != false,
      voiceCallEnabled: map['voiceCallEnabled'] != false,
      model: map['model'] as String? ?? 'gemini-3.5-flash-lite',
      dailyRequestLimit: integer('dailyRequestLimit', 20),
      monthlyRequestLimit: integer('monthlyRequestLimit', 200),
      perMinuteRequestLimit: integer('perMinuteRequestLimit', 5),
      maxVoiceDurationSeconds: integer('maxVoiceDurationSeconds', 300),
      audioRecommendationsEnabled: map['audioRecommendationsEnabled'] != false,
      maintenanceMode: map['maintenanceMode'] == true,
      monthlyBudgetUsd: (map['monthlyBudgetUsd'] as num? ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'enabled': enabled,
    'textChatEnabled': textChatEnabled,
    'voiceCallEnabled': voiceCallEnabled,
    'model': model,
    'dailyRequestLimit': dailyRequestLimit,
    'monthlyRequestLimit': monthlyRequestLimit,
    'perMinuteRequestLimit': perMinuteRequestLimit,
    'maxVoiceDurationSeconds': maxVoiceDurationSeconds,
    'audioRecommendationsEnabled': audioRecommendationsEnabled,
    'maintenanceMode': maintenanceMode,
    'monthlyBudgetUsd': monthlyBudgetUsd,
  };

  AiCompanionConfig copyWith({
    bool? enabled,
    bool? textChatEnabled,
    bool? voiceCallEnabled,
    String? model,
    int? dailyRequestLimit,
    int? monthlyRequestLimit,
    int? perMinuteRequestLimit,
    int? maxVoiceDurationSeconds,
    bool? audioRecommendationsEnabled,
    bool? maintenanceMode,
    double? monthlyBudgetUsd,
  }) {
    return AiCompanionConfig(
      enabled: enabled ?? this.enabled,
      textChatEnabled: textChatEnabled ?? this.textChatEnabled,
      voiceCallEnabled: voiceCallEnabled ?? this.voiceCallEnabled,
      model: model ?? this.model,
      dailyRequestLimit: dailyRequestLimit ?? this.dailyRequestLimit,
      monthlyRequestLimit: monthlyRequestLimit ?? this.monthlyRequestLimit,
      perMinuteRequestLimit:
          perMinuteRequestLimit ?? this.perMinuteRequestLimit,
      maxVoiceDurationSeconds:
          maxVoiceDurationSeconds ?? this.maxVoiceDurationSeconds,
      audioRecommendationsEnabled:
          audioRecommendationsEnabled ?? this.audioRecommendationsEnabled,
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      monthlyBudgetUsd: monthlyBudgetUsd ?? this.monthlyBudgetUsd,
    );
  }
}

@immutable
class AiRecentError {
  const AiRecentError({
    required this.code,
    required this.message,
    required this.model,
    required this.mode,
    required this.createdAt,
  });

  final String code;
  final String message;
  final String model;
  final String mode;
  final String? createdAt;

  factory AiRecentError.fromMap(Map<String, dynamic> map) => AiRecentError(
    code: map['code'] as String? ?? 'unknown',
    message: map['message'] as String? ?? 'AI request failed.',
    model: map['model'] as String? ?? '',
    mode: map['mode'] as String? ?? 'text',
    createdAt: map['createdAt'] as String?,
  );
}

@immutable
class AiAdminDashboard {
  const AiAdminDashboard({
    required this.config,
    required this.hasApiKey,
    required this.connectionStatus,
    required this.connectionMessage,
    required this.connectionTestedAt,
    required this.supportedModels,
    required this.totalTextRequests,
    required this.totalVoiceRequests,
    required this.totalVoiceSeconds,
    required this.estimatedCostUsd,
    required this.dailyRequests,
    required this.monthlyRequests,
    required this.monthlyEstimatedCostUsd,
    required this.remainingBudgetUsd,
    required this.recentErrors,
  });

  final AiCompanionConfig config;
  final bool hasApiKey;
  final String connectionStatus;
  final String connectionMessage;
  final String? connectionTestedAt;
  final List<String> supportedModels;
  final int totalTextRequests;
  final int totalVoiceRequests;
  final int totalVoiceSeconds;
  final double estimatedCostUsd;
  final int dailyRequests;
  final int monthlyRequests;
  final double monthlyEstimatedCostUsd;
  final double? remainingBudgetUsd;
  final List<AiRecentError> recentErrors;

  double get totalVoiceMinutes => totalVoiceSeconds / 60;

  factory AiAdminDashboard.fromMap(Map<String, dynamic> map) {
    final usage = _map(map['usage']);
    final connection = _map(map['connection']);
    int integer(String key) => (usage[key] as num? ?? 0).toInt();
    double decimal(String key) => (usage[key] as num? ?? 0).toDouble();
    return AiAdminDashboard(
      config: AiCompanionConfig.fromMap(_map(map['config'])),
      hasApiKey: map['hasApiKey'] == true,
      connectionStatus: connection['status'] as String? ?? 'untested',
      connectionMessage: connection['message'] as String? ?? '',
      connectionTestedAt: connection['testedAt'] as String?,
      supportedModels: (map['supportedModels'] as List? ?? const <Object?>[])
          .whereType<String>()
          .toList(growable: false),
      totalTextRequests: integer('totalTextRequests'),
      totalVoiceRequests: integer('totalVoiceRequests'),
      totalVoiceSeconds: integer('totalVoiceSeconds'),
      estimatedCostUsd: decimal('estimatedCostUsd'),
      dailyRequests: integer('dailyRequests'),
      monthlyRequests: integer('monthlyRequests'),
      monthlyEstimatedCostUsd: decimal('monthlyEstimatedCostUsd'),
      remainingBudgetUsd: (usage['remainingBudgetUsd'] as num?)?.toDouble(),
      recentErrors: (map['recentErrors'] as List? ?? const <Object?>[])
          .whereType<Map>()
          .map((item) => AiRecentError.fromMap(_map(item)))
          .toList(growable: false),
    );
  }
}

class AiAdminException implements Exception {
  const AiAdminException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AiAdminRepository {
  Future<AiAdminDashboard> loadDashboard();

  Future<AiAdminDashboard> saveConfig(AiCompanionConfig config);

  Future<String> testConnection();
}

class AiWorkerRepository implements AiAdminRepository {
  AiWorkerRepository({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  /// Public URL of the free Cloudflare Worker that serves the AI companion.
  static const workerBaseUrl = String.fromEnvironment(
    'AI_WORKER_URL',
    defaultValue: 'https://relaxmet-ai.sarowar-aipro71.workers.dev',
  );

  final FirebaseAuth _auth;

  Future<Map<String, dynamic>> _post(
    String path, [
    Map<String, dynamic>? data,
  ]) async {
    final user = _auth.currentUser;
    final token = user == null ? null : await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const AiAdminException('Sign in again to manage AI settings.');
    }
    http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$workerBaseUrl$path'),
            headers: <String, String>{
              'content-type': 'application/json',
              'authorization': 'Bearer $token',
            },
            body: jsonEncode(data ?? const <String, dynamic>{}),
          )
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const AiAdminException(
        'The AI administration service could not be reached. Check the connection and try again.',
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
    final body = _map(decoded);
    if (response.statusCode < 400) return body;

    final error = _map(body['error']);
    final kind = error['kind'] as String? ?? '';
    final message = error['message'] as String? ?? '';
    throw AiAdminException(switch (kind) {
      'forbidden' =>
        'AI settings are restricted to the authorized RELAXMET_ADMIN_EMAIL account.',
      'setupRequired' when message.contains('AI_ADMIN_SETUP_REQUIRED') =>
        'Set RELAXMET_ADMIN_EMAIL on the AI Worker, then redeploy it.',
      'setupRequired' when message.contains('AI_SETUP_REQUIRED') =>
        'Add the Gemini API key as the GEMINI_API_KEY Worker secret.',
      'setupRequired' =>
        'The AI Worker is not fully configured yet. Check its secrets and variables.',
      'unauthenticated' => 'Sign in again to manage AI settings.',
      'rateLimited' =>
        'The configured AI usage or budget limit has been reached.',
      'invalidRequest' =>
        message.isEmpty ? 'The AI settings were rejected.' : message,
      _ =>
        message.isEmpty
            ? 'The AI administration request failed (${response.statusCode}).'
            : message,
    });
  }

  @override
  Future<AiAdminDashboard> loadDashboard() async {
    final result = await _post('/v1/ai/admin/dashboard');
    return AiAdminDashboard.fromMap(result);
  }

  @override
  Future<AiAdminDashboard> saveConfig(AiCompanionConfig config) async {
    final result = await _post('/v1/ai/admin/config', config.toMap());
    return AiAdminDashboard.fromMap(result);
  }

  @override
  Future<String> testConnection() async {
    final result = await _post('/v1/ai/admin/test');
    final latency = (result['latencyMs'] as num?)?.round();
    final model = result['model'] as String? ?? 'Gemini';
    return 'Connected to $model${latency == null ? '' : ' in $latency ms'}.';
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return <String, dynamic>{};
}
