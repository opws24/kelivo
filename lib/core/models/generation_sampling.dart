class GenerationSampling {
  const GenerationSampling({
    this.temperature,
    this.topP,
    this.topK,
    this.maxTokens,
    this.frequencyPenalty,
    this.presencePenalty,
    this.seed,
    this.stop = const <String>[],
  });

  final double? temperature;
  final double? topP;
  final int? topK;
  final int? maxTokens;
  final double? frequencyPenalty;
  final double? presencePenalty;
  final int? seed;
  final List<String> stop;

  bool get isEmpty =>
      temperature == null &&
      topP == null &&
      topK == null &&
      maxTokens == null &&
      frequencyPenalty == null &&
      presencePenalty == null &&
      seed == null &&
      stop.isEmpty;

  GenerationSampling copyWith({
    double? temperature,
    double? topP,
    int? topK,
    int? maxTokens,
    double? frequencyPenalty,
    double? presencePenalty,
    int? seed,
    List<String>? stop,
  }) {
    return GenerationSampling(
      temperature: temperature ?? this.temperature,
      topP: topP ?? this.topP,
      topK: topK ?? this.topK,
      maxTokens: maxTokens ?? this.maxTokens,
      frequencyPenalty: frequencyPenalty ?? this.frequencyPenalty,
      presencePenalty: presencePenalty ?? this.presencePenalty,
      seed: seed ?? this.seed,
      stop: stop ?? this.stop,
    );
  }
}
