import 'package:uuid/uuid.dart';

import 'preset_generation_settings.dart';
import 'preset_prompt_block.dart';
import 'preset_templates.dart';

enum PresetOrigin { kelivo, sillyTavern }

extension PresetOriginJson on PresetOrigin {
  static PresetOrigin fromJson(dynamic value) {
    final raw = (value ?? '').toString();
    for (final origin in PresetOrigin.values) {
      if (origin.name == raw) return origin;
    }
    return PresetOrigin.kelivo;
  }

  String get json => name;
}

enum PresetImportFormat {
  openAiPreset,
  textGenSampler,
  koboldSampler,
  novelAiSampler,
  masterBundle,
  contextTemplate,
  instructTemplate,
  sysprompt,
  reasoning,
  unknown,
}

/// Where the rendered preset is placed relative to the chat history.
///
/// [tail] keeps the conversation prefix stable when the preset contains
/// dynamic macros: the changing text sits after the history instead of at the
/// very beginning, so cached prefixes still match.
enum PresetPlacement { normal, tail }

extension PresetPlacementJson on PresetPlacement {
  static PresetPlacement fromJson(dynamic value) {
    return (value ?? '').toString() == 'tail'
        ? PresetPlacement.tail
        : PresetPlacement.normal;
  }

  String get json => name;
}

extension PresetImportFormatJson on PresetImportFormat {
  static PresetImportFormat fromJson(dynamic value) {
    final raw = (value ?? '').toString();
    for (final format in PresetImportFormat.values) {
      if (format.name == raw) return format;
    }
    return PresetImportFormat.unknown;
  }

  String get json => name;
}

