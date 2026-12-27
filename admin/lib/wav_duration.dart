import 'dart:typed_data';

/// Reads the duration of an uncompressed WAV file from its RIFF header.
/// Returns null for other formats or malformed files.
int? wavDurationSeconds(Uint8List bytes) {
  if (bytes.length < 44) return null;
  if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return null;
  if (String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') return null;
  final data = ByteData.sublistView(bytes);
  var offset = 12;
  var byteRate = 0;
  var dataSize = 0;
  while (offset + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = data.getUint32(offset + 4, Endian.little);
    if (id == 'fmt ' && offset + 20 <= bytes.length) {
      byteRate = data.getUint32(offset + 16, Endian.little);
    }
    if (id == 'data') {
      dataSize = size > bytes.length ? bytes.length - offset - 8 : size;
      break;
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  if (byteRate <= 0 || dataSize <= 0) return null;
  return (dataSize / byteRate).round();
}
