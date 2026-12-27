import 'dart:async';
// ignore: deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

import 'media_transport.dart';

/// Browser transport backed by XMLHttpRequest so the console can show real
/// upload percentages instead of an indeterminate spinner.
class BrowserMediaTransport implements MediaTransport {
  @override
  Future<MediaResponse> postBytes({
    required String url,
    required Map<String, String> headers,
    required Uint8List body,
    void Function(int sent, int total)? onProgress,
  }) {
    final request = html.HttpRequest();
    request.open('POST', url);
    headers.forEach(request.setRequestHeader);
    if (onProgress != null) {
      request.upload.onProgress.listen((event) {
        final total = event.total ?? body.length;
        onProgress(event.loaded ?? 0, total <= 0 ? body.length : total);
      });
    }
    final completer = Completer<MediaResponse>();
    request.onLoad.listen((_) {
      completer.complete(
        MediaResponse(
          status: request.status ?? 0,
          body: request.responseText ?? '',
        ),
      );
    });
    request.onError.listen((_) {
      completer.completeError(
        const MediaTransportException(
          'The media server could not be reached. Check the connection and try again.',
        ),
      );
    });
    request.onTimeout.listen((_) {
      completer.completeError(
        const MediaTransportException(
          'The upload timed out before it finished.',
        ),
      );
    });
    request.send(body);
    return completer.future;
  }
}

MediaTransport createMediaTransport() => BrowserMediaTransport();
