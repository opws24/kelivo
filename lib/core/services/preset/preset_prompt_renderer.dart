import 'dart:math';

import '../../models/preset/chat_preset.dart';
import '../../models/preset/preset_message_keys.dart';
import '../../models/preset/preset_prompt_block.dart';
import '../sillytavern/st_macro_renderer.dart';
import '../../tavern/services/tavern_variable_snapshot.dart';
import 'tavern_prompt_sanitizer.dart';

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
    this.variableSnapshot,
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
  final TavernVariableSnapshot? variableSnapshot;
}

class PresetRenderResult {
  const PresetRenderResult({
    required this.messages,
    required this.hasLeadingSystem,
  });

  final List<Map<String, dynamic>> messages;

  /// Whether the preset supplies the assistant/system prompt itself. In tail
  /// placement the content is not actually leading, but the caller must still
  /// avoid injecting a second system prompt.
  final bool hasLeadingSystem;
}

class PresetPromptRenderer {
  const PresetPromptRenderer._();

  static PresetRenderResult render(PresetRenderInput input) {
    final blocks = List<PresetPromptBlock>.of(input.preset.enabledPrompts)
      ..sort((a, b) => a.order.compareTo(b.order));
    final macroContext = StMacroContext(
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
    );

    // Render every block in prompt order so setvar in one block is visible to
    // getvar in a later one, exactly like SillyTavern's prompt manager. Each
    // block is rendered once; random and variable macros must not re-roll when
    // the same content is assembled or inserted at depth.
    final variables = <String, String>{};
    final rendered = <String, String>{};
    final random = Random();
    final lastUser = _lastContent(input.history, 'user');
    final lastChar = _lastContent(input.history, 'assistant');
    for (final block in blocks) {
      final raw = _rawContent(block, input);
      if (raw.trim().isEmpty) continue;
      final text = TavernPromptSanitizer.sanitize(
        StMacroRenderer.render(
          raw,
          macroContext,
          variables: variables,
          lastUserMessage: lastUser,
          lastCharMessage: lastChar,
          dynamic: input.preset.dynamicMacros,
          random: random,
          variableSnapshot: input.variableSnapshot,
        ),
      );
      final transformed = input.transform(text);
      if (transformed.trim().isNotEmpty) {
        rendered[block.id] = transformed;
      }
    }

    if (input.preset.placement == PresetPlacement.tail) {
      return _renderTail(input, blocks, rendered);
    }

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

      final content = (rendered[block.id] ?? '').trim();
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
      final content = (rendered[block.id] ?? '').trim();
      if (content.isEmpty) continue;
      final index = _depthInsertIndex(messages, block.injectionDepth);
      messages.insert(index, _message(block.role, content));
    }

    return PresetRenderResult(
      messages: messages,
      hasLeadingSystem: leading.isNotEmpty,
    );
  }

  /// Cache-first placement: keep the conversation history untouched as the
  /// stable prefix and append the preset to the last user message.
  ///
  /// Appending to the user message instead of adding trailing system messages
  /// keeps the request valid for providers that hoist or reject system
  /// messages mid-conversation (Anthropic, Gemini).
  static PresetRenderResult _renderTail(
    PresetRenderInput input,
    List<PresetPromptBlock> blocks,
    Map<String, String> rendered,
  ) {
    final parts = <String>[];
    var handlesSystem = false;
    for (final block in blocks) {
      if (block.marker == PresetPromptMarker.chatHistory) continue;
      final content = (rendered[block.id] ?? '').trim();
      if (content.isEmpty) continue;
      if (block.marker == PresetPromptMarker.main) handlesSystem = true;
      parts.add(content);
    }

    final messages = List<Map<String, dynamic>>.of(input.history);
    final suffix = parts.join('\n\n').trim();
    if (suffix.isNotEmpty) {
      final index = messages.lastIndexWhere(
        (message) => (message['role'] ?? '').toString() == 'user',
      );
      if (index >= 0) {
        final content = messages[index]['content'];
        if (content is String) {
          messages[index] = {
            ...messages[index],
            'content': content.isEmpty ? suffix : '$content\n\n$suffix',
          };
        } else if (content is List) {
          messages[index] = {
            ...messages[index],
            'content': [
              ...content,
              {'type': 'text', 'text': '\n\n$suffix'},
            ],
          };
        } else {
          messages[index] = {...messages[index], 'content': suffix};
        }
      } else {
        messages.add({'role': 'user', 'content': suffix});
      }
    }

    return PresetRenderResult(
      messages: messages,
      hasLeadingSystem: handlesSystem,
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

  static String _rawContent(PresetPromptBlock block, PresetRenderInput input) {
    if (block.content.trim().isNotEmpty) return block.content;
    return switch (block.marker) {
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

  /// Last message with [role], flattening multimodal text parts.
  static String _lastContent(List<Map<String, dynamic>> history, String role) {
    for (var index = history.length - 1; index >= 0; index--) {
      final message = history[index];
      if ((message['role'] ?? '').toString() != role) continue;
      final content = message['content'];
      if (content is String) return content;
      if (content is List) {
        final texts = <String>[];
        for (final part in content) {
          if (part is Map && part['text'] is String) {
            texts.add(part['text'] as String);
          }
        }
        if (texts.isNotEmpty) return texts.join('\n');
      }
    }
    return '';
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
