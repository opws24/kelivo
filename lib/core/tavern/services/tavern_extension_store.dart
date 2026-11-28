import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../database/business_preferences.dart';
import '../../models/assistant_regex.dart';
import '../models/tavern_extension_pack.dart';

/// Persists and aggregates declarative [TavernExtensionPack]s.
class TavernExtensionStore extends ChangeNotifier {
  TavernExtensionStore(BusinessPreferences preferences)
    : _read = (() => preferences.getString(storageKey)),
      _write = ((value) => preferences.setString(storageKey, value)) {
    _packs = _readFromStorage();
  }

  /// In-memory constructor for unit tests without SQLite/native assets.
  TavernExtensionStore.inMemory([String? initialJson])
    : _read = (() => initialJson),
      _write = ((_) async {}) {
    _packs = _readFromStorage();
  }

  static const String storageKey = 'tavern.extension.packs';

  final String? Function() _read;
  final Future<void> Function(String value) _write;
  List<TavernExtensionPack> _packs = const <TavernExtensionPack>[];

  List<TavernExtensionPack> get packs =>
      List<TavernExtensionPack>.unmodifiable(_packs);

  List<TavernExtensionPack> get activePacks =>
      _packs.where((p) => p.enabled).toList(growable: false);

  List<AssistantRegex> activeSendRegexRules() {
    return <AssistantRegex>[
      for (final pack in _packs)
        if (pack.enabled)
          for (final rule in pack.regexRules)
            if (rule.enabled && !rule.visualOnly) rule,
    ];
  }

  List<AssistantRegex> activeVisualRegexRules() {
    return <AssistantRegex>[
      for (final pack in _packs)
        if (pack.enabled)
          for (final rule in pack.regexRules)
            if (rule.enabled && rule.visualOnly) rule,
    ];
  }

  List<TavernExtensionPrompt> activePrompts() {
    return <TavernExtensionPrompt>[
      for (final pack in _packs)
        if (pack.enabled)
          for (final prompt in pack.prompts)
            if (prompt.enabled && prompt.content.trim().isNotEmpty) prompt,
    ];
  }

  Map<String, dynamic> activeVariables() {
    final merged = <String, dynamic>{};
    for (final pack in _packs) {
      if (!pack.enabled || pack.variables.isEmpty) continue;
      merged.addAll(pack.variables);
    }
    return merged;
  }

  Future<TavernExtensionPack> importJson(
    String raw, {
    String? fallbackName,
  }) async {
    final decoded = jsonDecode(raw);
    final parsed = TavernExtensionPack.tryParseImport(
      decoded,
      fallbackName: fallbackName,
    );
    if (parsed == null) {
      throw const FormatException(
        '不支持的扩展包格式（需要 hearth_extension_v1 或 SillyTavern 正则脚本 JSON）',
      );
    }
    final next = <TavernExtensionPack>[
      for (final existing in _packs)
        if (existing.id != parsed.id) existing,
      parsed,
    ];
    await _save(next);
    return parsed;
  }

  Future<void> setEnabled(String id, bool enabled) async {
    final next = <TavernExtensionPack>[
      for (final pack in _packs)
        if (pack.id == id) pack.copyWith(enabled: enabled) else pack,
    ];
    await _save(next);
  }

  Future<void> remove(String id) async {
    final next = _packs.where((p) => p.id != id).toList(growable: false);
    await _save(next);
  }

  Future<void> clear() => _save(const <TavernExtensionPack>[]);

  List<TavernExtensionPack> _readFromStorage() {
    final raw = _read();
    if (raw == null || raw.trim().isEmpty) return const <TavernExtensionPack>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <TavernExtensionPack>[];
      return <TavernExtensionPack>[
        for (final item in decoded)
          if (item is Map)
            TavernExtensionPack.fromJson(item.cast<String, dynamic>()),
      ];
    } catch (_) {
      return const <TavernExtensionPack>[];
    }
  }

  Future<void> _save(List<TavernExtensionPack> next) async {
    _packs = List<TavernExtensionPack>.unmodifiable(next);
    await _write(jsonEncode([for (final pack in _packs) pack.toJson()]));
    notifyListeners();
  }
}

/// Injects active declarative extension prompts into outgoing `apiMessages`.
class TavernExtensionInjector {
  const TavernExtensionInjector._();

  static void applyPrompts(
    List<Map<String, dynamic>> messages,
    List<TavernExtensionPrompt> prompts,
  ) {
    if (prompts.isEmpty) return;

    for (final prompt in prompts) {
      final text = prompt.content.trim();
      if (text.isEmpty) continue;

      switch (prompt.position) {
        case TavernExtensionPromptPosition.systemHead:
          _prependSystem(messages, text);
          break;
        case TavernExtensionPromptPosition.systemTail:
          _appendSystem(messages, text);
          break;
        case TavernExtensionPromptPosition.chatDepth:
          _insertAtDepth(messages, prompt.role, text, prompt.depth);
          break;
      }
    }
  }

  static void _prependSystem(List<Map<String, dynamic>> messages, String text) {
    final idx = messages.indexWhere((m) => m['role'] == 'system');
    if (idx >= 0 && messages[idx]['content'] is String) {
      final prev = (messages[idx]['content'] as String).trim();
      messages[idx]['content'] = prev.isEmpty ? text : '$text\n\n$prev';
    } else {
      messages.insert(0, <String, dynamic>{'role': 'system', 'content': text});
    }
  }

  static void _appendSystem(List<Map<String, dynamic>> messages, String text) {
    final idx = messages.indexWhere((m) => m['role'] == 'system');
    if (idx >= 0 && messages[idx]['content'] is String) {
      final prev = (messages[idx]['content'] as String).trim();
      messages[idx]['content'] = prev.isEmpty ? text : '$prev\n\n$text';
    } else {
      messages.insert(0, <String, dynamic>{'role': 'system', 'content': text});
    }
  }

  static void _insertAtDepth(
    List<Map<String, dynamic>> messages,
    String role,
    String text,
    int depth,
  ) {
    if (messages.isEmpty || depth <= 0) {
      messages.add(<String, dynamic>{'role': role, 'content': text});
      return;
    }
    var remaining = depth;
    var insertAt = messages.length;
    for (var i = messages.length - 1; i >= 0; i--) {
      final r = (messages[i]['role'] ?? '').toString();
      if (r == 'user' || r == 'assistant') {
        remaining--;
        insertAt = i;
        if (remaining <= 0) break;
      }
    }
    messages.insert(insertAt, <String, dynamic>{'role': role, 'content': text});
  }
}
