import '../../models/preset/chat_preset.dart';
import '../../models/preset/tavern_protection.dart';
import 'tavern_protection_profile.dart';

/// Resolves the protection layer for one generation.
///
/// Precedence: conversation override (`extras['tavern.protection']`) wins over
/// the user-level default (设置 → 酒馆前端), which wins over the preset's own
/// `extensions.kelivo.protection`. A value may be either a profile name
/// (`"luke467"`) or a full configuration map.
class TavernProtectionResolver {
  const TavernProtectionResolver._();

  static const conversationExtraKey = 'tavern.protection';

  static TavernProtectionConfig? resolve({
    ChatPreset? preset,
    Map<String, dynamic>? conversationExtras,
    TavernProtectionConfig? globalOverride,
  }) {
    final override = conversationExtras?[conversationExtraKey];
    final fromOverride = _parse(override);
    if (fromOverride != null) return fromOverride;
    if (globalOverride != null) return globalOverride;

    final raw = preset?.raw;
    if (raw == null) return null;
    final extensions = raw['extensions'];
    if (extensions is! Map) return null;
    final kelivo = extensions['kelivo'];
    if (kelivo is! Map) return null;
    return _parse(kelivo['protection']);
  }

  static TavernProtectionConfig? _parse(Object? value) {
    if (value == null) return null;
    if (value is String) {
      final profile = TavernProtectionProfile.profiles[value.trim()];
      return profile;
    }
    if (value is! Map) return null;
    final map = value.map((key, value) => MapEntry(key.toString(), value));
    final profileName = (map['profile'] ?? '').toString().trim();
    if (profileName.isNotEmpty) {
      final profile = TavernProtectionProfile.profiles[profileName];
      if (profile != null) {
        // A profile plus explicit fields: the fields win, so a preset can pin
        // one profile and still tweak, say, the jail tier. Truncation is
        // merged one level deeper so a single override keeps the rest.
        final overrides = Map<String, dynamic>.of(map)..remove('profile');
        final merged = <String, dynamic>{...profile.toJson(), ...overrides};
        final profileTrunc = profile.toJson()['truncation'];
        final overrideTrunc = overrides['truncation'];
        if (profileTrunc is Map && overrideTrunc is Map) {
          merged['truncation'] = {...profileTrunc, ...overrideTrunc};
        }
        return TavernProtectionConfig.fromJson(merged);
      }
    }
    if (map.isEmpty) return null;
    return TavernProtectionConfig.fromJson(map);
  }
}
