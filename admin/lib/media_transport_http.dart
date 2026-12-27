import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'media_transport.dart';

/// Fallback transport for non-browser builds (desktop/mobile admin builds).
class HttpClientMediaTransport implements MediaTransport {
  @override
  Future<MediaResponse> postBytes({
    required String url,
    required Map<String, String> headers,
    required Uint8List body,
    void Function(int sent, int total)? onProgress,
  }) async {
    final response = await http.post(
      Uri.parse(url),
      headers: headers,
      body: body,
    );
    onProgress?.call(body.length, body.length);
    return MediaResponse(status: response.statusCode, body: response.body);
  }
}

MediaTransport createMediaTransport() => HttpClientMediaTransport();
