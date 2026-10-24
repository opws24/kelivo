import 'dart:convert';
import 'dart:typed_data';

import '../../models/character_card.dart';
import 'png_card_reader.dart';

class CharacterCardParseResult {
  const CharacterCardParseResult({required this.card, this.avatarBytes});

  final CharacterCard card;
  final Uint8List? avatarBytes;
}

CharacterCardParseResult? parseCharacterCardBytes(Uint8List bytes) {
  if (isPngBytes(bytes)) {
    final payload = readCharacterCardJsonFromPng(bytes);
    if (payload == null) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      return CharacterCardParseResult(
        card: parseCharacterCardJson(decoded.cast<String, dynamic>()),
        avatarBytes: bytes,
      );
    } on FormatException {
      return null;
    }
  }

  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) return null;
    return CharacterCardParseResult(
      card: parseCharacterCardJson(decoded.cast<String, dynamic>()),
    );
  } on FormatException {
    return null;
  }
}

CharacterCard parseCharacterCardJson(Map<String, dynamic> json) {
  final data = json['data'] is Map
      ? (json['data'] as Map).cast<String, dynamic>()
      : json;
  String text(String key) => (data[key] ?? json[key])?.toString() ?? '';
  List<String> strings(String key) {
    final value = data[key] ?? json[key];
    if (value is! List) return const <String>[];
    return [for (final item in value) item.toString()];
  }

  return CharacterCard(
    name: text('name'),
    description: text('description'),
    personality: text('personality'),
    scenario: text('scenario'),
    firstMes: text('first_mes'),
    mesExample: text('mes_example'),
    creatorNotes: text('creator_notes').isNotEmpty
        ? text('creator_notes')
        : text('creatorcomment'),
    systemPrompt: text('system_prompt'),
    postHistoryInstructions: text('post_history_instructions'),
    alternateGreetings: strings('alternate_greetings'),
    tags: strings('tags'),
    creator: text('creator'),
    characterVersion: text('character_version'),
    extensions:
        (data['extensions'] ?? json['extensions'] as Map?)
            ?.cast<String, dynamic>() ??
        const <String, dynamic>{},
    characterBook: (data['character_book'] as Map?)?.cast<String, dynamic>(),
    raw: json,
    spec: (json['spec'] as String?) ?? '',
    specVersion: (json['spec_version'] as String?) ?? '',
  );
}
