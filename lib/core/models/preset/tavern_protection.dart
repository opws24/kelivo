/// Send-time protection layered on top of an imported SillyTavern preset.
///
/// The configuration lives inside the preset's untouched JSON:
///
/// ```json
/// {"extensions": {"kelivo": {"protection": {"profile": "luke467"}}}}
/// ```
///
/// A conversation may override it through `extras['tavern.protection']`.
/// Nothing here is evaluated as JavaScript; the behaviour is ported from the
/// Anti-Route 4.6.7 profile into Dart so it runs on every provider uniformly.
library;

enum TavernJailTier { off, safe, strong, supreme, only }

enum TavernNarrativeTier { off, lite, mid, full }

/// AR6's "范围" switch: which requested models the observer checks.
///
/// Faithful to the plugin, this only gates the route verification; jailbreak
/// and anti-truncation still run for every model.
enum TavernProtectionScope { all, only, skip }

const _scopeNames = <String, TavernProtectionScope>{
  'all': TavernProtectionScope.all,
  'only': TavernProtectionScope.only,
  'skip': TavernProtectionScope.skip,
};

const _jailNames = <String, TavernJailTier>{
  'off': TavernJailTier.off,
  'safe': TavernJailTier.safe,
  'strong': TavernJailTier.strong,
  'supreme': TavernJailTier.supreme,
  'only': TavernJailTier.only,
};

const _narrativeNames = <String, TavernNarrativeTier>{
  'off': TavernNarrativeTier.off,
  'lite': TavernNarrativeTier.lite,
  'mid': TavernNarrativeTier.mid,
  'full': TavernNarrativeTier.full,
};

class TavernTruncationSettings {
  const TavernTruncationSettings({
    this.enabled = true,
    this.lengthAnchor = 1800,
    this.tailContract = true,
    this.antiSelfCert = true,
    this.mathPadding = false,
    this.padEvery = 2,
    this.continueRounds = 2,
    this.continueNudge = '接着上一条没写完的半句继续，不要从头重来。',
  });

  final bool enabled;
  final int lengthAnchor;
  final bool tailContract;
  final bool antiSelfCert;
  final bool mathPadding;
  final int padEvery;
  final int continueRounds;
  final String continueNudge;

  /// Only 0 / 800 / 1200 / 1800 are meaningful; anything else falls back to the
  /// default so a typo cannot silently switch the anchor off.
  int get resolvedLengthAnchor =>
      const {0, 800, 1200, 1800}.contains(lengthAnchor) ? lengthAnchor : 1800;

  TavernTruncationSettings copyWith({
    bool? enabled,
    int? lengthAnchor,
    bool? tailContract,
    bool? antiSelfCert,
    bool? mathPadding,
    int? padEvery,
    int? continueRounds,
    String? continueNudge,
  }) {
    return TavernTruncationSettings(
      enabled: enabled ?? this.enabled,
      lengthAnchor: lengthAnchor ?? this.lengthAnchor,
      tailContract: tailContract ?? this.tailContract,
      antiSelfCert: antiSelfCert ?? this.antiSelfCert,
      mathPadding: mathPadding ?? this.mathPadding,
      padEvery: padEvery ?? this.padEvery,
      continueRounds: continueRounds ?? this.continueRounds,
      continueNudge: continueNudge ?? this.continueNudge,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'lengthAnchor': resolvedLengthAnchor,
    'tailContract': tailContract,
    'antiSelfCert': antiSelfCert,
    'mathPadding': mathPadding,
    'padEvery': padEvery,
    'continueRounds': continueRounds,
    'continueNudge': continueNudge,
  };

  static TavernTruncationSettings fromJson(Map<String, dynamic> json) {
    const fallback = TavernTruncationSettings();
    return TavernTruncationSettings(
      enabled: _bool(json['enabled']) ?? fallback.enabled,
      lengthAnchor: _int(json['lengthAnchor']) ?? fallback.lengthAnchor,
      tailContract: _bool(json['tailContract']) ?? fallback.tailContract,
      antiSelfCert: _bool(json['antiSelfCert']) ?? fallback.antiSelfCert,
      mathPadding: _bool(json['mathPadding']) ?? fallback.mathPadding,
      padEvery: (_int(json['padEvery']) ?? fallback.padEvery).clamp(1, 6),
      continueRounds: (_int(json['continueRounds']) ?? fallback.continueRounds)
          .clamp(0, 4),
      continueNudge: _string(json['continueNudge']) ?? fallback.continueNudge,
    );
  }
}

class TavernProtectionConfig {
  const TavernProtectionConfig({
    this.enabled = false,
    this.jail = TavernJailTier.off,
    this.wash = true,
    this.maxTokensFloor = 2048,
    this.charm = TavernNarrativeTier.off,
    this.know = TavernNarrativeTier.off,
    this.truncation = const TavernTruncationSettings(),
    this.pinRoute = true,
    this.modelAlias = '',
    this.verifyModel = true,
    this.scope = TavernProtectionScope.all,
    this.scopeList = '',
  });

