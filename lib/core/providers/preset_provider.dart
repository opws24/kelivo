import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/business_preferences.dart';
import '../database/extension_entity_store.dart';
import '../models/preset/chat_preset.dart';

class PresetProvider extends ChangeNotifier {
  PresetProvider({required this.store, this.preferences}) {
    loaded = _load();
  }

  static const String activePresetKey = 'active_chat_preset_v1';

  final ExtensionEntityStore store;
  final BusinessPreferences? preferences;
  final List<ChatPreset> _presets = <ChatPreset>[];
  String? _activePresetId;

  late final Future<void> loaded;

  List<ChatPreset> get presets => List.unmodifiable(_presets);

  /// Preset used when neither the conversation nor the assistant binds one.
  String? get activePresetId => _activePresetId;

  ChatPreset? get activePreset => byId(_activePresetId);

  ChatPreset? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final preset in _presets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  Future<void> _load() async {
    try {
      await preferences?.load();
      final entities = await store.listByKind(ExtensionEntityStore.kindPreset);
      _presets
        ..clear()
        ..addAll([
          for (final entity in entities) ChatPreset.fromJson(entity.payload),
        ]);
      final stored = preferences?.getString(activePresetKey);
      _activePresetId = byId(stored) == null ? null : stored;
    } catch (error) {
      debugPrint('Failed to load presets: $error');
      _presets.clear();
      _activePresetId = null;
    }
    notifyListeners();
  }

  /// Sets the app-wide fallback preset. Passing null (or an unknown id)
  /// disables it, so conversations without their own choice use no preset.
  Future<void> setActivePreset(String? id) async {
    await loaded;
    final next = byId(id) == null ? null : id;
    if (_activePresetId == next) return;
    _activePresetId = next;
    final prefs = preferences;
    if (prefs != null) {
      if (next == null) {
        await prefs.remove(activePresetKey);
      } else {
        await prefs.setString(activePresetKey, next);
      }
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
    if (_activePresetId == id) {
      _activePresetId = null;
      await preferences?.remove(activePresetKey);
    }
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
