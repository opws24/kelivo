import 'dart:convert';
import 'dart:typed_data';

import 'preset_import_parser.dart';
import 'st_import_result.dart';

StImportResult parseSillyTavernText(String text, {String? fileName}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    return const StImportResult(
      format: StImportFormat.unknown,
      warnings: ['File is empty.'],
    );
  }
  dynamic decoded;
  try {
    decoded = jsonDecode(trimmed);
  } on FormatException {
    return const StImportResult(
      format: StImportFormat.unknown,
      warnings: ['JSON parse failed.'],
    );
  }
  if (decoded is! Map) {
    return const StImportResult(
      format: StImportFormat.unknown,
      warnings: ['Expected a JSON object.'],
    );
  }
  return parseSillyTavernJson(
    decoded.map((key, value) => MapEntry(key.toString(), value)),
    fileName: fileName,
  );
}

StImportResult parseSillyTavernBytes(Uint8List bytes, {String? fileName}) {
  if (_isPng(bytes)) {
    return const StImportResult(
      format: StImportFormat.characterCardPng,
      warnings: ['Import character cards from the assistant list.'],
    );
  }
  if (_isZip(bytes)) {
    return const StImportResult(
      format: StImportFormat.charx,
      warnings: ['CharX import is not enabled yet.'],
    );
  }
  try {
    return parseSillyTavernText(utf8.decode(bytes), fileName: fileName);
  } on FormatException {
    return const StImportResult(
      format: StImportFormat.unknown,
      warnings: ['File is not UTF-8 text.'],
    );
  }
}

StImportResult parseSillyTavernJson(
  Map<String, dynamic> json, {
  String? fileName,
}) {
  if (_isPersonaSettings(json)) {
    return const StImportResult(
      format: StImportFormat.persona,
      warnings: ['Persona import is not enabled yet.'],
    );
  }
  if (_isCharacterCard(json)) {
    return const StImportResult(
      format: StImportFormat.characterCardJson,
      warnings: ['Import character cards from the assistant list.'],
    );
  }
  if (json['entries'] is Map || json['entries'] is List) {
    return const StImportResult(
      format: StImportFormat.lorebook,
      warnings: ['Import lorebooks from World Book → Import.'],
    );
  }
  final presetFormat = presetFormatFor(json);
  if (presetFormat != null) {
    final preset = parsePresetJson(json, fileName: fileName);
    return StImportResult(
      format: presetFormat,
      payload: StPresetImport(preset),
      warnings: preset.warnings,
      unsupportedFields: preset.unsupportedFields,
    );
  }
  return const StImportResult(
    format: StImportFormat.unknown,
    warnings: ['Unrecognized SillyTavern file.'],
  );
}

bool _isPersonaSettings(Map<String, dynamic> json) {
  final powerUser = json['power_user'];
  if (powerUser is Map) {
    if (powerUser['personas'] is Map ||
        powerUser['persona_descriptions'] is Map) {
      return true;
    }
  }
  return json['personas'] is Map && json['persona_descriptions'] is Map;
}

bool _isCharacterCard(Map<String, dynamic> json) {
  final spec = json['spec']?.toString() ?? '';
  if (spec.startsWith('chara_card_v')) return true;
  final data = json['data'];
  if (data is Map) {
    if (data.containsKey('first_mes') || data.containsKey('mes_example')) {
      return true;
    }
  }
  return (json.containsKey('first_mes') || json.containsKey('mes_example')) &&
      json['name'] is String;
}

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

bool _isZip(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x50 &&
    bytes[1] == 0x4B &&
    bytes[2] == 0x03 &&
    bytes[3] == 0x04;
