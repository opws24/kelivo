import 'package:uuid/uuid.dart';

enum PresetPromptRole { system, user, assistant }

extension PresetPromptRoleJson on PresetPromptRole {
  static PresetPromptRole fromJson(dynamic value) {
    switch ((value ?? '').toString().toLowerCase()) {
      case 'user':
        return PresetPromptRole.user;
      case 'assistant':
        return PresetPromptRole.assistant;
      default:
        return PresetPromptRole.system;
    }
  }

  String get json => name;
}

enum PresetInjectionPosition { relative, absolute }

extension PresetInjectionPositionJson on PresetInjectionPosition {
  static PresetInjectionPosition fromJson(dynamic value) {
    if (value is num) {
      return value == 1
          ? PresetInjectionPosition.absolute
          : PresetInjectionPosition.relative;
    }
    return value?.toString() == 'absolute'
        ? PresetInjectionPosition.absolute
        : PresetInjectionPosition.relative;
  }

  String get json => name;
}

enum PresetPromptMarker {
  none,
  main,
  worldInfoBefore,
  worldInfoAfter,
  charDescription,
  charPersonality,
  scenario,
  personaDescription,
  dialogueExamples,
  chatHistory,
  enhanceDefinitions,
  jailbreak,
  nsfw,
}

extension PresetPromptMarkerJson on PresetPromptMarker {
  static PresetPromptMarker fromIdentifier(String? identifier) {
    switch (identifier) {
      case 'main':
        return PresetPromptMarker.main;
      case 'worldInfoBefore':
        return PresetPromptMarker.worldInfoBefore;
      case 'worldInfoAfter':
        return PresetPromptMarker.worldInfoAfter;
      case 'charDescription':
        return PresetPromptMarker.charDescription;
      case 'charPersonality':
        return PresetPromptMarker.charPersonality;
      case 'scenario':
        return PresetPromptMarker.scenario;
      case 'personaDescription':
        return PresetPromptMarker.personaDescription;
      case 'dialogueExamples':
        return PresetPromptMarker.dialogueExamples;
      case 'chatHistory':
        return PresetPromptMarker.chatHistory;
      case 'enhanceDefinitions':
        return PresetPromptMarker.enhanceDefinitions;
      case 'jailbreak':
        return PresetPromptMarker.jailbreak;
      case 'nsfw':
        return PresetPromptMarker.nsfw;
      default:
        return PresetPromptMarker.none;
    }
  }

  static PresetPromptMarker fromJson(dynamic value) {
    final raw = (value ?? '').toString();
    for (final marker in PresetPromptMarker.values) {
      if (marker.name == raw) return marker;
    }
    return PresetPromptMarker.none;
  }

  String get json => name;
}

class PresetPromptBlock {
  PresetPromptBlock({
    String? id,
    this.identifier = '',
    this.name = '',
    this.content = '',
    this.role = PresetPromptRole.system,
    this.enabled = true,
    this.order = 0,
    this.injectionPosition = PresetInjectionPosition.relative,
    this.injectionDepth = 0,
    this.injectionOrder = 100,
    this.systemPrompt = false,
    this.forbidOverrides = false,
    this.extension = false,
    this.marker = PresetPromptMarker.none,
    Map<String, dynamic>? raw,
  }) : id = id ?? const Uuid().v4(),
       raw = raw ?? const <String, dynamic>{};

  final String id;
  final String identifier;
  final String name;
  final String content;
  final PresetPromptRole role;
  final bool enabled;
  final int order;
  final PresetInjectionPosition injectionPosition;
  final int injectionDepth;
  final int injectionOrder;
  final bool systemPrompt;
  final bool forbidOverrides;
  final bool extension;
  final PresetPromptMarker marker;
  final Map<String, dynamic> raw;

  bool get hasContent => content.trim().isNotEmpty;

  bool get isMarker => marker != PresetPromptMarker.none;

  PresetPromptBlock copyWith({
    String? id,
    String? identifier,
    String? name,
    String? content,
    PresetPromptRole? role,
    bool? enabled,
    int? order,
    PresetInjectionPosition? injectionPosition,
    int? injectionDepth,
    int? injectionOrder,
    bool? systemPrompt,
    bool? forbidOverrides,
    bool? extension,
    PresetPromptMarker? marker,
    Map<String, dynamic>? raw,
  }) {
    return PresetPromptBlock(
      id: id ?? this.id,
      identifier: identifier ?? this.identifier,
      name: name ?? this.name,
      content: content ?? this.content,
      role: role ?? this.role,
      enabled: enabled ?? this.enabled,
      order: order ?? this.order,
      injectionPosition: injectionPosition ?? this.injectionPosition,
      injectionDepth: injectionDepth ?? this.injectionDepth,
      injectionOrder: injectionOrder ?? this.injectionOrder,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      forbidOverrides: forbidOverrides ?? this.forbidOverrides,
      extension: extension ?? this.extension,
      marker: marker ?? this.marker,
      raw: raw ?? this.raw,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'identifier': identifier,
    'name': name,
    'content': content,
    'role': role.json,
    'enabled': enabled,
    'order': order,
    'injectionPosition': injectionPosition.json,
    'injectionDepth': injectionDepth,
    'injectionOrder': injectionOrder,
    'systemPrompt': systemPrompt,
    'forbidOverrides': forbidOverrides,
    'extension': extension,
    'marker': marker.json,
    if (raw.isNotEmpty) 'raw': raw,
  };

  static PresetPromptBlock fromJson(Map<String, dynamic> json) {
    final identifier = (json['identifier'] as String?) ?? '';
    return PresetPromptBlock(
      id: (json['id'] as String?) ?? '',
      identifier: identifier,
      name: (json['name'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      role: PresetPromptRoleJson.fromJson(json['role']),
      enabled: json['enabled'] as bool? ?? true,
      order: (json['order'] as num?)?.toInt() ?? 0,
      injectionPosition: PresetInjectionPositionJson.fromJson(
        json['injectionPosition'],
      ),
      injectionDepth: (json['injectionDepth'] as num?)?.toInt() ?? 0,
      injectionOrder: (json['injectionOrder'] as num?)?.toInt() ?? 100,
      systemPrompt: json['systemPrompt'] as bool? ?? false,
      forbidOverrides: json['forbidOverrides'] as bool? ?? false,
      extension: json['extension'] as bool? ?? false,
      marker: PresetPromptMarkerJson.fromJson(json['marker']),
      raw: (json['raw'] as Map?)?.cast<String, dynamic>(),
    );
  }
}
