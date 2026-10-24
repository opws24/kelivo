enum PresetSamplerKind { openAi, textGen, kobold, novelAi, unknown }

extension PresetSamplerKindJson on PresetSamplerKind {
  static PresetSamplerKind fromJson(dynamic value) {
    final raw = (value ?? '').toString();
    for (final kind in PresetSamplerKind.values) {
      if (kind.name == raw) return kind;
    }
    return PresetSamplerKind.unknown;
  }

  String get json => name;
}

class PresetGenerationSettings {
  const PresetGenerationSettings({
    this.temperature,
    this.topP,
    this.topK,
    this.topA,
    this.minP,
    this.frequencyPenalty,
    this.presencePenalty,
    this.repetitionPenalty,
    this.maxTokens,
    this.maxContext,
    this.seed,
    this.stop = const <String>[],
    this.samplerKind = PresetSamplerKind.unknown,
    this.extra = const <String, dynamic>{},
  });

  final double? temperature;
  final double? topP;
  final int? topK;
  final double? topA;
  final double? minP;
  final double? frequencyPenalty;
  final double? presencePenalty;
  final double? repetitionPenalty;
  final int? maxTokens;
  final int? maxContext;
  final int? seed;
  final List<String> stop;
  final PresetSamplerKind samplerKind;
  final Map<String, dynamic> extra;

  bool get isEmpty =>
      temperature == null &&
      topP == null &&
      topK == null &&
      topA == null &&
      minP == null &&
      frequencyPenalty == null &&
      presencePenalty == null &&
      repetitionPenalty == null &&
      maxTokens == null &&
      maxContext == null &&
      seed == null &&
      stop.isEmpty &&
      extra.isEmpty;

  PresetGenerationSettings copyWith({
    double? temperature,
    double? topP,
    int? topK,
    double? topA,
    double? minP,
    double? frequencyPenalty,
    double? presencePenalty,
    double? repetitionPenalty,
    int? maxTokens,
    int? maxContext,
    int? seed,
    List<String>? stop,
    PresetSamplerKind? samplerKind,
    Map<String, dynamic>? extra,
  }) {
    return PresetGenerationSettings(
      temperature: temperature ?? this.temperature,
      topP: topP ?? this.topP,
      topK: topK ?? this.topK,
      topA: topA ?? this.topA,
      minP: minP ?? this.minP,
      frequencyPenalty: frequencyPenalty ?? this.frequencyPenalty,
      presencePenalty: presencePenalty ?? this.presencePenalty,
      repetitionPenalty: repetitionPenalty ?? this.repetitionPenalty,
      maxTokens: maxTokens ?? this.maxTokens,
      maxContext: maxContext ?? this.maxContext,
      seed: seed ?? this.seed,
      stop: stop ?? this.stop,
      samplerKind: samplerKind ?? this.samplerKind,
      extra: extra ?? this.extra,
    );
  }

  Map<String, dynamic> toJson() => {
    if (temperature != null) 'temperature': temperature,
    if (topP != null) 'topP': topP,
    if (topK != null) 'topK': topK,
    if (topA != null) 'topA': topA,
    if (minP != null) 'minP': minP,
    if (frequencyPenalty != null) 'frequencyPenalty': frequencyPenalty,
    if (presencePenalty != null) 'presencePenalty': presencePenalty,
    if (repetitionPenalty != null) 'repetitionPenalty': repetitionPenalty,
    if (maxTokens != null) 'maxTokens': maxTokens,
    if (maxContext != null) 'maxContext': maxContext,
    if (seed != null) 'seed': seed,
    if (stop.isNotEmpty) 'stop': stop,
    'samplerKind': samplerKind.json,
    if (extra.isNotEmpty) 'extra': extra,
  };

  static PresetGenerationSettings fromJson(Map<String, dynamic> json) {
    double? asDouble(Object? value) => value is num ? value.toDouble() : null;
    int? asInt(Object? value) => value is num ? value.toInt() : null;
    final rawStop = json['stop'];
    return PresetGenerationSettings(
      temperature: asDouble(json['temperature']),
      topP: asDouble(json['topP']),
      topK: asInt(json['topK']),
      topA: asDouble(json['topA']),
      minP: asDouble(json['minP']),
      frequencyPenalty: asDouble(json['frequencyPenalty']),
      presencePenalty: asDouble(json['presencePenalty']),
      repetitionPenalty: asDouble(json['repetitionPenalty']),
      maxTokens: asInt(json['maxTokens']),
      maxContext: asInt(json['maxContext']),
      seed: asInt(json['seed']),
      stop: rawStop is List
          ? rawStop.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      samplerKind: PresetSamplerKindJson.fromJson(json['samplerKind']),
      extra:
          (json['extra'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{},
    );
  }
}
