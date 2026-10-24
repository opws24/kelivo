import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/models/preset/preset_message_keys.dart';
import 'package:Kelivo/core/models/preset/preset_prompt_block.dart';
import 'package:Kelivo/core/models/preset/preset_templates.dart';
import 'package:Kelivo/core/services/preset/preset_prompt_renderer.dart';

PresetPromptBlock _block({
  required int order,
  String content = '',
  PresetPromptMarker marker = PresetPromptMarker.none,
  PresetPromptRole role = PresetPromptRole.system,
  bool enabled = true,
  PresetInjectionPosition injectionPosition = PresetInjectionPosition.relative,
  int injectionDepth = 0,
}) {
  return PresetPromptBlock(
    id: 'block-$order-${marker.name}-${role.name}',
    order: order,
    content: content,
    marker: marker,
    role: role,
    enabled: enabled,
    injectionPosition: injectionPosition,
    injectionDepth: injectionDepth,
  );
}

Map<String, dynamic> _message(String role, String content) => {
  'role': role,
  'content': content,
};

PresetRenderInput _input(
  ChatPreset preset,
  List<Map<String, dynamic>> history, {
  String systemPromptFallback = 'Assistant prompt',
}) {
  return PresetRenderInput(
    history: history,
    preset: preset,
    assistantName: 'Alice',
    userName: 'Bob',
    modelId: 'gpt-4',
    transform: (text) => text,
    systemPromptFallback: systemPromptFallback,
    characterDescription: 'A knight.',
    characterPersonality: 'Brave.',
    characterScenario: 'A castle.',
    characterMesExample: '<START>\nAlice: Hi\nBob: Hello',
    personaDescription: 'A scholar.',
    exampleSeparator: '***',
  );
}

