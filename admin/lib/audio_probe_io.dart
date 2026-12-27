import 'dart:typed_data';

import 'wav_duration.dart';

/// Duration detection outside the browser is limited to WAV headers; the
/// editor still allows typing the duration manually.
Future<int?> probeAudioDuration({
  required Uint8List bytes,
  required String name,
}) async {
  return wavDurationSeconds(bytes);
}