class ChatPreset {
  ChatPreset({
    String? id,
    this.name = '',
    this.description = '',
    this.origin = PresetOrigin.kelivo,
    this.importFormat = PresetImportFormat.unknown,
    this.sourceFileName,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.samplers = const PresetGenerationSettings(),
    this.prompts = const <PresetPromptBlock>[],
    this.contextTemplate,
    this.instructTemplate,
    this.sysprompt,
    this.reasoning,
    this.dynamicMacros = false,
    this.placement = PresetPlacement.normal,
    this.raw,
    this.warnings = const <String>[],
    this.unsupportedFields = const <String>[],
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now().toUtc(),
       updatedAt = updatedAt ?? DateTime.now().toUtc();

  final String id;
  final String name;
  final String description;
  final PresetOrigin origin;
  final PresetImportFormat importFormat;
  final String? sourceFileName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final PresetGenerationSettings samplers;
  final List<PresetPromptBlock> prompts;
  final PresetContextTemplate? contextTemplate;
  final PresetInstructTemplate? instructTemplate;
  final PresetSysprompt? sysprompt;
  final PresetReasoning? reasoning;
  final bool dynamicMacros;
  final PresetPlacement placement;
  final Map<String, dynamic>? raw;
  final List<String> warnings;
  final List<String> unsupportedFields;

  List<PresetPromptBlock> get enabledPrompts =>
      prompts.where((prompt) => prompt.enabled).toList(growable: false);

  bool get hasPromptBlocks =>
      prompts.any((prompt) => prompt.enabled && prompt.hasContent);

  int get absolutePromptCount => prompts
      .where(
        (prompt) =>
            prompt.enabled &&
            prompt.injectionPosition == PresetInjectionPosition.absolute,
      )
      .length;

  ChatPreset copyWith({
    String? id,
    String? name,
    String? description,
    PresetOrigin? origin,
    PresetImportFormat? importFormat,
    String? sourceFileName,
    DateTime? createdAt,
    DateTime? updatedAt,
    PresetGenerationSettings? samplers,
    List<PresetPromptBlock>? prompts,
    PresetContextTemplate? contextTemplate,
    PresetInstructTemplate? instructTemplate,
    PresetSysprompt? sysprompt,
    PresetReasoning? reasoning,
    bool? dynamicMacros,
    PresetPlacement? placement,
    Map<String, dynamic>? raw,
    List<String>? warnings,
    List<String>? unsupportedFields,
  }) {
    return ChatPreset(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      origin: origin ?? this.origin,
      importFormat: importFormat ?? this.importFormat,
      sourceFileName: sourceFileName ?? this.sourceFileName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      samplers: samplers ?? this.samplers,
      prompts: prompts ?? this.prompts,
      contextTemplate: contextTemplate ?? this.contextTemplate,
      instructTemplate: instructTemplate ?? this.instructTemplate,
      sysprompt: sysprompt ?? this.sysprompt,
      reasoning: reasoning ?? this.reasoning,
      dynamicMacros: dynamicMacros ?? this.dynamicMacros,
      placement: placement ?? this.placement,
      raw: raw ?? this.raw,
      warnings: warnings ?? this.warnings,
      unsupportedFields: unsupportedFields ?? this.unsupportedFields,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'origin': origin.json,
    'importFormat': importFormat.json,
    if (sourceFileName != null) 'sourceFileName': sourceFileName,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'samplers': samplers.toJson(),
    'prompts': prompts.map((prompt) => prompt.toJson()).toList(),
    if (contextTemplate != null) 'contextTemplate': contextTemplate!.toJson(),
    if (instructTemplate != null)
      'instructTemplate': instructTemplate!.toJson(),
    if (sysprompt != null) 'sysprompt': sysprompt!.toJson(),
    if (reasoning != null) 'reasoning': reasoning!.toJson(),
    'dynamicMacros': dynamicMacros,
    'placement': placement.json,
    if (raw != null) 'raw': raw,
    'warnings': warnings,
    'unsupportedFields': unsupportedFields,
  };

  static ChatPreset fromJson(Map<String, dynamic> json) {
    int milliseconds(dynamic value) =>
        value is num ? value.toInt() : DateTime.now().millisecondsSinceEpoch;
    final rawPrompts = json['prompts'];
    return ChatPreset(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      origin: PresetOriginJson.fromJson(json['origin']),
      importFormat: PresetImportFormatJson.fromJson(json['importFormat']),
      sourceFileName: json['sourceFileName'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        milliseconds(json['createdAt']),
        isUtc: true,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        milliseconds(json['updatedAt']),
        isUtc: true,
      ),
      samplers: json['samplers'] is Map
          ? PresetGenerationSettings.fromJson(
              (json['samplers'] as Map).cast<String, dynamic>(),
            )
          : const PresetGenerationSettings(),
      prompts: rawPrompts is List
          ? [
              for (final prompt in rawPrompts)
                if (prompt is Map)
                  PresetPromptBlock.fromJson(prompt.cast<String, dynamic>()),
            ]
          : const <PresetPromptBlock>[],
      contextTemplate: json['contextTemplate'] is Map
          ? PresetContextTemplate.fromJson(
              (json['contextTemplate'] as Map).cast<String, dynamic>(),
            )
          : null,
      instructTemplate: json['instructTemplate'] is Map
          ? PresetInstructTemplate.fromJson(
              (json['instructTemplate'] as Map).cast<String, dynamic>(),
            )
          : null,
      sysprompt: json['sysprompt'] is Map
          ? PresetSysprompt.fromJson(
              (json['sysprompt'] as Map).cast<String, dynamic>(),
            )
          : null,
      reasoning: json['reasoning'] is Map
          ? PresetReasoning.fromJson(
              (json['reasoning'] as Map).cast<String, dynamic>(),
            )
          : null,
      dynamicMacros: json['dynamicMacros'] as bool? ?? false,
      placement: PresetPlacementJson.fromJson(json['placement']),
      raw: (json['raw'] as Map?)?.cast<String, dynamic>(),
      warnings:
          (json['warnings'] as List?)
              ?.map((e) => e.toString())
              .toList(growable: false) ??
          const <String>[],
      unsupportedFields:
          (json['unsupportedFields'] as List?)
              ?.map((e) => e.toString())
              .toList(growable: false) ??
          const <String>[],
    );
  }
}
