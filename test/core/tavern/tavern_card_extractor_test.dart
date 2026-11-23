import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/chat_message.dart';
import 'package:Kelivo/core/tavern/models/tavern_card.dart';

ChatMessage _message(String content, {String id = 'm1'}) {
  return ChatMessage(
    id: id,
    role: 'assistant',
    content: content,
    conversationId: 'c1',
  );
}

void main() {
  test('extracts a closed html fence containing body', () {
    final cards = TavernCardExtractor.extractFromMessage(
      _message('''
一段旁白
```html
<html>
  <head><title>状态栏</title></head>
  <body><div id="app"></div></body>
</html>
```
'''),
      floorIndex: 3,
    );
    expect(cards, hasLength(1));
    expect(cards.single.title, '状态栏');
    expect(cards.single.floorIndex, 3);
    expect(cards.single.html, contains('<div id="app">'));
  });

  test('accepts unlabelled fence when it contains body', () {
    final cards = TavernCardExtractor.extractFromMessage(
      _message('''
```
<body><h1>面板</h1></body>
```
'''),
    );
    expect(cards, hasLength(1));
    expect(cards.single.title, '面板');
  });

  test('ignores non-html fences and incomplete streaming fences', () {
    final cards = TavernCardExtractor.extractFromMessage(
      _message('''
```dart
void main() {}
```
```html
<body>partial
'''),
    );
    expect(cards, isEmpty);
  });

  test('finds multiple cards in one message', () {
    const body = '<body><div>card</div></body>';
    final cards = TavernCardExtractor.extractFromMessage(
      _message('''
```html
$body
```
```html
$body
```
'''),
    );
    expect(cards, hasLength(2));
    expect(cards.map((card) => card.blockIndex), <int>[0, 1]);
  });

  test('removes only card fences from the displayed text', () {
    const body = '<body><div>card</div></body>';
    final display = TavernCardExtractor.extractDisplay('''
前文
```html
$body
```
中段
```dart
void main() {}
```
后文
''');
    expect(display.cards, hasLength(1));
    expect(display.text, '前文\n中段\n```dart\nvoid main() {}\n```\n后文');
  });

  test('hides a message that is only a card', () {
    const body = '<body><div>card</div></body>';
    final display = TavernCardExtractor.extractDisplay('''
```html
$body
```
''');
    expect(display.cards, hasLength(1));
    expect(display.text, isEmpty);
  });

  test('extracts a fence glued to the preceding prose', () {
    const body = '<html><body><div>card</div></body></html>';
    final display = TavernCardExtractor.extractDisplay(
      '正文。```\n$body\n```\n后文',
    );
    expect(display.cards, hasLength(1));
    expect(display.text, '正文。\n后文');
  });

  test('extracts a fence whose closing marker is followed by prose', () {
    const body = '<html><body><div>card</div></body></html>';
    final display = TavernCardExtractor.extractDisplay(
      '正文\n```html\n$body\n```结尾。',
    );
    expect(display.cards, hasLength(1));
    expect(display.text, '正文\n结尾。');
  });

  test('stripCardBlocks keeps non-card text and fences', () {
    const body = '<body><div>card</div></body>';
    final text = TavernCardExtractor.stripCardBlocks('''
段落
```html
$body
```
```html
<body>unclosed
''');
    expect(text, '段落\n```html\n<body>unclosed');
  });
}
