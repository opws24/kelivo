import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:Kelivo/core/models/world_book.dart';
import 'package:Kelivo/core/providers/world_book_provider.dart';
import 'package:Kelivo/core/services/chat/chat_service.dart';
import 'package:Kelivo/core/services/sillytavern/st_macro_renderer.dart';
import 'package:Kelivo/core/tavern/services/tavern_variable_snapshot.dart';
import 'package:Kelivo/features/home/services/message_builder_service.dart';

import '../../../support/business_test_harness.dart';

class _FakeChatService extends Fake implements ChatService {}

void main() {
  testWidgets(
    'worldbook renders variable macros but keeps keyword matching on raw text',
    (tester) async {
      final provider = WorldBookProvider(
        preferences: createBusinessTestPreferences(),
      );
      await provider.addBook(
        const WorldBook(
          id: 'wb1',
          name: '状态栏',
          entries: [
            WorldBookEntry(
              id: 'status',
              name: '状态',
              position: WorldBookInjectionPosition.bottomOfChat,
              keywords: ['状态'],
              content:
                  'HP={{get_message_variable::stat_data.生命值}}\n'
                  '{{format_message_variable::stat_data}}',
            ),
            WorldBookEntry(
              id: 'rendered-only',
              name: '渲染后才出现的词',
              position: WorldBookInjectionPosition.bottomOfChat,
              keywords: ['HP=42'],
              content: '这条不应被触发',
            ),
          ],
        ),
      );
      await provider.setActiveBookIds(['wb1'], assistantId: 'a1');

      late BuildContext context;
      await tester.pumpWidget(
        ChangeNotifierProvider<WorldBookProvider>.value(
          value: provider,
          child: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final service = MessageBuilderService(
        chatService: _FakeChatService(),
        contextProvider: context,
      );
      final messages = <Map<String, dynamic>>[
        {'role': 'system', 'content': '系统'},
        {'role': 'user', 'content': '我来查看状态'},
      ];

      await service.injectWorldBookPrompts(
        messages,
        'a1',
        macroContext: const StMacroContext(
          characterName: 'Alice',
          userName: 'Bob',
        ),
        variableSnapshot: const TavernVariableSnapshot(
          message: {
            'stat_data': {
              '生命值': 42,
              r'$meta': {'hidden': true},
            },
          },
        ),
      );

      final joined = messages.map((m) => m['content'].toString()).join('\n');
      expect(joined, contains('HP=42'));
      expect(joined, contains('生命值: 42'));
      expect(joined, isNot(contains(r'$meta')));
      expect(joined, isNot(contains('{{')));
      expect(joined, isNot(contains('这条不应被触发')));
    },
  );
}
