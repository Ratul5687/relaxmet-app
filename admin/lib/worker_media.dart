import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';

import 'media_service.dart';
import 'media_transport.dart';
import 'media_transport_factory.dart';

/// Uploads Content Studio media to the RelaxMet Cloudflare Worker.
///
/// The Firebase project cannot create a Cloud Storage bucket on the Spark plan,
/// so files are stored in the Worker's KV namespace instead. Premium audio uses
/// a separate private endpoint that never returns a public URL.
class WorkerMediaUploader implements MediaUploader, PremiumAudioUploader {
  WorkerMediaUploader({
    required this.baseUrl,
    required this.idTokenProvider,
    MediaTransport? transport,
  }) : _transport = transport ?? createMediaTransport();

  static const defaultBaseUrl = String.fromEnvironment(
    'RELAXMET_MEDIA_WORKER_URL',
    defaultValue: 'https://relaxmet-ai.sarowar-aipro71.workers.dev',
  );

  final String baseUrl;
  final Future<String?> Function() idTokenProvider;
  final MediaTransport _transport;

  @override
  Future<UploadedMedia> upload({
    required String collection,
    required String documentId,
    required MediaKind kind,
    required PickedMedia file,
    void Function(double progress)? onProgress,
  }) async {
    MediaValidation.validate(kind, file);
    if (!MediaValidation.allowedPublicCollections.contains(collection)) {
      throw const MediaValidationException(
        'This uploader accepts only approved public content, never credentials or private files.',
      );
    }
    if (documentId.isEmpty || documentId.contains('/')) {
      throw const MediaValidationException('A valid document ID is required.');
    }
    final query = <String, String>{
      'scope': collection,
      'documentId': documentId,
      'name': file.name,
      'visibility': 'public',
    };
    final response = await _post(
      path: '/v1/media/upload',
      query: query,
      file: file,
      onProgress: onProgress,
    );
    final url = response['url'];
    if (url is! String || !url.startsWith('https://')) {
      throw const MediaValidationException(
        'The media server did not return a valid HTTPS URL.',
      );
    }
    return UploadedMedia(
      downloadUrl: url,
      path: response['key'] is String ? response['key'] as String : url,
    );
  }

  @override
  Future<String> uploadPremiumAudio({
    required String episodeId,
    required PickedMedia file,
    void Function(double progress)? onProgress,
  }) async {
    MediaValidation.validate(MediaKind.audio, file);
    if (episodeId.isEmpty || episodeId.contains('/')) {
      throw const MediaValidationException('A valid episode ID is required.');
    }
    final response = await _post(
      path: '/v1/media/premium-audio',
      query: <String, String>{'episodeId': episodeId, 'name': file.name},
      file: file,
      onProgress: onProgress,
    );
    final key = response['key'];
    if (key is! String || key.isEmpty) {
      throw const MediaValidationException(
        'The media server did not confirm the premium upload.',
      );
    }
    return key;
  }

  @override
  Future<void> delete(UploadedMedia upload) async {
    if (!upload.path.startsWith('media/')) return;
    final token = await idTokenProvider();
    if (token == null) return;
    final response = await _transport.postBytes(
      url: '$baseUrl/v1/media/delete',
      headers: <String, String>{
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: Uint8List.fromList(
        utf8.encode(jsonEncode(<String, String>{'key': upload.path})),
      ),
    );
    if (response.status == 401 || response.status == 403) return;
  }

  Future<Map<String, dynamic>> _post({
    required String path,
    required Map<String, String> query,
    required PickedMedia file,
    void Function(double progress)? onProgress,
  }) async {
    final token = await idTokenProvider();
    if (token == null) {
      throw const MediaValidationException(
        'Your session expired. Sign in again before uploading.',
      );
    }
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final response = await _transport.postBytes(
      url: uri.toString(),
      headers: <String, String>{
        'authorization': 'Bearer $token',
        'content-type': 'application/octet-stream',
      },
      body: file.bytes,
      onProgress: (sent, total) {
        if (onProgress == null || total <= 0) return;
        onProgress((sent / total).clamp(0.0, 1.0));
      },
    );
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      decoded = null;
    }
    if (!response.isSuccess) {
      final message = decoded is Map<String, dynamic>
          ? (decoded['error'] is Map<String, dynamic>
                ? (decoded['error'] as Map<String, dynamic>)['message']
                : null)
          : null;
      throw MediaValidationException(
        message is String && message.isNotEmpty
            ? message
            : 'The upload failed (HTTP ${response.status}).',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const MediaValidationException(
        'The media server returned an unexpected response.',
      );
    }
    return decoded;
  }
}

/// Convenience token source used by the deployed console.
Future<String?> currentFirebaseIdToken() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return null;
  return user.getIdToken();
}
