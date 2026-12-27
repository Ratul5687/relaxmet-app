import 'dart:typed_data';

/// Result of one binary HTTP request to the RelaxMet media Worker.
class MediaResponse {
  const MediaResponse({required this.status, required this.body});

  final int status;
  final String body;

  bool get isSuccess => status >= 200 && status < 300;
}

/// Raised when the browser could not reach the media server at all.
class MediaTransportException implements Exception {
  const MediaTransportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Minimal binary POST transport so the uploader can report real progress.
abstract interface class MediaTransport {
  Future<MediaResponse> postBytes({
    required String url,
    required Map<String, String> headers,
    required Uint8List body,
    void Function(int sent, int total)? onProgress,
  });
}
