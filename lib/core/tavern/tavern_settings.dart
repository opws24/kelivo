import 'dart:convert';

import '../database/business_preferences.dart';
import '../models/preset/tavern_protection.dart';
import 'models/tavern_route_check.dart';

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

  /// User-level protection override edited from 设置 → 酒馆前端.
  ///
  /// Precedence at send time: conversation override > this > preset block.
  /// An empty string means "follow the preset".
  static const String protectionKey = 'tavern.protection.default';

  TavernProtectionConfig? get protectionDefault {
    final raw = preferences.getString(protectionKey);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return TavernProtectionConfig.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
    } catch (_) {
      // A corrupt preference must not block generation.
    }
    return null;
  }

  Future<void> setProtectionDefault(TavernProtectionConfig? config) async {
    final encoded = config == null ? '' : jsonEncode(config.toJson());
    await preferences.setString(protectionKey, encoded);
  }

  /// Recent anti-route checks, newest first. Raw request logs stay for
  /// debugging; this is the readable version surfaced in the UI.
  static const String routeChecksKey = 'tavern.route.checks';
  static const int routeCheckLimit = 20;

  List<TavernRouteCheck> get routeChecks {
    final raw = preferences.getString(routeChecksKey);
    if (raw == null || raw.trim().isEmpty) return const <TavernRouteCheck>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <TavernRouteCheck>[];
      final checks = <TavernRouteCheck>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final parsed = TavernRouteCheck.fromJson(
          item.map((key, value) => MapEntry(key.toString(), value)),
        );
        if (parsed != null) checks.add(parsed);
      }
      return checks;
    } catch (_) {
      return const <TavernRouteCheck>[];
    }
  }

  Future<void> addRouteCheck(TavernRouteCheck check) async {
    final next = <TavernRouteCheck>[check, ...routeChecks]
      ..sort((a, b) => b.time.compareTo(a.time));
    final capped = next.take(routeCheckLimit).toList(growable: false);
    await preferences.setString(
      routeChecksKey,
      jsonEncode([for (final item in capped) item.toJson()]),
    );
  }

  Future<void> clearRouteChecks() => preferences.setString(routeChecksKey, '');
}
