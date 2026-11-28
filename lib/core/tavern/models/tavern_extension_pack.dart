import 'package:uuid/uuid.dart';

import '../../models/assistant_regex.dart';
import '../../services/sillytavern/character_card_mapping.dart';

enum TavernExtensionPromptPosition { systemHead, systemTail, chatDepth }

extension TavernExtensionPromptPositionX on TavernExtensionPromptPosition {
  static TavernExtensionPromptPosition fromJson(Object? raw) {
    final value = (raw ?? '').toString().trim().toLowerCase();
    return switch (value) {
      'system_head' || 'systemhead' => TavernExtensionPromptPosition.systemHead,
      'chat_depth' || 'chatdepth' => TavernExtensionPromptPosition.chatDepth,
      _ => TavernExtensionPromptPosition.systemTail,
    };
  }

  String toJson() => switch (this) {
    TavernExtensionPromptPosition.systemHead => 'system_head',
    TavernExtensionPromptPosition.systemTail => 'system_tail',
    TavernExtensionPromptPosition.chatDepth => 'chat_depth',
  };
}

class TavernExtensionPrompt {
  const TavernExtensionPrompt({
    required this.id,
    this.role = 'system',
    this.content = '',
    this.position = TavernExtensionPromptPosition.systemTail,
    this.depth = 0,
    this.enabled = true,
  });

  final String id;
  final String role;
  final String content;
  final TavernExtensionPromptPosition position;
  final int depth;
  final bool enabled;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'role': role,
    'content': content,
    'position': position.toJson(),
    'depth': depth,
    'enabled': enabled,
  };

  static TavernExtensionPrompt fromJson(Map<String, dynamic> json) {
    final rawDepth = json['depth'];
    final depth = rawDepth is num
        ? rawDepth.toInt()
        : int.tryParse('$rawDepth') ?? 0;
    final role = (json['role'] ?? 'system').toString().trim().toLowerCase();
    return TavernExtensionPrompt(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? (json['id'] as String).trim()
          : const Uuid().v4(),
      role: role == 'user' || role == 'assistant' ? role : 'system',
      content: (json['content'] ?? '').toString(),
      position: TavernExtensionPromptPositionX.fromJson(json['position']),
      depth: depth < 0 ? 0 : depth,
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }
}

/// Declarative, zero-code-execution extension pack for Hearth.
///
/// Supports both Hearth's native `hearth_extension_v1` JSON and imported
/// SillyTavern regex scripts (single script object or list).
class TavernExtensionPack {
  const TavernExtensionPack({
    required this.id,
    required this.name,
    this.version = '1.0.0',
    this.author = '',
    this.description = '',
    this.enabled = true,
    this.prompts = const <TavernExtensionPrompt>[],
    this.regexRules = const <AssistantRegex>[],
    this.variables = const <String, dynamic>{},
  });

  static const String specName = 'hearth_extension_v1';

  final String id;
  final String name;
  final String version;
  final String author;
  final String description;
  final bool enabled;
  final List<TavernExtensionPrompt> prompts;
  final List<AssistantRegex> regexRules;
  final Map<String, dynamic> variables;

  TavernExtensionPack copyWith({
    String? id,
    String? name,
    String? version,
    String? author,
    String? description,
    bool? enabled,
    List<TavernExtensionPrompt>? prompts,
    List<AssistantRegex>? regexRules,
    Map<String, dynamic>? variables,
  }) {
    return TavernExtensionPack(
      id: id ?? this.id,
      name: name ?? this.name,
      version: version ?? this.version,
      author: author ?? this.author,
      description: description ?? this.description,
      enabled: enabled ?? this.enabled,
      prompts: prompts ?? this.prompts,
      regexRules: regexRules ?? this.regexRules,
      variables: variables ?? this.variables,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'spec': specName,
    'id': id,
    'name': name,
    'version': version,
    'author': author,
    'description': description,
    'enabled': enabled,
    'prompts': prompts.map((p) => p.toJson()).toList(growable: false),
    'regexRules': regexRules.map((r) => r.toJson()).toList(growable: false),
    'variables': variables,
  };

  static TavernExtensionPack fromJson(Map<String, dynamic> json) {
    final rawPrompts = json['prompts'];
    final prompts = <TavernExtensionPrompt>[
      if (rawPrompts is List)
        for (final item in rawPrompts)
          if (item is Map)
            TavernExtensionPrompt.fromJson(item.cast<String, dynamic>()),
    ];

    final rawRules = json['regexRules'] ?? json['regex_rules'];
    final regexRules = <AssistantRegex>[
      if (rawRules is List)
        for (final item in rawRules)
          if (item is Map)
            AssistantRegex.fromJson(item.cast<String, dynamic>()),
    ];

    final rawStScripts = json['regex_scripts'];
    if (regexRules.isEmpty && rawStScripts is List) {
      regexRules.addAll(
        mapSillyTavernRegexScripts([
          for (final item in rawStScripts)
            if (item is Map) item.cast<String, dynamic>(),
        ]),
      );
    }

    final rawVars = json['variables'];
    final variables = rawVars is Map
        ? rawVars.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};

    return TavernExtensionPack(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? (json['id'] as String).trim()
          : const Uuid().v4(),
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : 'Untitled Extension',
      version: (json['version'] ?? '1.0.0').toString(),
      author: (json['author'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      enabled: (json['enabled'] as bool?) ?? true,
      prompts: prompts,
      regexRules: regexRules,
      variables: variables,
    );
  }

  /// Parses either a `hearth_extension_v1` JSON object, a single SillyTavern
  /// regex script object (`findRegex`), or a list of ST regex scripts.
  static TavernExtensionPack? tryParseImport(
    Object? decoded, {
    String? fallbackName,
  }) {
    if (decoded is List) {
      final scripts = <Map<String, dynamic>>[
        for (final item in decoded)
          if (item is Map && item.containsKey('findRegex'))
            item.cast<String, dynamic>(),
      ];
      if (scripts.isEmpty) return null;
      final rules = mapSillyTavernRegexScripts(scripts);
      if (rules.isEmpty) return null;
      return TavernExtensionPack(
        id: const Uuid().v4(),
        name: fallbackName?.trim().isNotEmpty == true
            ? fallbackName!.trim()
            : (rules.first.name.isNotEmpty ? rules.first.name : 'ST 正则扩展'),
        description: '从 SillyTavern 正则脚本导入（${rules.length} 条规则）',
        regexRules: rules,
      );
    }

    if (decoded is! Map) return null;
    final map = decoded.map((k, v) => MapEntry(k.toString(), v));

    if (map.containsKey('findRegex')) {
      final rules = mapSillyTavernRegexScripts([map]);
      if (rules.isEmpty) return null;
      return TavernExtensionPack(
        id: const Uuid().v4(),
        name: rules.first.name.isNotEmpty
            ? rules.first.name
            : (fallbackName?.trim().isNotEmpty == true
                  ? fallbackName!.trim()
                  : 'ST 正则规则'),
        description: '从 SillyTavern 正则脚本导入',
        regexRules: rules,
      );
    }

    final hasExtensionFields =
        map['spec'] == specName ||
        map.containsKey('prompts') ||
        map.containsKey('regexRules') ||
        map.containsKey('regex_rules') ||
        map.containsKey('regex_scripts') ||
        map.containsKey('variables');
    if (!hasExtensionFields) return null;

    final pack = fromJson(map);
    if (pack.prompts.isEmpty &&
        pack.regexRules.isEmpty &&
        pack.variables.isEmpty) {
      return null;
    }
    return pack;
  }
}
