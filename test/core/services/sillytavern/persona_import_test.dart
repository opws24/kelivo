import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/services/sillytavern/persona_import_parser.dart';

void main() {
  test('parses SillyTavern personas and the active avatar', () {
    final result = parsePersonaSettingsJson({
      'user_avatar': 'Jane.png',
      'power_user': {
        'personas': {'Jane.png': 'Jane', 'Hero.png': 'Hero'},
        'persona_descriptions': {
          'Jane.png': {
            'description': 'A wandering scholar.',
            'position': 2,
            'depth': 4,
            'role': 1,
            'title': 'The Scholar',
          },
        },
      },
    });

    expect(result, isNotNull);
    expect(result!.personas, hasLength(2));
    expect(result.activeAvatarFile, 'Jane.png');

    final jane = result.personas.firstWhere((p) => p.name == 'Jane');
    expect(jane.description, 'A wandering scholar.');
    expect(jane.position, 2);
    expect(jane.depth, 4);
    expect(jane.role, 1);
    expect(jane.title, 'The Scholar');

    final hero = result.personas.firstWhere((p) => p.name == 'Hero');
    expect(hero.description, isEmpty);
    expect(hero.position, 0);
  });

  test('parses a single persona object', () {
    final result = parsePersonaSettingsJson({
      'name': 'Solo',
      'description': 'A traveler.',
      'position': 4,
      'depth': 2,
      'role': 0,
    });

    expect(result, isNotNull);
    expect(result!.personas.single.name, 'Solo');
    expect(result.personas.single.description, 'A traveler.');
    expect(result.personas.single.position, 4);
  });

  test('returns null when there are no personas', () {
    expect(parsePersonaSettingsJson({'name': 'No description'}), isNull);
    expect(parsePersonaSettingsJson({'power_user': {}}), isNull);
  });
}
