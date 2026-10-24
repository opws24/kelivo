import '../../models/preset/chat_preset.dart';
import '../../models/preset/preset_generation_settings.dart';
import '../../models/preset/preset_prompt_block.dart';
import '../../models/preset/preset_templates.dart';
import 'st_import_result.dart';

const _masterBundleKeys = <String>{
  'instruct',
  'context',
  'sysprompt',
  'preset',
  'reasoning',
  'srw',
};

const _samplerKeys = <String>{
  'temperature',
  'temp',
  'top_p',
  'top_k',
  'rep_pen',
  'repetition_penalty',
  'openai_max_tokens',
  'max_tokens',
  'max_length',
  'sampler_order',
  'samplers',
};

const _unsupportedSamplerKeys = <String>[
  'n',
  'logit_bias',
  'mirostat_mode',
  'mirostat_tau',
  'mirostat_eta',
  'typical_p',
  'tfs',
  'dry_multiplier',
  'dry_base',
  'dry_allowed_length',
  'dry_penalty_last_n',
  'dry_sequence_breakers',
  'sampler_order',
  'samplers',
  'sampler_priority',
  'samplers_priorities',
  'num_beams',
  'length_penalty',
  'min_length',
  'encoder_rep_pen',
  'freq_pen',
  'presence_pen',
  'dynatemp',
  'min_temp',
  'max_temp',
  'dynatemp_exponent',
  'grammar_string',
  'json_schema',
  'banned_tokens',
  'negative_prompt',
  'guidance_scale',
];

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return const <String, dynamic>{};
}

