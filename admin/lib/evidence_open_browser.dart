// ignore: deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

/// Opens submitted BMDC evidence in a new browser tab.
///
/// The certificate is stored inside Firestore as base64 (the project has no
/// Cloud Storage bucket), so the bytes are turned into an object URL here. The
/// URL is revoked after a minute; nothing is written to the file system.
Future<void> openEvidenceBytes({
  required Uint8List bytes,
  required String mimeType,
  required String fileName,
}) async {
  final blob = html.Blob(<Object>[bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');
  Future<void>.delayed(const Duration(minutes: 1), () {
    html.Url.revokeObjectUrl(url);
  });
}