void main() {
  test('renders leading system, pre-history and trailing system blocks', () {
    final preset = ChatPreset(
      prompts: [
        _block(
          order: 0,
          content: "Write {{char}}'s reply.",
          marker: PresetPromptMarker.main,
        ),
        _block(order: 1, content: 'One', role: PresetPromptRole.user),
        _block(order: 2, marker: PresetPromptMarker.charDescription),
        _block(order: 3, marker: PresetPromptMarker.chatHistory),
        _block(order: 4, content: 'Stay in character.'),
      ],
    );

    final result = PresetPromptRenderer.render(
      _input(preset, [_message('user', 'hi'), _message('assistant', 'hello')]),
    );

    expect(result.hasLeadingSystem, isTrue);
    expect(result.messages, [
      {
        'role': 'system',
        'content': "Write Alice's reply.\n\nA knight.",
        presetPromptMarkerKey: true,
      },
      {'role': 'user', 'content': 'One', presetPromptMarkerKey: true},
      {'role': 'user', 'content': 'hi'},
      {'role': 'assistant', 'content': 'hello'},
      {
        'role': 'system',
        'content': 'Stay in character.',
        presetPromptMarkerKey: true,
      },
    ]);
  });

  test('preset without prompt blocks leaves history untouched', () {
    final history = [_message('user', 'hi')];
    final result = PresetPromptRenderer.render(_input(ChatPreset(), history));

    expect(result.hasLeadingSystem, isFalse);
    expect(result.messages, history);
  });

  test('main falls back to sysprompt and then the assistant prompt', () {
    final withSysprompt = ChatPreset(
      sysprompt: const PresetSysprompt(content: 'Preset system'),
      prompts: [
        _block(order: 0, marker: PresetPromptMarker.main),
        _block(order: 1, marker: PresetPromptMarker.chatHistory),
      ],
    );
    final first = PresetPromptRenderer.render(_input(withSysprompt, const []));
    expect(first.messages.first['content'], 'Preset system');

    final empty = ChatPreset(
      prompts: [
        _block(order: 0, marker: PresetPromptMarker.main),
        _block(order: 1, marker: PresetPromptMarker.chatHistory),
      ],
    );
    final second = PresetPromptRenderer.render(
      _input(empty, const [], systemPromptFallback: 'Assistant prompt'),
    );
    expect(second.messages.first['content'], 'Assistant prompt');
  });

  test('expands static macros and drops dynamic ones', () {
    final preset = ChatPreset(
      prompts: [
        _block(
          order: 0,
          content:
              '{{char}}/{{user}}/{{description}}/{{persona}}/{{model}}/'
              '{{time}}/{{random:1,9}}/{{trim}}',
          marker: PresetPromptMarker.main,
        ),
        _block(order: 1, marker: PresetPromptMarker.chatHistory),
      ],
    );

    final result = PresetPromptRenderer.render(_input(preset, const []));

    expect(
      result.messages.first['content'],
      'Alice/Bob/A knight./A scholar./gpt-4///',
    );
  });

  test('content markers stay in the leading system after chatHistory', () {
    final preset = ChatPreset(
      prompts: [
        _block(order: 0, content: 'Main', marker: PresetPromptMarker.main),
        _block(order: 1, marker: PresetPromptMarker.chatHistory),
        _block(order: 2, marker: PresetPromptMarker.personaDescription),
      ],
    );

    final result = PresetPromptRenderer.render(_input(preset, const []));

    expect(result.messages.first['role'], 'system');
    expect(result.messages.first['content'], 'Main\n\nA scholar.');
  });

  test('absolute blocks are inserted at the requested depth', () {
    final preset = ChatPreset(
      prompts: [
        _block(order: 0, content: 'Main', marker: PresetPromptMarker.main),
        _block(order: 1, marker: PresetPromptMarker.chatHistory),
        _block(
          order: 2,
          content: 'Depth',
          injectionPosition: PresetInjectionPosition.absolute,
          injectionDepth: 2,
        ),
      ],
    );
    final history = [
      _message('user', 'u1'),
      _message('assistant', 'a1'),
      _message('user', 'u2'),
      _message('assistant', 'a2'),
    ];

    final result = PresetPromptRenderer.render(_input(preset, history));

    expect(result.messages.map((m) => m['content']), [
      'Main',
      'u1',
      'a1',
      'Depth',
      'u2',
      'a2',
    ]);
  });

  test('the leading prefix is byte-identical as history grows', () {
    final preset = ChatPreset(
      prompts: [
        _block(
          order: 0,
          content: 'Main {{char}}',
          marker: PresetPromptMarker.main,
        ),
        _block(order: 1, content: 'Pre', role: PresetPromptRole.user),
        _block(order: 2, marker: PresetPromptMarker.chatHistory),
      ],
    );
    final turnOne = PresetPromptRenderer.render(
      _input(preset, [_message('user', 'u1')]),
    );
    final turnTwo = PresetPromptRenderer.render(
      _input(preset, [
        _message('user', 'u1'),
        _message('assistant', 'a1'),
        _message('user', 'u2'),
      ]),
    );

    expect(turnTwo.messages[0], turnOne.messages[0]);
    expect(turnTwo.messages[1], turnOne.messages[1]);
    expect(turnTwo.messages.sublist(2, 3), [_message('user', 'u1')]);
  });

  test('dynamic macros share variables across prompt blocks', () {
    final preset = ChatPreset(
      dynamicMacros: true,
      prompts: [
        _block(order: 0, content: '{{setvar::word::700字}}'),
        _block(
          order: 1,
          content: '写{{getvar::word}}',
          marker: PresetPromptMarker.main,
        ),
        _block(order: 2, marker: PresetPromptMarker.chatHistory),
      ],
    );

    final result = PresetPromptRenderer.render(_input(preset, const []));

    expect(result.messages.first['content'], '写700字');
  });

  test('tail placement appends every preset block after the history', () {
    final preset = ChatPreset(
      placement: PresetPlacement.tail,
      prompts: [
        _block(order: 0, content: 'Main', marker: PresetPromptMarker.main),
        _block(order: 1, marker: PresetPromptMarker.chatHistory),
        _block(order: 2, content: 'Tail rule'),
      ],
    );
    final history = [_message('user', 'hi'), _message('assistant', 'hello')];

    final result = PresetPromptRenderer.render(_input(preset, history));

    expect(result.messages, hasLength(2));
    expect(result.messages[0]['role'], 'user');
    expect(result.messages[0]['content'], 'hi\n\nMain\n\nTail rule');
    expect(result.messages[1], _message('assistant', 'hello'));
    // The preset supplies `main`; it must suppress a second system injection
    // even though the content sits at the end of the user input.
    expect(result.hasLeadingSystem, isTrue);
  });

  test(
    'tail placement without main lets the assistant prompt stay leading',
    () {
      final preset = ChatPreset(
        placement: PresetPlacement.tail,
        prompts: [
          _block(order: 0, content: 'Tail rule'),
          _block(order: 1, marker: PresetPromptMarker.chatHistory),
        ],
      );

      final result = PresetPromptRenderer.render(
        _input(preset, [_message('user', 'hi')]),
      );

      expect(result.hasLeadingSystem, isFalse);
      expect(result.messages, hasLength(1));
      expect(result.messages.first['content'], 'hi\n\nTail rule');
    },
  );

  test(
    'tail placement keeps dynamic content after a stable history prefix',
    () {
      final preset = ChatPreset(
        dynamicMacros: true,
        placement: PresetPlacement.tail,
        prompts: [
          _block(order: 0, content: '{{setvar::mood::happy}}'),
          _block(
            order: 1,
            content: 'Mood: {{getvar::mood}} / {{lastUserMessage}}',
          ),
          _block(order: 2, marker: PresetPromptMarker.chatHistory),
        ],
      );
      final history = [
        _message('user', 'hi'),
        _message('assistant', 'hello'),
        _message('user', 'again'),
      ];

      final result = PresetPromptRenderer.render(_input(preset, history));

      expect(result.messages, hasLength(3));
      expect(result.messages.take(2), history.take(2));
      expect(result.messages.last['content'], 'again\n\nMood: happy / again');
    },
  );
}
