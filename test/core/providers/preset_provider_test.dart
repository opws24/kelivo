import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/database/app_database.dart';
import 'package:Kelivo/core/database/business_preferences.dart';
import 'package:Kelivo/core/database/business_repository.dart';
import 'package:Kelivo/core/database/extension_entity_store.dart';
import 'package:Kelivo/core/models/preset/chat_preset.dart';
import 'package:Kelivo/core/providers/preset_provider.dart';

void main() {
  late AppDatabase database;
  late ExtensionEntityStore store;
  late PresetProvider provider;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    store = ExtensionEntityStore(database);
    provider = PresetProvider(store: store);
    await provider.loaded;
  });

  tearDown(() => database.close());

  test('creates, duplicates, updates and deletes presets', () async {
    final first = await provider.create(ChatPreset(name: 'Roleplay'));
    final second = await provider.create(ChatPreset(name: 'Roleplay'));

    expect(first.name, 'Roleplay');
    expect(second.name, 'Roleplay (2)');
    expect(provider.presets, hasLength(2));

    final duplicate = await provider.duplicate(first.id);
    expect(duplicate, isNotNull);
    expect(duplicate!.name, 'Roleplay (copy)');
    expect(provider.presets, hasLength(3));

    await provider.update(duplicate.copyWith(name: 'Renamed'));
    expect(provider.byId(duplicate.id)!.name, 'Renamed');

    await provider.delete(duplicate.id);
    expect(provider.byId(duplicate.id), isNull);
    expect(provider.presets, hasLength(2));
  });

  test('persists presets across provider reloads', () async {
    final created = await provider.create(ChatPreset(name: 'Persisted'));

    final reloaded = PresetProvider(store: store);
    await reloaded.loaded;

    expect(reloaded.byId(created.id)!.name, 'Persisted');
  });

  test('persists and clears the global preset', () async {
    final preferences = BusinessPreferences(BusinessRepository(database));
    final withPreferences = PresetProvider(
      store: store,
      preferences: preferences,
    );
    await withPreferences.loaded;

    final created = await withPreferences.create(
      ChatPreset(name: 'Global preset'),
    );
    await withPreferences.setActivePreset(created.id);

    expect(withPreferences.activePresetId, created.id);
    expect(withPreferences.activePreset?.name, 'Global preset');

    final reloaded = PresetProvider(store: store, preferences: preferences);
    await reloaded.loaded;

    expect(reloaded.activePresetId, created.id);
    expect(reloaded.activePreset?.name, 'Global preset');

    await reloaded.delete(created.id);
    expect(reloaded.activePresetId, isNull);

    final afterDelete = PresetProvider(store: store, preferences: preferences);
    await afterDelete.loaded;

    expect(afterDelete.activePresetId, isNull);
  });
}
