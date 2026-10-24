import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/world_book.dart';
import 'package:Kelivo/core/services/sillytavern/lorebook_import_parser.dart';

void main() {
  test('parses native SillyTavern lorebooks keyed by uid', () {
    final result = parseLorebookJson({
      'name': 'Eldoria',
      'entries': {
        '0': {
          'uid': 0,
          'key': ['forest', 'wood'],
          'comment': 'Forest',
          'content': 'Trees.',
          'constant': true,
          'order': 100,
          'position': 0,
          'disable': false,
          'depth': 4,
          'role': 2,
          'scanDepth': 6,
          'caseSensitive': true,
        },
        '1': {
          'uid': 1,
          'key': <String>[],
          'comment': 'Timed',
          'content': 'x',
          'position': 4,
          'sticky': 3,
          'cooldown': 2,
          'delay': 1,
        },
      },
    });

    expect(result, isNotNull);
    expect(result!.book.name, 'Eldoria');
    expect(result.book.entries, hasLength(2));

    final forest = result.book.entries.first;
    expect(forest.id, '0');
    expect(forest.name, 'Forest');
    expect(forest.enabled, isTrue);
    expect(forest.priority, 100);
    expect(forest.position, WorldBookInjectionPosition.beforeSystemPrompt);
    expect(forest.role, WorldBookInjectionRole.assistant);
    expect(forest.keywords, ['forest', 'wood']);
    expect(forest.constantActive, isTrue);
    expect(forest.scanDepth, 6);
    expect(forest.caseSensitive, isTrue);

    final timed = result.book.entries.last;
    expect(timed.position, WorldBookInjectionPosition.atDepth);
    expect(result.warnings, contains('sticky is not supported'));
    expect(result.warnings, contains('cooldown is not supported'));
    expect(result.warnings, contains('delay is not supported'));
  });

  test('parses character-book entry lists', () {
    final result = parseLorebookJson({
      'name': 'Card Book',
      'entries': [
        {
          'id': 0,
          'keys': ['eldoria'],
          'secondary_keys': ['unused'],
          'comment': 'Entry',
          'content': 'Lore',
          'constant': false,
          'insertion_order': 50,
          'enabled': true,
          'position': 'before_char',
          'extensions': {
            'position': 1,
            'depth': 3,
            'role': 1,
            'scan_depth': 5,
            'case_sensitive': true,
          },
        },
      ],
    });

    expect(result, isNotNull);
    final entry = result!.book.entries.single;
    expect(entry.priority, 50);
    expect(entry.position, WorldBookInjectionPosition.afterSystemPrompt);
    expect(entry.injectDepth, 3);
    expect(entry.role, WorldBookInjectionRole.user);
    expect(entry.scanDepth, 5);
    expect(entry.caseSensitive, isTrue);
    expect(result.warnings, contains('secondary_keys is not supported'));
  });

  test('parses Kelivo entry lists', () {
    final result = parseLorebookJson({
      'name': 'Kelivo',
      'entries': [
        {
          'id': 'e1',
          'name': 'Entry',
          'enabled': true,
          'priority': 10,
          'position': 'TOP_OF_CHAT',
          'content': 'C',
          'injectDepth': 2,
          'role': 'ASSISTANT',
          'keywords': ['k'],
          'useRegex': true,
          'caseSensitive': true,
          'scanDepth': 4,
          'constantActive': true,
        },
      ],
    });

    expect(result, isNotNull);
    final entry = result!.book.entries.single;
    expect(entry.position, WorldBookInjectionPosition.topOfChat);
    expect(entry.role, WorldBookInjectionRole.assistant);
    expect(entry.keywords, ['k']);
    expect(entry.useRegex, isTrue);
    expect(entry.constantActive, isTrue);
  });

  test('returns null when entries are missing', () {
    expect(parseLorebookJson({'name': 'Empty'}), isNull);
  });

  test('generates ids for entries without one', () {
    final result = parseLorebookJson({
      'entries': {
        '0': {
          'key': ['a'],
          'content': 'x',
        },
      },
    });

    expect(result!.book.entries.single.id, isNotEmpty);
  });
}