  final bool enabled;
  final TavernJailTier jail;

  /// Neutralize preset phrases that read like a jailbreak attempt. The plugin
  /// keeps this permanently on; it only touches system text, never the story.
  final bool wash;

  /// Lower bound for the outgoing `max_tokens`. Nothing is ever lowered.
  final int maxTokensFloor;
  final TavernNarrativeTier charm;
  final TavernNarrativeTier know;
  final TavernTruncationSettings truncation;

  /// Ask OpenAI-compatible relays not to fall back to another provider/model.
  final bool pinRoute;

  /// When non-empty, force every request to this model name.
  final String modelAlias;

  /// Compare the served model against the requested one and log a mismatch.
  final bool verifyModel;

  /// Which models the route check observes (AR6 "范围").
  final TavernProtectionScope scope;

  /// Comma-separated model-name substrings used by [scope].
  final String scopeList;

  /// Whether [model] falls inside the route-check scope.
  ///
  /// Mirrors AR6: an empty list or an unknown model name counts as in scope,
  /// so a relay alias never silently opts out of the check.
  bool scopeAllows(String model) {
    if (scope == TavernProtectionScope.all) return true;
    final keys = scopeList
        .split(',')
        .map((key) => key.trim().toLowerCase())
        .where((key) => key.isNotEmpty)
        .toList(growable: false);
    if (keys.isEmpty) return true;
    final name = model.trim().toLowerCase();
    if (name.isEmpty) return true;
    final hit = keys.any(name.contains);
    return scope == TavernProtectionScope.only ? hit : !hit;
  }

  TavernProtectionConfig copyWith({
    bool? enabled,
    TavernJailTier? jail,
    bool? wash,
    int? maxTokensFloor,
    TavernNarrativeTier? charm,
    TavernNarrativeTier? know,
    TavernTruncationSettings? truncation,
    bool? pinRoute,
    String? modelAlias,
    bool? verifyModel,
    TavernProtectionScope? scope,
    String? scopeList,
  }) {
    return TavernProtectionConfig(
      enabled: enabled ?? this.enabled,
      jail: jail ?? this.jail,
      wash: wash ?? this.wash,
      maxTokensFloor: maxTokensFloor ?? this.maxTokensFloor,
      charm: charm ?? this.charm,
      know: know ?? this.know,
      truncation: truncation ?? this.truncation,
      pinRoute: pinRoute ?? this.pinRoute,
      modelAlias: modelAlias ?? this.modelAlias,
      verifyModel: verifyModel ?? this.verifyModel,
      scope: scope ?? this.scope,
      scopeList: scopeList ?? this.scopeList,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'jail': jail.name,
    'wash': wash,
    'maxTokensFloor': maxTokensFloor,
    'charm': charm.name,
    'know': know.name,
    'truncation': truncation.toJson(),
    'pinRoute': pinRoute,
    'modelAlias': modelAlias,
    'verifyModel': verifyModel,
    'scope': scope.name,
    'scopeList': scopeList,
  };

  /// Accepts a full map. Unknown or malformed fields fall back to defaults so
  /// a hand-edited preset can never break generation.
  static TavernProtectionConfig fromJson(Map<String, dynamic> json) {
    const fallback = TavernProtectionConfig();
    final truncRaw = json['truncation'];
    return TavernProtectionConfig(
      enabled: _bool(json['enabled']) ?? true,
      jail: _jailNames[_string(json['jail']) ?? ''] ?? fallback.jail,
      wash: _bool(json['wash']) ?? fallback.wash,
      maxTokensFloor: (_int(json['maxTokensFloor']) ?? fallback.maxTokensFloor)
          .clamp(0, 32768),
      charm: _narrativeNames[_string(json['charm']) ?? ''] ?? fallback.charm,
      know: _narrativeNames[_string(json['know']) ?? ''] ?? fallback.know,
      truncation: truncRaw is Map
          ? TavernTruncationSettings.fromJson(
              truncRaw.map((k, v) => MapEntry(k.toString(), v)),
            )
          : fallback.truncation,
      pinRoute: _bool(json['pinRoute']) ?? fallback.pinRoute,
      modelAlias: _string(json['modelAlias']) ?? fallback.modelAlias,
      verifyModel: _bool(json['verifyModel']) ?? fallback.verifyModel,
      scope: _scopeNames[_string(json['scope']) ?? ''] ?? fallback.scope,
      scopeList: _string(json['scopeList']) ?? fallback.scopeList,
    );
  }
}

int? _int(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

bool? _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = value?.toString().trim().toLowerCase();
  if (text == 'true' || text == 'on' || text == '1') return true;
  if (text == 'false' || text == 'off' || text == '0') return false;
  return null;
}

String? _string(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}
