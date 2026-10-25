import '../database/business_preferences.dart';

/// Persisted switches for the frontend-card panel.
///
/// The panel is opt-in because cards are arbitrary JavaScript. MVU is on by
/// default once the panel itself is enabled.
class TavernSettings {
  const TavernSettings(this.preferences);

  static const String enabledKey = 'tavern.panel.enabled';
  static const String mvuEnabledKey = 'tavern.mvu.enabled';
  static const String heightKey = 'tavern.panel.height';

  final BusinessPreferences preferences;

  bool get enabled => preferences.getBool(enabledKey) ?? false;

  bool get mvuEnabled => preferences.getBool(mvuEnabledKey) ?? true;

  double get panelHeight =>
      (preferences.getDouble(heightKey) ?? 240).clamp(120, 480);

  Future<void> setEnabled(bool value) => preferences.setBool(enabledKey, value);

  Future<void> setMvuEnabled(bool value) =>
      preferences.setBool(mvuEnabledKey, value);

  Future<void> setPanelHeight(double value) =>
      preferences.setDouble(heightKey, value.clamp(120, 480));
}
