import 'dart:convert';

import 'media_service.dart';
import 'media_transport.dart';
import 'media_transport_factory.dart';

/// Result of one Doctor APK upload to the RelaxMet Worker.
class DoctorApkUpload {
  const DoctorApkUpload({
    required this.key,
    required this.name,
    required this.size,
    required this.sha256,
  });

  final String key;
  final String name;
  final int size;
  final String sha256;
}

/// Uploads a Doctor App APK to the Worker's private KV store.
///
/// The Firebase project has no Cloud Storage bucket, so the binary is stored by
/// the existing `relaxmet-ai` Worker. The Worker rejects non-admin callers and
/// never returns a public URL for a file; the public download endpoint checks
/// the release document on every request.
class DoctorApkUploader {
  DoctorApkUploader({
    required this.baseUrl,
    required this.idTokenProvider,
    MediaTransport? transport,
  }) : _transport = transport ?? createMediaTransport();

  static const defaultBaseUrl = String.fromEnvironment(
    'RELAXMET_APK_WORKER_URL',
    defaultValue: 'https://relaxmet-ai.sarowar-aipro71.workers.dev',
  );

  final String baseUrl;
  final Future<String?> Function() idTokenProvider;
  final MediaTransport _transport;

  Future<DoctorApkUpload> upload({
    required String releaseId,
    required PickedMedia file,
    void Function(double progress)? onProgress,
  }) async {
    MediaValidation.validate(MediaKind.apk, file);
    if (releaseId.isEmpty || releaseId.contains('/')) {
      throw const MediaValidationException('A valid release ID is required.');
    }
    final token = await idTokenProvider();
    if (token == null) {
      throw const MediaValidationException(
        'Your session expired. Sign in again before uploading.',
      );
    }
    final uri = Uri.parse('$baseUrl/v1/doctor-app/upload').replace(
      queryParameters: <String, String>{
        'releaseId': releaseId,
        'name': file.name,
      },
    );
    final response = await _transport.postBytes(
      url: uri.toString(),
      headers: <String, String>{
        'authorization': 'Bearer $token',
        'content-type': 'application/vnd.android.package-archive',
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
      final message = decoded is Map<String, dynamic> &&
              decoded['error'] is Map<String, dynamic>
          ? (decoded['error'] as Map<String, dynamic>)['message']
          : null;
      throw MediaValidationException(
        message is String && message.isNotEmpty
            ? message
            : 'The APK upload failed (HTTP ${response.status}).',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const MediaValidationException(
        'The APK server returned an unexpected response.',
      );
    }
    final key = decoded['key'];
    final size = decoded['size'];
    final sha256 = decoded['sha256'];
    if (key is! String || !key.startsWith('doctor-app/apk/')) {
      throw const MediaValidationException(
        'The APK server did not confirm the upload.',
      );
    }
    return DoctorApkUpload(
      key: key,
      name: decoded['name'] is String ? decoded['name'] as String : file.name,
      size: size is int && size > 0 ? size : file.bytes.length,
      sha256: sha256 is String ? sha256 : '',
    );
  }
}
