import 'dart:typed_data';

/// Evidence preview is only meaningful in the admin web console.
Future<void> openEvidenceBytes({
  required Uint8List bytes,
  required String mimeType,
  required String fileName,
}) async {
  throw UnsupportedError('Evidence preview is available in the admin web app.');
}
