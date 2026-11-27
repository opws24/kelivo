import '../../models/world_book.dart';

/// Clean-room mapper between Hearth [WorldBookEntry] objects and the
/// SillyTavern-compatible entry maps expected by frontend cards.
class TavernWorldbookMapper {
  const TavernWorldbookMapper._();

  static Map<String, dynamic> entryToMap(WorldBookEntry entry, int index) {
    return <String, dynamic>{
      'uid': entry.id.isNotEmpty ? entry.id : index,
      'id': entry.id,
      'comment': entry.name,
      'name': entry.name,
      'disable': !entry.enabled,
      'enabled': entry.enabled,
      'order': entry.priority,
      'priority': entry.priority,
      'position': _positionToSt(entry.position),
      'content': entry.content,
      'depth': entry.injectDepth,
      'role': entry.role == WorldBookInjectionRole.assistant ? 2 : 1,
      'key': entry.keywords,
      'keys': entry.keywords,
      'use_regex': entry.useRegex,
      'case_sensitive': entry.caseSensitive,
      'scan_depth': entry.scanDepth,
      'constant': entry.constantActive,
    };
  }

  static List<Map<String, dynamic>> bookToList(WorldBook book) {
    return <Map<String, dynamic>>[
      for (var i = 0; i < book.entries.length; i++)
        entryToMap(book.entries[i], i),
    ];
  }

  static WorldBookEntry entryFromMap(
    Map<String, dynamic> raw, {
    String? fallbackId,
  }) {
    final id = (raw['id'] ?? raw['uid'] ?? fallbackId ?? '').toString().trim();
    final comment = (raw['comment'] ?? raw['name'] ?? '').toString();
    final enabled = raw.containsKey('disable')
        ? raw['disable'] != true
        : (raw['enabled'] as bool?) ?? true;
    final priority = _intOr(raw['order'] ?? raw['priority'], 0);
    final depth = _intOr(raw['depth'] ?? raw['injectDepth'], 4);
    final scanDepth = _intOr(raw['scan_depth'] ?? raw['scanDepth'], 4);
    final rawKeys = raw['key'] ?? raw['keys'] ?? raw['keywords'];
    final keywords = _parseKeywords(rawKeys);
    final useRegex =
        (raw['use_regex'] as bool?) ?? (raw['useRegex'] as bool?) ?? false;
    final caseSensitive =
        (raw['case_sensitive'] as bool?) ??
        (raw['caseSensitive'] as bool?) ??
        false;
    final constant =
        (raw['constant'] as bool?) ?? (raw['constantActive'] as bool?) ?? false;

    return WorldBookEntry(
      id: id.isNotEmpty ? id : 'wb-${DateTime.now().microsecondsSinceEpoch}',
      name: comment,
      enabled: enabled,
      priority: priority,
      position: _positionFromSt(raw['position']),
      content: (raw['content'] ?? '').toString(),
      injectDepth: depth,
      role: _roleFromSt(raw['role']),
      keywords: keywords,
      useRegex: useRegex,
      caseSensitive: caseSensitive,
      scanDepth: scanDepth,
      constantActive: constant,
    );
  }

  static List<String> _parseKeywords(Object? raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  static int _intOr(Object? raw, int fallback) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
    return fallback;
  }

  static String _positionToSt(WorldBookInjectionPosition position) {
    return switch (position) {
      WorldBookInjectionPosition.beforeSystemPrompt =>
        'before_character_definition',
      WorldBookInjectionPosition.afterSystemPrompt =>
        'after_character_definition',
      WorldBookInjectionPosition.topOfChat => 'before_example_messages',
      WorldBookInjectionPosition.bottomOfChat => 'after_example_messages',
      WorldBookInjectionPosition.atDepth => 'at_depth',
    };
  }

  static WorldBookInjectionPosition _positionFromSt(Object? raw) {
    if (raw is num) {
      return switch (raw.toInt()) {
        0 => WorldBookInjectionPosition.beforeSystemPrompt,
        1 => WorldBookInjectionPosition.afterSystemPrompt,
        2 => WorldBookInjectionPosition.topOfChat,
        3 => WorldBookInjectionPosition.bottomOfChat,
        4 => WorldBookInjectionPosition.atDepth,
        _ => WorldBookInjectionPosition.afterSystemPrompt,
      };
    }
    final value = (raw ?? '').toString().trim().toLowerCase();
    return switch (value) {
      'before_character_definition' ||
      'before_system_prompt' => WorldBookInjectionPosition.beforeSystemPrompt,
      'before_example_messages' ||
      'top_of_chat' => WorldBookInjectionPosition.topOfChat,
      'after_example_messages' ||
      'bottom_of_chat' => WorldBookInjectionPosition.bottomOfChat,
      'at_depth' => WorldBookInjectionPosition.atDepth,
      _ => WorldBookInjectionPosition.afterSystemPrompt,
    };
  }

  static WorldBookInjectionRole _roleFromSt(Object? raw) {
    if (raw is num) {
      return raw.toInt() == 2
          ? WorldBookInjectionRole.assistant
          : WorldBookInjectionRole.user;
    }
    final value = (raw ?? '').toString().trim().toLowerCase();
    return value == 'assistant' || value == 'model'
        ? WorldBookInjectionRole.assistant
        : WorldBookInjectionRole.user;
  }
}