String _asString(Object? value) => value?.toString() ?? '';

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? _asInt(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String _presetName(
  Map<String, dynamic> json,
  String? fileName, {
  required String fallback,
}) {
  final name = _asString(json['name']).trim();
  if (name.isNotEmpty) return name;
  final rawFile = (fileName ?? '').replaceAll('\\', '/').split('/').last;
  final base = rawFile.replaceFirst(
    RegExp(r'\.(json|settings)$', caseSensitive: false),
    '',
  );
  return base.trim().isEmpty ? fallback : base.trim();
}

bool _isMasterBundle(Map<String, dynamic> json) =>
    _masterBundleKeys.any((key) => json[key] is Map);

bool _looksLikeSamplers(Map<String, dynamic> json) =>
    _samplerKeys.any(json.containsKey);

PresetSamplerKind _detectSamplerKind(Map<String, dynamic> json) {
  if (json.containsKey('chat_completion_source') ||
      json.containsKey('openai_model') ||
      json.containsKey('openai_max_tokens') ||
      json['prompts'] is List) {
    return PresetSamplerKind.openAi;
  }
  if (json.containsKey('max_length') ||
      json.containsKey('tail_free_sampling') ||
      json.containsKey('math1_temp')) {
    return PresetSamplerKind.novelAi;
  }
  if (json.containsKey('sampler_order') ||
      json.containsKey('use_default_badwordsids')) {
    return PresetSamplerKind.kobold;
  }
  if (json.containsKey('samplers') ||
      json.containsKey('sampler_priority') ||
      json.containsKey('rep_pen') ||
      json.containsKey('temp')) {
    return PresetSamplerKind.textGen;
  }
  return PresetSamplerKind.unknown;
}

StImportFormat? presetFormatFor(Map<String, dynamic> json) {
  if (_isMasterBundle(json)) return StImportFormat.presetMasterBundle;
  if (json['prompts'] is List) return StImportFormat.presetOpenAi;
  if (json.containsKey('story_string')) return StImportFormat.contextTemplate;
  if (json.containsKey('input_sequence') ||
      json.containsKey('output_sequence') ||
      json.containsKey('system_sequence')) {
    return StImportFormat.instructTemplate;
  }
  if (json.containsKey('post_history') && json.containsKey('content')) {
    return StImportFormat.sysprompt;
  }
  if (json.containsKey('prefix') &&
      json.containsKey('suffix') &&
      json.containsKey('separator')) {
    return StImportFormat.reasoning;
  }
  if (_looksLikeSamplers(json)) {
    return switch (_detectSamplerKind(json)) {
      PresetSamplerKind.openAi => StImportFormat.presetOpenAi,
      PresetSamplerKind.kobold => StImportFormat.presetKobold,
      PresetSamplerKind.novelAi => StImportFormat.presetNovelAi,
      PresetSamplerKind.textGen => StImportFormat.presetTextGen,
      PresetSamplerKind.unknown => StImportFormat.presetTextGen,
    };
  }
  return null;
}

ChatPreset parsePresetJson(Map<String, dynamic> json, {String? fileName}) {
  final format = presetFormatFor(json);
  switch (format) {
    case StImportFormat.presetMasterBundle:
      return _parseMasterBundle(json, fileName: fileName);
    case StImportFormat.presetOpenAi:
      if (json['prompts'] is List) {
        return _parseOpenAiPreset(json, fileName: fileName);
      }
      return _parseSamplerOnly(
        json,
        PresetSamplerKind.openAi,
        fileName: fileName,
      );
    case StImportFormat.presetTextGen:
      return _parseSamplerOnly(
        json,
        PresetSamplerKind.textGen,
        fileName: fileName,
      );
    case StImportFormat.presetKobold:
      return _parseSamplerOnly(
        json,
        PresetSamplerKind.kobold,
        fileName: fileName,
      );
    case StImportFormat.presetNovelAi:
      return _parseSamplerOnly(
        json,
        PresetSamplerKind.novelAi,
        fileName: fileName,
      );
    case StImportFormat.contextTemplate:
      return _parseContextOnly(json, fileName: fileName);
    case StImportFormat.instructTemplate:
      return _parseInstructOnly(json, fileName: fileName);
    case StImportFormat.sysprompt:
      return _parseSyspromptOnly(json, fileName: fileName);
    case StImportFormat.reasoning:
      return _parseReasoningOnly(json, fileName: fileName);
    default:
      return _parseSamplerOnly(
        json,
        PresetSamplerKind.unknown,
        fileName: fileName,
      );
  }
}

ChatPreset _parseOpenAiPreset(Map<String, dynamic> json, {String? fileName}) {
  final warnings = <String>[];
  final unsupported = <String>[];
  final prompts = _parsePromptBlocks(json, warnings);
  final samplers = _parseSamplers(json, PresetSamplerKind.openAi, unsupported);
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported preset'),
    description: _asString(json['description']),
    origin: PresetOrigin.sillyTavern,
    importFormat: PresetImportFormat.openAiPreset,
    sourceFileName: fileName,
    samplers: samplers,
    prompts: prompts,
    contextTemplate: json['story_string'] != null
        ? _parseContextTemplate(json)
        : null,
    sysprompt: json['post_history'] != null && json['content'] is String
        ? _parseSysprompt(json)
        : null,
    raw: json,
    warnings: warnings,
    unsupportedFields: unsupported,
  );
}

ChatPreset _parseMasterBundle(Map<String, dynamic> json, {String? fileName}) {
  final warnings = <String>[];
  final unsupported = <String>[];
  final presetSection = _asMap(json['preset']);
  final promptSource = presetSection['prompts'] is List
      ? presetSection
      : (json['prompts'] is List ? json : null);
  final prompts = promptSource == null
      ? const <PresetPromptBlock>[]
      : _parsePromptBlocks(promptSource, warnings);
  final samplerSource = presetSection.isNotEmpty ? presetSection : json;
  final samplers = _parseSamplers(
    samplerSource,
    _detectSamplerKind(samplerSource),
    unsupported,
  );
  if (json['srw'] is Map) unsupported.add('srw');
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported bundle'),
    origin: PresetOrigin.sillyTavern,
    importFormat: PresetImportFormat.masterBundle,
    sourceFileName: fileName,
    samplers: samplers,
    prompts: prompts,
    contextTemplate: json['context'] is Map
        ? _parseContextTemplate(_asMap(json['context']))
        : null,
    instructTemplate: json['instruct'] is Map
        ? _parseInstructTemplate(_asMap(json['instruct']))
        : null,
    sysprompt: json['sysprompt'] is Map
        ? _parseSysprompt(_asMap(json['sysprompt']))
        : null,
    reasoning: json['reasoning'] is Map
        ? _parseReasoning(_asMap(json['reasoning']))
        : null,
    raw: json,
    warnings: warnings,
    unsupportedFields: unsupported,
  );
}

