import '../../models/preset/chat_preset.dart';
import '../../models/preset/preset_message_keys.dart';
import '../../models/preset/preset_prompt_block.dart';
import '../sillytavern/st_macro_renderer.dart';

class PresetRenderInput {
  const PresetRenderInput({
    required this.history,
    required this.preset,
    required this.assistantName,
    required this.userName,
    required this.modelId,
    required this.transform,
    this.systemPromptFallback = '',
    this.characterDescription = '',
    this.characterPersonality = '',
    this.characterScenario = '',
    this.characterMesExample = '',
    this.personaDescription = '',
    this.exampleSeparator = '',
  });

  final List<Map<String, dynamic>> history;
  final ChatPreset preset;
  final String assistantName;
  final String userName;
  final String modelId;
  final String Function(String) transform;
  final String systemPromptFallback;
  final String characterDescription;
  final String characterPersonality;
  final String characterScenario;
  final String characterMesExample;
  final String personaDescription;
  final String exampleSeparator;
}

class PresetRenderResult {
  const PresetRenderResult({
    required this.messages,
    required this.hasLeadingSystem,
  });

  final List<Map<String, dynamic>> messages;
  final bool hasLeadingSystem;
}

class PresetPromptRenderer {
  const PresetPromptRenderer._();

  static PresetRenderResult render(PresetRenderInput input) {
    final blocks = List<PresetPromptBlock>.of(input.preset.enabledPrompts)
      ..sort((a, b) => a.order.compareTo(b.order));
    final historyOrder = blocks
        .where((block) => block.marker == PresetPromptMarker.chatHistory)
        .map((block) => block.order)
        .firstOrNull;
    final splitOrder = historyOrder ?? 1 << 30;

    final leading = <String>[];
    final preHistory = <Map<String, dynamic>>[];
    final postHistory = <Map<String, dynamic>>[];
    final trailingSystem = <String>[];
    final absolute = <PresetPromptBlock>[];

    for (final block in blocks) {
      if (block.injectionPosition == PresetInjectionPosition.absolute) {
        absolute.add(block);
        continue;
      }
      if (block.marker == PresetPromptMarker.chatHistory) continue;

      final content = _resolve(block, input).trim();
      if (content.isEmpty) continue;

      final isSystem = block.role == PresetPromptRole.system;
      if (_isContentSlot(block.marker) ||
          (isSystem && block.order < splitOrder)) {
        leading.add(content);
      } else if (isSystem) {
        trailingSystem.add(content);
      } else if (block.order < splitOrder) {
        preHistory.add(_message(block.role, content));
      } else {
        postHistory.add(_message(block.role, content));
      }
    }

    final messages = <Map<String, dynamic>>[
      if (leading.isNotEmpty) _system(leading.join('\n\n')),
      ...preHistory,
      ...input.history,
      ...postHistory,
      if (trailingSystem.isNotEmpty) _system(trailingSystem.join('\n\n')),
    ];

    absolute.sort((a, b) {
      final depth = b.injectionDepth.compareTo(a.injectionDepth);
      return depth != 0 ? depth : a.injectionOrder.compareTo(b.injectionOrder);
    });
    for (final block in absolute) {
      final content = _resolve(block, input).trim();
      if (content.isEmpty) continue;
      final index = _depthInsertIndex(messages, block.injectionDepth);
      messages.insert(index, _message(block.role, content));
    }

    return PresetRenderResult(
      messages: messages,
      hasLeadingSystem: leading.isNotEmpty,
    );
  }

  static bool _isContentSlot(PresetPromptMarker marker) => switch (marker) {
    PresetPromptMarker.main ||
    PresetPromptMarker.worldInfoBefore ||
    PresetPromptMarker.worldInfoAfter ||
    PresetPromptMarker.charDescription ||
    PresetPromptMarker.charPersonality ||
    PresetPromptMarker.scenario ||
    PresetPromptMarker.personaDescription ||
    PresetPromptMarker.dialogueExamples ||
    PresetPromptMarker.enhanceDefinitions => true,
    _ => false,
  };

  static String _resolve(PresetPromptBlock block, PresetRenderInput input) {
    var raw = block.content;
    if (raw.trim().isEmpty) {
      raw = switch (block.marker) {
        PresetPromptMarker.main =>
          (input.preset.sysprompt?.content.trim().isNotEmpty ?? false)
              ? input.preset.sysprompt!.content
              : input.systemPromptFallback,
        PresetPromptMarker.charDescription => input.characterDescription,
        PresetPromptMarker.charPersonality => input.characterPersonality,
        PresetPromptMarker.scenario => input.characterScenario,
        PresetPromptMarker.personaDescription => input.personaDescription,
        PresetPromptMarker.dialogueExamples => _withSeparator(
          input.characterMesExample,
          input.exampleSeparator,
        ),
        _ => '',
      };
    }
    if (raw.trim().isEmpty) return '';
    final rendered = StMacroRenderer.render(
      raw,
      StMacroContext(
        characterName: input.assistantName,
        userName: input.userName,
        description: input.characterDescription,
        personality: input.characterPersonality,
        scenario: input.characterScenario,
        mesExamples: _withSeparator(
          input.characterMesExample,
          input.exampleSeparator,
        ),
        personaDescription: input.personaDescription,
        system: (input.preset.sysprompt?.content.trim().isNotEmpty ?? false)
            ? input.preset.sysprompt!.content
            : input.systemPromptFallback,
        modelId: input.modelId,
      ),
    );
    return input.transform(rendered);
  }

  static String _withSeparator(String value, String separator) {
    if (value.isEmpty) return value;
    final resolved = separator.trim().isEmpty ? '***' : separator;
    return value.replaceAll('<START>', resolved);
  }

  static Map<String, dynamic> _system(String content) => {
    'role': 'system',
    'content': content,
    presetPromptMarkerKey: true,
  };

  static Map<String, dynamic> _message(PresetPromptRole role, String content) =>
      {'role': role.name, 'content': content, presetPromptMarkerKey: true};

  static int _depthInsertIndex(List<Map<String, dynamic>> messages, int depth) {
    var remaining = depth <= 0 ? 1 : depth;
    for (var index = messages.length - 1; index >= 0; index--) {
      if (isPresetPromptMessage(messages[index])) continue;
      remaining--;
      if (remaining <= 0) return index;
    }
    return messages.length;
  }
}
