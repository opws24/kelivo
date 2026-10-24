import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/chat_message.dart';
import 'package:Kelivo/core/models/conversation.dart';
import 'package:Kelivo/core/services/chat/chat_service.dart';
import 'package:Kelivo/features/home/services/message_builder_service.dart';

class _FakeBuildContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChatService extends ChatService {
  @override
  List<Map<String, dynamic>> getToolEvents(String assistantMessageId) =>
      const <Map<String, dynamic>>[];
}

List<ChatMessage> _messages(int count) => [
  for (var i = 0; i < count; i++)
    ChatMessage(
      id: 'm$i',
      role: 'user',
      content: 'message $i',
      conversationId: 'conversation-1',
    ),
];

List<String> _contentsOf(List<Map<String, dynamic>> apiMessages) => [
  for (final message in apiMessages) (message['content'] as String?) ?? '',
];

void main() {
  late MessageBuilderService service;

  setUp(() {
    service = MessageBuilderService(
      chatService: _FakeChatService(),
      contextProvider: _FakeBuildContext(),
    );
  });

  test('pre-sliced context is not sliced again by contextFloor', () {
    final all = _messages(20);
    final conversation = Conversation(
      id: 'conversation-1',
      title: 'test',
      truncateIndex: 10,
      contextFloor: 3,
    );
    final preSliced = all.sublist(conversation.contextStartIndex);

    final apiMessages = service.buildApiMessages(
      messages: preSliced,
      versionSelections: const {},
      currentConversation: conversation.copyWith(truncateIndex: -1),
      contextAlreadyApplied: true,
    );

    expect(_contentsOf(apiMessages), [
      for (var i = 10; i < 20; i++) 'message $i',
    ]);
  });

  test('without the flag the floor slices the pre-sliced list again', () {
    // Documents the bug this flag prevents: floor 3 applied to a list that
    // already starts at index 10 drops another three messages.
    final all = _messages(20);
    final conversation = Conversation(
      id: 'conversation-1',
      title: 'test',
      truncateIndex: 10,
      contextFloor: 3,
    );
    final preSliced = all.sublist(conversation.contextStartIndex);

    final apiMessages = service.buildApiMessages(
      messages: preSliced,
      versionSelections: const {},
      currentConversation: conversation.copyWith(truncateIndex: -1),
    );

    expect(_contentsOf(apiMessages), [
      for (var i = 13; i < 20; i++) 'message $i',
    ]);
  });

  test('full history still applies the truncate index once', () {
    final all = _messages(20);
    final conversation = Conversation(
      id: 'conversation-1',
      title: 'test',
      truncateIndex: 10,
      contextFloor: 3,
    );

    final apiMessages = service.buildApiMessages(
      messages: all,
      versionSelections: const {},
      currentConversation: conversation,
    );

    expect(_contentsOf(apiMessages), [
      for (var i = 10; i < 20; i++) 'message $i',
    ]);
  });
}
