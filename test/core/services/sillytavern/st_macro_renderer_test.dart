import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/services/sillytavern/st_macro_renderer.dart';

void main() {
  const context = StMacroContext(
    characterName: 'Alice',
    userName: 'Bob',
    description: 'A knight.',
    personality: 'Brave.',
    scenario: 'A castle.',
    mesExamples: 'Example',
    personaDescription: 'A scholar.',
    system: 'System prompt',
    modelId: 'gpt-4',
  );

  test('renders static macros and aliases', () {
    expect(
      StMacroRenderer.render(
        '{{char}}/{{user}}/{{description}}/{{personality}}/{{scenario}}/'
        '{{mesExamples}}/{{persona}}/{{system}}/{{model}}/<BOT>/<USER>',
        context,
      ),
      'Alice/Bob/A knight./Brave./A castle./Example/A scholar./'
      'System prompt/gpt-4/Alice/Bob',
    );
  });

  test('dynamic macros stay empty unless enabled', () {
    expect(
      StMacroRenderer.render(
        '{{setvar::mood::happy}}{{getvar::mood}}'
        '{{random::a::b}}{{lastUserMessage}}{{lastCharMessage}}',
        context,
      ),
      '',
    );
  });

  test('setvar is visible to a later getvar when enabled', () {
    final variables = <String, String>{};
    final first = StMacroRenderer.render(
      '{{setvar::mood::happy}}',
      context,
      variables: variables,
      dynamic: true,
    );
    final second = StMacroRenderer.render(
      'Mood: {{getvar::mood}}',
      context,
      variables: variables,
      dynamic: true,
    );

    expect(first, '');
    expect(second, 'Mood: happy');
  });

  test('random picks one option and message macros resolve', () {
    final result = StMacroRenderer.render(
      '{{random::a::b::c}}/{{lastUserMessage}}/{{lastCharMessage}}',
      context,
      dynamic: true,
      lastUserMessage: 'hello',
      lastCharMessage: 'welcome',
      random: Random(0),
    );

    expect(
      result,
      anyOf('a/hello/welcome', 'b/hello/welcome', 'c/hello/welcome'),
    );
  });

  test('comments and unknown macros never reach the prompt', () {
    expect(
      StMacroRenderer.render('a{{// hidden }}b{{unknown}}c', context),
      'abc',
    );
  });
}