ChatPreset _parseSamplerOnly(
  Map<String, dynamic> json,
  PresetSamplerKind kind, {
  String? fileName,
}) {
  final unsupported = <String>[];
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported preset'),
    origin: PresetOrigin.sillyTavern,
    importFormat: switch (kind) {
      PresetSamplerKind.openAi => PresetImportFormat.openAiPreset,
      PresetSamplerKind.kobold => PresetImportFormat.koboldSampler,
      PresetSamplerKind.novelAi => PresetImportFormat.novelAiSampler,
      PresetSamplerKind.textGen => PresetImportFormat.textGenSampler,
      PresetSamplerKind.unknown => PresetImportFormat.unknown,
    },
    sourceFileName: fileName,
    samplers: _parseSamplers(json, kind, unsupported),
    raw: json,
    unsupportedFields: unsupported,
  );
}

ChatPreset _parseContextOnly(Map<String, dynamic> json, {String? fileName}) {
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported context'),
    origin: PresetOrigin.sillyTavern,
    importFormat: PresetImportFormat.contextTemplate,
    sourceFileName: fileName,
    contextTemplate: _parseContextTemplate(json),
    raw: json,
  );
}

ChatPreset _parseInstructOnly(Map<String, dynamic> json, {String? fileName}) {
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported instruct'),
    origin: PresetOrigin.sillyTavern,
    importFormat: PresetImportFormat.instructTemplate,
    sourceFileName: fileName,
    instructTemplate: _parseInstructTemplate(json),
    raw: json,
  );
}

ChatPreset _parseSyspromptOnly(Map<String, dynamic> json, {String? fileName}) {
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported system prompt'),
    origin: PresetOrigin.sillyTavern,
    importFormat: PresetImportFormat.sysprompt,
    sourceFileName: fileName,
    sysprompt: _parseSysprompt(json),
    raw: json,
  );
}

ChatPreset _parseReasoningOnly(Map<String, dynamic> json, {String? fileName}) {
  return ChatPreset(
    name: _presetName(json, fileName, fallback: 'Imported reasoning'),
    origin: PresetOrigin.sillyTavern,
    importFormat: PresetImportFormat.reasoning,
    sourceFileName: fileName,
    reasoning: _parseReasoning(json),
    raw: json,
  );
}

PresetContextTemplate _parseContextTemplate(Map<String, dynamic> json) {
  return PresetContextTemplate(
    name: _asString(json['name']),
    storyString: _asString(json['story_string']),
    chatStart: _asString(json['chat_start']),
    exampleSeparator: _asString(json['example_separator']),
    storyStringPosition: _asInt(json['story_string_position']) ?? 0,
    storyStringDepth: _asInt(json['story_string_depth']) ?? 1,
    storyStringRole: _asInt(json['story_string_role']) ?? 0,
    namesBehavior: json['names_behavior']?.toString(),
  );
}

PresetInstructTemplate _parseInstructTemplate(Map<String, dynamic> json) {
  return PresetInstructTemplate(
    name: _asString(json['name']),
    inputSequence: _asString(json['input_sequence']),
    outputSequence: _asString(json['output_sequence']),
    systemSequence: _asString(json['system_sequence']),
    firstInputSequence: _asString(json['first_input_sequence']),
    firstOutputSequence: _asString(json['first_output_sequence']),
    lastInputSequence: _asString(json['last_input_sequence']),
    lastOutputSequence: _asString(json['last_output_sequence']),
    lastSystemSequence: _asString(json['last_system_sequence']),
    inputSuffix: _asString(json['input_suffix']),
    outputSuffix: _asString(json['output_suffix']),
    systemSuffix: _asString(json['system_suffix']),
    stopSequence: _asString(json['stop_sequence']),
    wrap: json['wrap'] as bool? ?? false,
    macro: json['macro'] as bool? ?? false,
    namesBehavior: json['names_behavior']?.toString(),
    activationRegex: _asString(json['activation_regex']),
    userAlignmentMessage: _asString(json['user_alignment_message']),
    systemSameAsUser: json['system_same_as_user'] as bool? ?? false,
    sequencesAsStopStrings: json['sequences_as_stop_strings'] as bool? ?? false,
    storyStringPrefix: _asString(json['story_string_prefix']),
    storyStringSuffix: _asString(json['story_string_suffix']),
  );
}

