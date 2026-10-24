import 'dart:convert';
import 'dart:typed_data';

/// Reads the base64 card payload from a PNG's `tEXt` chunks.
/// `ccv3` takes precedence over `chara`, matching SillyTavern.
String? readCharacterCardJsonFromPng(Uint8List bytes) {
  if (!_isPng(bytes)) return null;
  final texts = <String, String>{};
  var offset = 8;
  while (offset + 12 <= bytes.length) {
    final length = _readUint32(bytes, offset);
    if (length < 0 || offset + 12 + length > bytes.length) break;
    final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    final dataStart = offset + 8;
    final dataEnd = dataStart + length;
    if (type == 'tEXt') {
      final chunk = bytes.sublist(dataStart, dataEnd);
      final nul = chunk.indexOf(0);
      if (nul > 0) {
        final keyword = String.fromCharCodes(
          chunk.sublist(0, nul),
        ).toLowerCase();
        texts[keyword] = String.fromCharCodes(chunk.sublist(nul + 1));
      }
    }
    offset = dataEnd + 4;
    if (type == 'IEND') break;
  }

  final payload = texts['ccv3'] ?? texts['chara'];
  if (payload == null) return null;
  try {
    return utf8.decode(base64Decode(payload.trim()));
  } catch (_) {
    return null;
  }
}

bool isPngBytes(Uint8List bytes) => _isPng(bytes);

bool _isPng(Uint8List bytes) =>
    bytes.length >= 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47 &&
    bytes[4] == 0x0D &&
    bytes[5] == 0x0A &&
    bytes[6] == 0x1A &&
    bytes[7] == 0x0A;

int _readUint32(Uint8List bytes, int offset) =>
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3];
