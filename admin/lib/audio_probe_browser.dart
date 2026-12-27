import 'dart:async';
import 'dart:typed_data';
// ignore: deprecated_member_use
import 'dart:html' as html;

import 'wav_duration.dart';

/// Detects audio duration in the browser: WAV headers first, then the media
/// element metadata for compressed formats (mp3/m4a/aac/ogg).
Future<int?> probeAudioDuration({
  required Uint8List bytes,
  required String name,
}) async {
  final wav = wavDurationSeconds(bytes);
  if (wav != null) return wav;

  final lower = name.toLowerCase();
  final mime = lower.endsWith('.m4a')
      ? 'audio/mp4'
      : lower.endsWith('.aac')
      ? 'audio/aac'
      : lower.endsWith('.ogg')
      ? 'audio/ogg'
      : 'audio/mpeg';

  final blob = html.Blob(<Object>[bytes], mime);
  final objectUrl = html.Url.createObjectUrlFromBlob(blob);
  final audio = html.AudioElement();
  try {
    audio.preload = 'metadata';
    audio.src = objectUrl;
    final completer = Completer<void>();
    final loaded = audio.onLoadedMetadata.listen((_) {
      if (!completer.isCompleted) completer.complete();
    });
    final failed = audio.onError.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('metadata unavailable'));
      }
    });
    try {
      await completer.future.timeout(const Duration(seconds: 15));
    } finally {
      await loaded.cancel();
      await failed.cancel();
    }
    final duration = audio.duration;
    if (duration.isFinite && duration > 0) return duration.round();
    return null;
  } catch (_) {
    return null;
  } finally {
    try {
      html.Url.revokeObjectUrl(objectUrl);
    } catch (_) {
      // Revoking an already released object URL is harmless.
    }
  }
}
