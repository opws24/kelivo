import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/tavern/services/tavern_prompt_capture.dart';

TavernPromptSnapshot _snapshot(int index) => TavernPromptSnapshot(
  time: DateTime(2026, 11, 25, 21, index),
  conversationId: 'c$index',
  assistantName: '助手',
  modelId: 'model-$index',
  providerLabel: 'channel',
  maxTokens: 4096,
  applied: const ['抗截断'],
  messages: const [
    TavernPromptMessage(role: 'system', text: 'you are a writer'),
    TavernPromptMessage(role: 'user', text: '继续'),
  ],
);

void main() {
  setUp(TavernPromptCapture.instance.clear);

  test('flattens string and multimodal content', () {
    expect(TavernPromptSnapshot.textOf('hello'), 'hello');
    expect(
      TavernPromptSnapshot.textOf([
        {'type': 'text', 'text': '第一段'},
        {
          'type': 'image_url',
          'image_url': {'url': 'data:...'},
        },
        {'type': 'file'},
      ]),
      '第一段\n[图片]\n[文件]',
    );
    expect(TavernPromptSnapshot.textOf(null), '');
  });

  test('keeps the newest five snapshots', () {
    for (var i = 0; i < 7; i++) {
      TavernPromptCapture.instance.add(_snapshot(i));
    }
    final snapshots = TavernPromptCapture.instance.snapshots;
    expect(snapshots.length, TavernPromptCapture.limit);
    expect(snapshots.first.modelId, 'model-6');
    expect(snapshots.last.modelId, 'model-2');
  });

  test('export includes metadata and every message', () {
    TavernPromptCapture.instance.add(_snapshot(1));
    final text = TavernPromptCapture.instance.exportText(
      TavernPromptCapture.instance.latest!,
    );
    expect(text, contains('模型：model-1'));
    expect(text, contains('注入：抗截断'));
    expect(text, contains('===== #0 system ====='));
    expect(text, contains('you are a writer'));
    expect(text, contains('===== #1 user ====='));
  });
}
