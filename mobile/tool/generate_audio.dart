import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Generates small, seamless-ish demo ambient soundscapes for the audio module.
/// These are synthesized tones, not recorded motivational speeches.
void main() {
  final output = Directory('assets/audio');
  if (!output.existsSync()) output.createSync(recursive: true);

  _writeWav(
    '${output.path}/calm_breeze.wav',
    seconds: 20,
    sample: (t) {
      final swell = 0.55 + 0.45 * sin(2 * pi * t / 10);
      final tone =
          0.32 * sin(2 * pi * 196 * t) +
          0.22 * sin(2 * pi * 293.66 * t) +
          0.12 * sin(2 * pi * 392 * t);
      return tone * swell * 0.45;
    },
  );

  _writeWav(
    '${output.path}/night_rest.wav',
    seconds: 24,
    sample: (t) {
      final drift = sin(2 * pi * t / 24);
      final low = 0.5 * sin(2 * pi * 110 * t) + 0.3 * sin(2 * pi * 164.81 * t);
      return low * (0.55 + 0.25 * drift) * 0.4;
    },
  );

  _writeWav(
    '${output.path}/focus_flow.wav',
    seconds: 18,
    sample: (t) {
      final step = (t * 2).floor() % 4;
      final notes = [261.63, 329.63, 392.0, 329.63];
      final local = t * 2 - (t * 2).floor();
      final envelope = sin(pi * local);
      return sin(2 * pi * notes[step] * t) * envelope * 0.28;
    },
  );

  stdout.writeln('Generated demo audio assets.');
}

void _writeWav(
  String path, {
  required int seconds,
  required double Function(double t) sample,
}) {
  const sampleRate = 16000;
  final totalSamples = sampleRate * seconds;
  final data = Int16List(totalSamples);
  const fadeSamples = sampleRate;

  for (var index = 0; index < totalSamples; index++) {
    final t = index / sampleRate;
    var value = sample(t);
    if (index < fadeSamples) {
      value *= index / fadeSamples;
    } else if (index > totalSamples - fadeSamples) {
      value *= (totalSamples - index) / fadeSamples;
    }
    final clamped = value.clamp(-1.0, 1.0);
    data[index] = (clamped * 32767).round();
  }

  final bytes = BytesBuilder();
  final dataSize = data.lengthInBytes;

  void writeString(String value) => bytes.add(value.codeUnits);
  void writeUint32(int value) =>
      bytes.add(Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.little));
  void writeUint16(int value) =>
      bytes.add(Uint8List(2)..buffer.asByteData().setUint16(0, value, Endian.little));

  writeString('RIFF');
  writeUint32(36 + dataSize);
  writeString('WAVE');
  writeString('fmt ');
  writeUint32(16);
  writeUint16(1);
  writeUint16(1);
  writeUint32(sampleRate);
  writeUint32(sampleRate * 2);
  writeUint16(2);
  writeUint16(16);
  writeString('data');
  writeUint32(dataSize);
  bytes.add(data.buffer.asUint8List());

  File(path).writeAsBytesSync(bytes.takeBytes());
}
