import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/world_book.dart';
import 'package:Kelivo/core/tavern/services/tavern_bridge.dart';
import 'package:Kelivo/core/tavern/services/tavern_worldbook_mapper.dart';
import 'package:Kelivo/core/tavern/tavern_settings.dart';

void main() {
  group('TavernWorldbookMapper', () {
    test('round-trips WorldBookEntry through ST map', () {
      const entry = WorldBookEntry(
        id: 'e1',
        name: 'Lore Note',
        enabled: false,
        priority: 42,
        position: WorldBookInjectionPosition.atDepth,
        content: 'Ancient castle',
        injectDepth: 3,
        role: WorldBookInjectionRole.assistant,
        keywords: ['castle', 'ruin'],
        useRegex: true,
        caseSensitive: true,
        scanDepth: 6,
        constantActive: true,
      );

      final mapped = TavernWorldbookMapper.entryToMap(entry, 0);
      expect(mapped['uid'], 'e1');
      expect(mapped['disable'], isTrue);
      expect(mapped['position'], 'at_depth');
      expect(mapped['role'], 2);

      final restored = TavernWorldbookMapper.entryFromMap(mapped);
      expect(restored.id, 'e1');
      expect(restored.name, 'Lore Note');
      expect(restored.enabled, isFalse);
      expect(restored.priority, 42);
      expect(restored.position, WorldBookInjectionPosition.atDepth);
      expect(restored.content, 'Ancient castle');
      expect(restored.injectDepth, 3);
      expect(restored.role, WorldBookInjectionRole.assistant);
      expect(restored.keywords, ['castle', 'ruin']);
      expect(restored.useRegex, isTrue);
      expect(restored.caseSensitive, isTrue);
      expect(restored.scanDepth, 6);
      expect(restored.constantActive, isTrue);
    });
  });

  group('TavernBridge v2 dispatch', () {
    test(
      'dispatches worldbook and generate.raw calls and resolves JS',
      () async {
        final executed = <String>[];
        String? capturedPrompt;

        final bridge = TavernBridge(
          execute: (script) async => executed.add(script),
          replaceVariables: (_, __, ___) async {},
          setChatMessages: (_) async {},
          createChatMessages: (_) async {},
          deleteChatMessages: (_) async {},
          triggerSlash: (cmd) async => 'ok:$cmd',
          sendMessage: (_) async {},
          fillComposer: (_) async {},
          injectPrompts: (_) async {},
          uninjectPrompts: (_) async {},
          replaceMvuData: (_, __) async {},
          parseMvuMessage: (_, __) async => null,
          log: (_) {},
          getWorldbookNames: () async => ['MainBook'],
          getWorldbook: (name) async => [
            {'uid': '1', 'comment': name, 'content': 'hello'},
          ],
          createWorldbookEntries: (name, entries) async => [
            {'uid': '2', 'comment': name, 'count': entries.length},
          ],
          generateRaw: (config) async {
            capturedPrompt = config['user_input']?.toString();
            return 'generated text';
          },
        );

        await bridge.handleMessage(
          jsonEncode({'id': 1, 'method': 'worldbook.getNames', 'args': []}),
        );
        expect(executed.last, contains('["MainBook"]'));

        await bridge.handleMessage(
          jsonEncode({
            'id': 2,
            'method': 'generate.raw',
            'args': [
              {'user_input': 'summarize'},
            ],
          }),
        );
        expect(capturedPrompt, 'summarize');
        expect(executed.last, contains('"generated text"'));
      },
    );

    test('returns bridge error when optional handler is not wired', () async {
      final executed = <String>[];
      final bridge = TavernBridge(
        execute: (script) async => executed.add(script),
        replaceVariables: (_, __, ___) async {},
        setChatMessages: (_) async {},
        createChatMessages: (_) async {},
        deleteChatMessages: (_) async {},
        triggerSlash: (_) async => '',
        sendMessage: (_) async {},
        fillComposer: (_) async {},
        injectPrompts: (_) async {},
        uninjectPrompts: (_) async {},
        replaceMvuData: (_, __) async {},
        parseMvuMessage: (_, __) async => null,
        log: (_) {},
      );

      await bridge.handleMessage(
        jsonEncode({'id': 9, 'method': 'generate.raw', 'args': []}),
      );
      expect(executed.last, contains('generate.raw unavailable'));
    });
  });

  group('TavernSettings daily quota helpers', () {
    test('parses same-day count and resets on a new day', () {
      final today = DateTime(2026, 11, 28, 20, 30);
      final tomorrow = DateTime(2026, 11, 29, 0, 5);
      final encoded = TavernSettings.formatDailyQuotaUsage(today, 12);
      expect(encoded, '2026-11-28:12');
      expect(TavernSettings.parseDailyQuotaCount(encoded, today), 12);
      expect(TavernSettings.parseDailyQuotaCount(encoded, tomorrow), 0);
      expect(TavernSettings.parseDailyQuotaCount('corrupt', today), 0);
    });
  });
}
