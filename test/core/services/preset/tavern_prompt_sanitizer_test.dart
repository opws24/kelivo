import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/services/preset/tavern_prompt_sanitizer.dart';

void main() {
  test('drops catgodml menu and thinking-step markers', () {
    const input =
        '<<<|catgodml|menu:输出格式模块:📏<game>正文包裹>>>\n'
        '正文要写得具体。\n'
        '<<<|catgodml|registerThinkingStep:20:确定视角边界>>>';
    expect(TavernPromptSanitizer.sanitize(input), '正文要写得具体。');
  });

  test('drops TavernHelper wiring tokens but keeps real prose', () {
    const input =
        '<|sep|><|merge|>小猫之神会使用reply工具回复。'
        '<run_tool_replacement><<<|catgodml|enableMenu>>>';
    expect(TavernPromptSanitizer.sanitize(input), '小猫之神会使用reply工具回复。');
  });

  test('a block made only of markers becomes empty', () {
    const input =
        '<<<|catgodml|registerThinkingStep:10:前情复盘>>>\n'
        '<<<|catgodml|registerThinkingStep:30:心理推演>>>';
    expect(TavernPromptSanitizer.sanitize(input), isEmpty);
  });
}
