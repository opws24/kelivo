import '../database/business_preferences.dart';

/// Persisted switches for the frontend-card panel.
///
/// The panel is opt-in because cards are arbitrary JavaScript. MVU is on by
/// default once the panel itself is enabled.
class TavernSettings {
  const TavernSettings(this.preferences);

  static const String enabledKey = 'tavern.panel.enabled';
  static const String mvuEnabledKey = 'tavern.mvu.enabled';

  final BusinessPreferences preferences;

  // On by default: frontend cards are the whole point of the panel, and a
  // preset's HTML/`<think_nya>` visual rules otherwise fall back to raw code
  // blocks in the bubble.
  bool get enabled => preferences.getBool(enabledKey) ?? true;

  bool get mvuEnabled => preferences.getBool(mvuEnabledKey) ?? true;

  Future<void> setEnabled(bool value) => preferences.setBool(enabledKey, value);

  Future<void> setMvuEnabled(bool value) =>
      preferences.setBool(mvuEnabledKey, value);
}
