import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Resolves playback information for one audio episode.
///
/// Free episodes are answered with the catalogue's public URL. Premium episodes
/// answer with a short-lived signed link issued by the Cloudflare Worker after
/// the server verified the caller's subscription, so premium files never have a
/// permanent public address on the device.
@immutable
class EpisodePlayback {
  const EpisodePlayback({
    required this.url,
    required this.premium,
    this.expiresAt,
  });

  final String url;
  final bool premium;
  final DateTime? expiresAt;

  /// Premium links expire; callers should re-resolve instead of caching.
  bool get isExpired {
    final expiry = expiresAt;
    return expiry != null && !expiry.isAfter(DateTime.now().toUtc());
  }
}

class EpisodePlaybackFailure implements Exception {
  const EpisodePlaybackFailure(this.code, this.message, {this.needsSubscription = false});

  final String code;
  final String message;
  final bool needsSubscription;

  @override
  String toString() => message;
}

class EpisodePlaybackService {
  EpisodePlaybackService({required this.baseUrl, http.Client? client, FirebaseAuth? auth})
    : _client = client ?? http.Client(),
      _auth = auth ?? FirebaseAuth.instance;

  final String baseUrl;
  final http.Client _client;
  final FirebaseAuth _auth;

  Future<EpisodePlayback> resolve(String episodeId) async {
    if (episodeId.trim().isEmpty) {
      throw const EpisodePlaybackFailure('invalidRequest', 'Episode id is required.');
    }
    final user = _auth.currentUser;
    if (user == null) {
      throw const EpisodePlaybackFailure(
        'unauthenticated',
        'Please sign in to play this episode.',
      );
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const EpisodePlaybackFailure(
        'unauthenticated',
        'Your session expired. Please sign in again.',
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl/v1/audio/episode'),
            headers: <String, String>{
              'content-type': 'application/json',
              'authorization': 'Bearer $token',
            },
            body: jsonEncode(<String, dynamic>{'episodeId': episodeId.trim()}),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw EpisodePlaybackFailure(
        'unavailable',
        'The audio service could not be reached.',
      );
    }

    Map<String, dynamic> body = const <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {
      // Reported as an invalid response below.
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final rawUrl = body['url'];
      if (rawUrl is! String || rawUrl.isEmpty) {
        throw const EpisodePlaybackFailure(
          'unavailable',
          'The audio service returned no link.',
        );
      }
      final expiresAt = body['expiresAt'];
      return EpisodePlayback(
        url: rawUrl.startsWith('http') ? rawUrl : '$baseUrl$rawUrl',
        premium: body['kind'] == 'premium',
        expiresAt: expiresAt is String ? DateTime.tryParse(expiresAt)?.toUtc() : null,
      );
    }

    final error = body['error'];
    final map = error is Map ? error : const <String, dynamic>{};
    final code = map['code'] is String ? map['code'] as String : 'unknown';
    final message = map['message'] is String
        ? map['message'] as String
        : 'The episode could not be opened.';
    throw EpisodePlaybackFailure(
      code,
      message,
      needsSubscription: code.contains('SUBSCRIPTION'),
    );
  }
}
