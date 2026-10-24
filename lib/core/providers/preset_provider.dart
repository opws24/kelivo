import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/extension_entity_store.dart';
import '../models/preset/chat_preset.dart';

class PresetProvider extends ChangeNotifier {
  PresetProvider({required this.store}) {
    loaded = _load();
  }

  final ExtensionEntityStore store;
  final List<ChatPreset> _presets = <ChatPreset>[];

  late final Future<void> loaded;

  List<ChatPreset> get presets => List.unmodifiable(_presets);

  ChatPreset? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final preset in _presets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  Future<void> _load() async {
    try {
      final entities = await store.listByKind(ExtensionEntityStore.kindPreset);
      _presets
        ..clear()
        ..addAll([
          for (final entity in entities) ChatPreset.fromJson(entity.payload),
        ]);
    } catch (error) {
      debugPrint('Failed to load presets: $error');
      _presets.clear();
    }
    notifyListeners();
  }

  Future<ChatPreset> create(ChatPreset draft) async {
    await loaded;
    final now = DateTime.now().toUtc();
    final baseName = draft.name.trim().isEmpty ? 'Preset' : draft.name.trim();
    final preset = draft.copyWith(
      id: const Uuid().v4(),
      name: _uniqueName(baseName),
      createdAt: now,
      updatedAt: now,
    );
    await store.upsert(
      ExtensionEntityStore.kindPreset,
      preset.id,
      preset.toJson(),
      sortOrder: _presets.length,
    );
    _presets.add(preset);
    notifyListeners();
    return preset;
  }

  Future<void> update(ChatPreset preset) async {
    await loaded;
    final next = preset.copyWith(updatedAt: DateTime.now().toUtc());
    final index = _presets.indexWhere((item) => item.id == next.id);
    await store.upsert(
      ExtensionEntityStore.kindPreset,
      next.id,
      next.toJson(),
      sortOrder: index >= 0 ? index : null,
    );
    if (index >= 0) {
      _presets[index] = next;
    } else {
      _presets.add(next);
    }
    notifyListeners();
  }

  Future<void> delete(String id) async {
    await loaded;
    await store.delete(ExtensionEntityStore.kindPreset, id);
    _presets.removeWhere((preset) => preset.id == id);
    notifyListeners();
  }

  Future<ChatPreset?> duplicate(String id) async {
    final source = byId(id);
    if (source == null) return null;
    return create(source.copyWith(name: '${source.name} (copy)'));
  }

  String _uniqueName(String base) {
    final names = _presets.map((preset) => preset.name).toSet();
    if (!names.contains(base)) return base;
    var index = 2;
    while (names.contains('$base ($index)')) {
      index++;
    }
    return '$base ($index)';
  }
}