PresetSysprompt _parseSysprompt(Map<String, dynamic> json) {
  return PresetSysprompt(
    name: _asString(json['name']),
    content: _asString(json['content']),
    postHistory: _asString(json['post_history']),
  );
}

PresetReasoning _parseReasoning(Map<String, dynamic> json) {
  return PresetReasoning(
    name: _asString(json['name']),
    prefix: _asString(json['prefix']),
    suffix: _asString(json['suffix']),
    separator: _asString(json['separator']),
  );
}

List<PresetPromptBlock> _parsePromptBlocks(
  Map<String, dynamic> json,
  List<String> warnings,
) {
  final rawPrompts = json['prompts'];
  if (rawPrompts is! List) return const <PresetPromptBlock>[];

  final blocks = <PresetPromptBlock>[];
  for (var index = 0; index < rawPrompts.length; index++) {
    final raw = rawPrompts[index];
    if (raw is! Map) {
      warnings.add('prompts[$index] is not an object');
      continue;
    }
    final map = _asMap(raw);
    final identifier = _asString(map['identifier']).trim();
    if (identifier.isEmpty) {
      warnings.add('prompts[$index] has no identifier');
    }
    blocks.add(
      PresetPromptBlock(
        identifier: identifier,
        name: _asString(map['name']),
        content: _asString(map['content']),
        role: PresetPromptRoleJson.fromJson(map['role']),
        enabled: true,
        order: index,
        injectionPosition: PresetInjectionPositionJson.fromJson(
          map['injection_position'],
        ),
        injectionDepth: (_asInt(map['injection_depth']) ?? 0).clamp(0, 200),
        injectionOrder: _asInt(map['injection_order']) ?? 100,
        systemPrompt: map['system_prompt'] as bool? ?? false,
        forbidOverrides: map['forbid_overrides'] as bool? ?? false,
        extension: map['extension'] as bool? ?? false,
        marker: PresetPromptMarkerJson.fromIdentifier(identifier),
        raw: map,
      ),
    );
  }

  _applyPromptOrder(json, blocks, warnings);
  return blocks;
}

void _applyPromptOrder(
  Map<String, dynamic> json,
  List<PresetPromptBlock> blocks,
  List<String> warnings,
) {
  final entries = _promptOrderEntries(json['prompt_order']);
  if (entries == null || entries.isEmpty) return;

  final byIdentifier = <String, int>{};
  for (var index = 0; index < blocks.length; index++) {
    final identifier = blocks[index].identifier;
    if (byIdentifier.containsKey(identifier)) {
      warnings.add('duplicate prompt identifier: $identifier');
    } else {
      byIdentifier[identifier] = index;
    }
  }

  final seen = <String>{};
  var order = 0;
  for (final entry in entries) {
    final identifier = _asString(entry['identifier']);
    final index = byIdentifier[identifier];
    if (index == null) {
      warnings.add('prompt_order references unknown prompt: $identifier');
      continue;
    }
    if (!seen.add(identifier)) {
      warnings.add('prompt_order repeats: $identifier');
      continue;
    }
    blocks[index] = blocks[index].copyWith(
      enabled: entry['enabled'] as bool? ?? true,
      order: order++,
    );
  }

  // SillyTavern renders only the prompts listed in prompt_order; a prompt that
  // is absent from the order is never sent, even though its definition is kept
  // in the preset file. Mirror that instead of quietly enabling every stray
  // definition (presets often carry alternate or abandoned prompts).
  var unlisted = 0;
  for (var index = 0; index < blocks.length; index++) {
    if (!seen.contains(blocks[index].identifier)) {
      blocks[index] = blocks[index].copyWith(enabled: false, order: order++);
      unlisted++;
    }
  }
  if (unlisted > 0) {
    warnings.add(
      '$unlisted prompts not listed in prompt_order; imported disabled',
    );
  }
}

List<Map<String, dynamic>>? _promptOrderEntries(Object? raw) {
  if (raw is List) {
    Map<String, dynamic>? selected;
    // SillyTavern's Chat Completion prompt manager uses the global dummy id
    // 100001. Presets also carry a 100000 list (the PromptManager default),
    // which can be partial or stale; prefer the one ST actually renders.
    for (final characterId in const [100001, 100000]) {
      for (final entry in raw) {
        if (entry is! Map) continue;
        final map = _asMap(entry);
        if (_asInt(map['character_id']) == characterId) {
          selected = map;
          break;
        }
      }
      if (selected != null) break;
    }
    selected ??= raw.whereType<Map>().isEmpty
        ? null
        : _asMap(raw.whereType<Map>().first);
    final order = selected?['order'];
    if (order is List) {
      return [
        for (final entry in order)
          if (entry is Map) _asMap(entry),
      ];
    }
    return null;
  }
  if (raw is Map) {
    final map = _asMap(raw);
    final section =
        map['100001'] ??
        map['100000'] ??
        (map.isEmpty ? null : map.values.first);
    if (section is List) {
      return [
        for (final entry in section)
          if (entry is Map) _asMap(entry),
      ];
    }
    if (section is Map && section['order'] is List) {
      return [
        for (final entry in section['order'] as List)
          if (entry is Map) _asMap(entry),
      ];
    }
  }
  return null;
}

PresetGenerationSettings _parseSamplers(
  Map<String, dynamic> json,
  PresetSamplerKind kind,
  List<String> unsupported,
) {
  final extra = <String, dynamic>{};
  for (final key in _unsupportedSamplerKeys) {
    if (json.containsKey(key)) {
      extra[key] = json[key];
      unsupported.add(key);
    }
  }

  final topK = _asInt(json['top_k']);
  final seed = _asInt(json['seed']);
  return PresetGenerationSettings(
    temperature: _clamp(
      _asDouble(json['temperature']) ?? _asDouble(json['temp']),
      0,
      2,
    ),
    topP: _nonZero(_clamp(_asDouble(json['top_p']), 0, 1)),
    topK: topK != null && topK > 0 ? topK : null,
    topA: _nonZero(_asDouble(json['top_a'])),
    minP: _nonZero(_asDouble(json['min_p'])),
    frequencyPenalty: _asDouble(json['frequency_penalty']),
    presencePenalty: _asDouble(json['presence_penalty']),
    repetitionPenalty:
        _asDouble(json['repetition_penalty']) ?? _asDouble(json['rep_pen']),
    maxTokens:
        _asInt(json['openai_max_tokens']) ??
        _asInt(json['max_tokens']) ??
        _asInt(json['max_length']),
    maxContext:
        _asInt(json['openai_max_context']) ??
        _asInt(json['max_context']) ??
        _asInt(json['max_context_length']),
    seed: seed != null && seed >= 0 ? seed : null,
    stop: _parseStop(
      json['stop'] ?? json['stop_sequences'] ?? json['stop_sequence'],
    ),
    samplerKind: kind,
    extra: extra,
  );
}

List<String> _parseStop(Object? value) {
  if (value is List) {
    return [
      for (final item in value)
        if (item.toString().isNotEmpty) item.toString(),
    ];
  }
  if (value is String && value.isNotEmpty) return [value];
  return const <String>[];
}

double? _clamp(double? value, double min, double max) {
  if (value == null) return null;
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

double? _nonZero(double? value) => value == 0 ? null : value;
